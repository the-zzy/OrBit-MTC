"""Track database object mismatches from error diagnostics without returning SQL."""

import re
from collections import Counter
from datetime import date, datetime
from pathlib import Path

from server.archive_coverage import records
from server.scheduled_tasks import SHANGHAI
from server.tool_statistics import failure_outcome

IDENTIFIER = r"[\w@$#-]+(?:\.[\w@$#-]+)*"
TOOL_SOURCE = re.compile(r"^(?:mcp__)?([a-z0-9-]+-(?:prod|test))__")
SOURCE = re.compile(r"[a-z0-9-]+-(?:prod|test)")
RESULT_SOURCE = re.compile(r'"(?:env|source)"\s*:\s*"([a-z0-9-]+-(?:prod|test))"')
HOOK_DIAGNOSTICS = (
    ("表或视图", "表在当前库里不存在："),
    ("列", "列名对不上，这些列在表里不存在："),
    ("别名", "别名没定义："),
)
DATABASE_DIAGNOSTICS = tuple((kind, re.compile(pattern, re.I)) for kind, pattern in (
    ("列", rf"invalid column name ['\"]({IDENTIFIER})['\"]|列名\s*['\"]({IDENTIFIER})['\"].{{0,100}}无效"),
    ("表或视图", rf"invalid object name ['\"]({IDENTIFIER})['\"]|对象名\s*['\"]({IDENTIFIER})['\"].{{0,100}}无效"),
    ("别名或限定列", rf"multi-part identifier ['\"]({IDENTIFIER})['\"] could not be bound"),
    ("存储过程", rf"could not find stored procedure ['\"]({IDENTIFIER})['\"]|找不到存储过程\s*['\"]({IDENTIFIER})['\"]"),
))
METADATA_TABLE = re.compile(rf"库里没有\s+({IDENTIFIER})\s+这张表")


def identify_mismatch(result: str, tool: str) -> tuple[str, str, list[str]] | None:
    outcome = failure_outcome(result)
    if outcome == "blocked":
        for kind, label in HOOK_DIAGNOSTICS:
            match = re.search(re.escape(label) + r"\s*([^\r\n]+)", result)
            if match:
                names = [part.strip() for part in re.split("[,、，]", match[1])]
                return "preflight", kind, [name for name in names if re.fullmatch(IDENTIFIER, name)][:8]
        return None
    if outcome != "failures":
        return None
    normalized = result.replace(r"\u0027", "'").replace(r"\u0022", '"')
    for kind, pattern in DATABASE_DIAGNOSTICS:
        matches = dict.fromkeys(name for match in pattern.finditer(normalized) for name in match.groups() if name)
        if matches:
            return "database", kind, list(matches)[:8]
    if match := METADATA_TABLE.search(normalized):
        return "tool", "表或视图", [match[1]]
    if "orbit-local-sql__" in tool and "过程不存在或无法读取原定义" in normalized:
        return "tool", "存储过程", []
    return None


def database_source(step: dict, tool: str, result: str) -> str:
    if match := TOOL_SOURCE.match(tool):
        return match[1]
    if "orbit-local-sql__" in tool:
        return "orbit_jiban_local"
    payload = step.get("input")
    if isinstance(payload, dict):
        explicit = payload.get("source") or payload.get("env_name")
        if isinstance(explicit, str) and SOURCE.fullmatch(explicit):
            return explicit
    match = RESULT_SOURCE.search(result)
    return match[1] if match else ""


def track_schema_mismatches(history: Path, start: date, end: date, accounts: set[str] | None,
                            source: str | None = None, stage: str = "", query: str = "",
                            page: int = 1, size: int = 25) -> dict:
    summary: Counter = Counter()
    matches = []
    seen = set()
    for path in history.glob("*.jsonl"):
        try:
            for record in records(path):
                if record.get("running") or (accounts is not None and str(record.get("account") or "").strip() not in accounts):
                    continue
                try:
                    stamp = datetime.fromisoformat(record["timestamp"])
                except (KeyError, ValueError, TypeError):
                    continue
                if stamp.tzinfo is None:
                    continue
                stamp = stamp.astimezone(SHANGHAI)
                if not start <= stamp.date() <= end:
                    continue
                trace = str(record.get("traceId") or "")
                if not re.fullmatch(r"[A-Za-z0-9-]{1,80}", trace):
                    trace = ""
                if trace:
                    key = path.stem, trace
                    if key in seen:
                        continue
                    seen.add(key)
                for step in record.get("timeline") or []:
                    if not isinstance(step, dict) or step.get("kind") != "tool" or not step.get("isError"):
                        continue
                    result = str(step.get("result") or "")
                    tool = str(step.get("rawName") or step.get("name") or "")[:100]
                    mismatch = identify_mismatch(result, tool)
                    if not mismatch:
                        continue
                    origin, kind, identifiers = mismatch
                    env = database_source(step, tool, result)
                    summary[env, origin] += 1
                    if (source is not None and env != source) or (stage and origin != stage):
                        continue
                    if query and not any(query.casefold() in item.casefold() for item in identifiers):
                        continue
                    matches.append({
                        "timestamp": stamp.isoformat(timespec="seconds"), "source": env, "stage": origin,
                        "kind": kind, "identifiers": identifiers, "tool": tool, "traceId": trace,
                    })
        except FileNotFoundError:
            continue
    matches.sort(key=lambda row: row["timestamp"], reverse=True)
    offset = (page - 1) * size
    return {
        "total": len(matches), "page": page, "pageSize": size, "rows": matches[offset:offset + size],
        "summary": [{"source": env, "stage": origin, "count": count}
                    for (env, origin), count in sorted(summary.items())],
    }
