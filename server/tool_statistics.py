"""Aggregate tool events from workbench history without exposing their payloads."""

import json
import re
from datetime import date, datetime, timedelta
from pathlib import Path

from server.scheduled_tasks import SHANGHAI

TIMEOUT = re.compile(r"\btimed?\s*out\b|\btimeout(?:expired|_error)?\b|超时|执行超过\s*\d+\s*秒", re.I)
USER_DECLINED = re.compile(r"^(?:<tool_use_error>\s*)?The user doesn['’]t want to proceed\b", re.I)
TOOL_BLOCKED = re.compile(r"^(?:<tool_use_error>\s*)?(?:PreToolUse:|Blocked:)", re.I)
FAILURE_FIELDS = ("timeouts", "failures", "declined", "blocked")
ENCODING_WARNING = re.compile(r"\ufffd|锟斤拷|(?:[ÃÂ][\x80-\xbf]){2,}")
FAILURE_REASONS = tuple((label, re.compile(pattern, re.I)) for label, pattern in (
    ("字符编码异常", r"Unicode(?:Decode|Encode)Error|codec can.t (?:decode|encode)|encoding error"),
    ("工具不可用或未获授权", r"No such tool available|Auto mode is unavailable|找不到 Git Bash|Permission to use .* has been denied|permission denied|access is denied|拒绝访问|权限不足"),
    ("文件路径或文件类型", r"file does not exist|no such file|\bEISDIR\b|\bENOENT\b|cannot find (?:path|file)|找不到(?:指定的)?(?:路径|文件)|文件不存在|is (?:not )?a directory|请选择 tasks|必须存在于 tasks|outside .*restrict|cannot read binary files|File has NUL bytes"),
    ("文件大小限制", r"file content.{0,90}exceeds|maximum allowed size|文件.{0,240}必须非空且不超过|too large"),
    ("编辑内容未匹配", r"string to replace not found|old_string and new_string are exactly the same|matches of the string to replace|file already exists|file has been modified|must read (?:it|the file) first"),
    ("数据库表列或对象不匹配", r"invalid (?:column|object) name|列名.{0,100}无效|列名对不上|表在当前库里不存在|multi-part identifier.{0,180}could not be bound|库里没有.{0,120}这张表|过程不存在或无法读取原定义"),
    ("SQL 语法或数据类型", r"incorrect syntax|reserved keyword|保留字|语法错误|not contained in either an aggregate|requires \d+ argument|一次只能执行一条查询|只允许 SELECT 查询|函数要求有|must declare|arithmetic overflow|conversion failed|operand type clash|argument data type|not a recognized built-in function|未找到 CREATE PROCEDURE"),
    ("工具参数校验", r"InputValidationError|validation error|required parameter|参数(?:缺少|无效)|unsupported parameter|string should match pattern"),
    ("连接异常", r"connection (?:reset|refused|closed|aborted)|transport.level error|传输级错误|unable to connect|network is unreachable"),
    ("命令或脚本执行失败", r"Traceback \(most recent call last\)|command not found|is not recognized as|Unexpected token|\bParserError\b|cannot fork|failed to fork|Exit code \d+|退出码\s*\d+"),
))
POWERSHELL = re.compile(r'^(?:"[^"]*[\\/](?:pwsh|powershell)(?:\.exe)?"|(?:\S*[\\/])?(?:pwsh|powershell)(?:\.exe)?)(?:\s|$)', re.I)
DATABASE_TOOL = re.compile(r"^(?:mcp__)?([\w-]+?)__(query|procedure|execute|list_tables|describe_table)$", re.I)
DATABASE_LABEL = re.compile(r"^([\w-]+)\s*·\s*(查询|过程|执行)$")


def tool_identity(step: dict) -> tuple[str, str]:
    raw = str(step.get("rawName") or step.get("name") or "")
    name = str(step.get("name") or raw or "未知工具")
    normalized = raw.casefold()
    if normalized in ("bash", "shell", "exec_command"):
        command = str((step.get("input") or {}).get("command") or "").lstrip()
        category = "PowerShell" if POWERSHELL.match(command) else {"bash": "Bash"}.get(normalized, "Shell")
        return category, category
    if normalized.startswith("mcp__orbit-shell__"):
        shell = normalized.rsplit("__", 1)[-1]
        category = {"powershell": "PowerShell", "bash": "Bash"}.get(shell, "其他")
        return category, category if category != "其他" else name
    database = DATABASE_TOOL.fullmatch(raw) or DATABASE_TOOL.fullmatch(name) or DATABASE_LABEL.fullmatch(name)
    if database:
        source, operation = database.groups()
        operation = {"query": "查询", "procedure": "过程", "execute": "执行",
                     "list_tables": "表列表", "describe_table": "表结构"}.get(operation.casefold(), operation)
        return f"数据库 · {source.casefold()}", operation
    if normalized in {"read", "write", "edit", "multiedit", "glob", "grep", "apply_patch"}:
        return "文件与搜索", name
    if normalized.startswith("mcp__"):
        return "其他 MCP", name
    return "其他", name


def failure_outcome(result: str) -> str:
    result = result.lstrip()
    if USER_DECLINED.match(result):
        return "declined"
    if TOOL_BLOCKED.match(result):
        return "blocked"
    if TIMEOUT.search(result):
        return "timeouts"
    return "failures"


def build_tool_statistics(history: Path, days: int, accounts: set[str] | None,
                          start: date | None = None, end: date | None = None) -> dict:
    today = end or datetime.now(SHANGHAI).date()
    first = start or today - timedelta(days=days - 1)
    groups = {}
    daily = {}
    reasons: dict[tuple[str, str], int] = {}
    for path in history.glob("*.jsonl"):
        try:
            stream = path.open(encoding="utf-8", errors="replace")
        except FileNotFoundError:
            continue
        with stream:
            for line in stream:
                try:
                    record = json.loads(line)
                    if not isinstance(record, dict) or record.get("running"):
                        continue
                    if accounts is not None and str(record.get("account") or "").strip() not in accounts:
                        continue
                    stamp = datetime.fromisoformat(record["timestamp"])
                except (ValueError, KeyError, TypeError):
                    continue
                if stamp.tzinfo is None:
                    continue
                day = stamp.astimezone(SHANGHAI).date()
                if not first <= day <= today:
                    continue
                for step in record.get("timeline") or []:
                    if not isinstance(step, dict) or step.get("kind") != "tool":
                        continue
                    key = tool_identity(step)
                    row = groups.setdefault(key, dict(category=key[0], name=key[1], calls=0,
                        successes=0, errors=0, unknown=0, encodingWarnings=0, timed=0, totalMs=0, maxMs=None,
                        **dict.fromkeys(FAILURE_FIELDS, 0)))
                    day_row = daily.setdefault((day, key[0]), dict(
                        date=day.isoformat(), category=key[0], calls=0, errors=0, encodingWarnings=0,
                        **dict.fromkeys(FAILURE_FIELDS, 0)))
                    row["calls"] += 1
                    day_row["calls"] += 1
                    result = str(step.get("result") or "")
                    if ENCODING_WARNING.search(result):
                        row["encodingWarnings"] += 1
                        day_row["encodingWarnings"] += 1
                    if step.get("isError"):
                        outcome = failure_outcome(result)
                        row[outcome] += 1
                        day_row[outcome] += 1
                        # 旧接口的 errors 保留为非超时项总数。
                        if outcome != "timeouts":
                            row["errors"] += 1
                            day_row["errors"] += 1
                        if outcome == "failures":
                            reason = next((label for label, pattern in FAILURE_REASONS if pattern.search(result)), "原因未识别")
                            reason_key = key[0], reason
                            reasons[reason_key] = reasons.get(reason_key, 0) + 1
                    elif step.get("completed") or step.get("result"):
                        row["successes"] += 1
                    else:
                        row["unknown"] += 1
                    duration = step.get("durationMs")
                    if type(duration) is int and duration >= 0:
                        row["timed"] += 1
                        row["totalMs"] += duration
                        row["maxMs"] = max(row["maxMs"] or 0, duration)
    for row in groups.values():
        row["avgMs"] = round(row["totalMs"] / row["timed"]) if row["timed"] else None
    return {"days": (today - first).days + 1, "from": first.isoformat(), "to": today.isoformat(),
            "rows": list(groups.values()), "daily": list(daily.values()),
            "failureReasons": [{"category": category, "reason": reason, "count": count}
                               for (category, reason), count in reasons.items()]}
