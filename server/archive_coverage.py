"""Compare execution audit entries with conversation frames without returning their content."""

import json
from datetime import date, datetime
from pathlib import Path

from server.scheduled_tasks import SHANGHAI


def records(path: Path):
    with path.open(encoding="utf-8-sig", errors="replace") as stream:
        for line in stream:
            try:
                record = json.loads(line)
            except json.JSONDecodeError:
                continue
            if isinstance(record, dict):
                yield record


def local_date(record: dict) -> date | None:
    try:
        stamp = datetime.fromisoformat(record.get("timestamp", ""))
    except (ValueError, TypeError):
        return None
    return stamp.astimezone(SHANGHAI).date() if stamp.tzinfo else None


def in_range(record: dict, start: date, end: date) -> bool:
    day = local_date(record)
    return day is not None and start <= day <= end


def build_archive_coverage(audit_file: Path, history: Path, start: date, end: date,
                           active: set[tuple[str, str]]) -> dict:
    totals = dict.fromkeys((
        "matched", "active", "pending", "removed", "writeFailed", "missingFile",
        "missingTrace", "unreadable", "untraceable",
    ), 0)
    runs = {}
    removals = {}
    audit_available = True
    try:
        for index, entry in enumerate(records(audit_file)):
            action, conversation = entry.get("action"), str(entry.get("target") or "")
            if action in ("conversation.delete", "conversation.prune"):
                removals[conversation] = index
            elif action == "agent.run" and in_range(entry, start, end):
                detail = entry.get("detail")
                trace = detail.get("traceId") if isinstance(detail, dict) else ""
                if not isinstance(trace, str) or not trace:
                    totals["untraceable"] += 1
                else:
                    runs[conversation, trace] = (index, detail)
    except FileNotFoundError:
        audit_available = False

    matched, pending, files, unreadable = set(), set(), set(), set()
    for path in history.glob("*.jsonl"):
        try:
            for record in records(path):
                trace = record.get("traceId")
                if not isinstance(trace, str) or not trace:
                    continue
                key = path.stem, trace
                if not record.get("running"):
                    matched.add(key)
                elif record.get("running") and (key in runs or in_range(record, start, end)):
                    pending.add(key)
        except FileNotFoundError:
            continue
        except OSError:
            unreadable.add(path.stem)
        files.add(path.stem)

    for (conversation, trace), (index, detail) in runs.items():
        key = conversation, trace
        if key in matched:
            status = "matched"
        elif key in active:
            status = "active"
        elif conversation in unreadable:
            status = "unreadable"
        elif key in pending:
            status = "pending"
        elif removals.get(conversation, -1) > index:
            status = "removed"
        elif detail.get("archived") is False:
            status = "writeFailed"
        else:
            status = "missingTrace" if conversation in files else "missingFile"
        totals[status] += 1
    return {
        "auditAvailable": audit_available,
        "audited": sum(totals.values()),
        "totals": totals,
        "orphanPending": len(pending - runs.keys() - matched - active),
    }
