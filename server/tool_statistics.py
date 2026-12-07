"""Aggregate tool events from workbench history without exposing their payloads."""

import json
import re
from datetime import date, datetime, timedelta
from pathlib import Path

from server.scheduled_tasks import SHANGHAI

TIMEOUT = re.compile(r"\btimed?\s*out\b|\btimeout(?:expired|_error)?\b|超时|执行超过\s*\d+\s*秒", re.I)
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


def build_tool_statistics(history: Path, days: int, accounts: set[str] | None,
                          start: date | None = None, end: date | None = None) -> dict:
    today = end or datetime.now(SHANGHAI).date()
    first = start or today - timedelta(days=days - 1)
    groups = {}
    daily = {}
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
                        successes=0, errors=0, timeouts=0, unknown=0, timed=0, totalMs=0, maxMs=None))
                    day_row = daily.setdefault((day, key[0]), dict(
                        date=day.isoformat(), category=key[0], calls=0, errors=0, timeouts=0))
                    row["calls"] += 1
                    day_row["calls"] += 1
                    if step.get("isError"):
                        result = str(step.get("result") or "")
                        outcome = "timeouts" if TIMEOUT.search(result) else "errors"
                        row[outcome] += 1
                        day_row[outcome] += 1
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
            "rows": list(groups.values()), "daily": list(daily.values())}
