"""审计流水：只追加，不改不删。

谁在什么时候归档了哪段对话、动了哪张任务卡，都留一条。
按用户分开存，普通用户只看得到自己的，管理员看全部。
"""

from __future__ import annotations

import json
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
AUDIT_FILE = ROOT / "super-agent" / "audit.jsonl"


def write(action: str, account: str, target: str = "", role: str = "", detail: dict | None = None) -> dict:
    record = {
        "timestamp": datetime.now().astimezone().isoformat(timespec="seconds"),
        "account": str(account or ""),
        "role": str(role or ""),
        "action": str(action),
        "target": str(target),
        "detail": detail or {},
    }
    try:
        AUDIT_FILE.parent.mkdir(parents=True, exist_ok=True)
        with AUDIT_FILE.open("a", encoding="utf-8", newline="\n") as stream:
            stream.write(json.dumps(record, ensure_ascii=False) + "\n")
    except OSError:
        pass
    return record


def read(limit: int = 200, account: str = "") -> list[dict]:
    """读最近的审计记录。给了 account 就只看这个人的。"""
    records: list[dict] = []
    if not AUDIT_FILE.is_file():
        return records
    try:
        with AUDIT_FILE.open(encoding="utf-8") as stream:
            for line in stream:
                line = line.strip()
                if not line:
                    continue
                try:
                    item = json.loads(line)
                except json.JSONDecodeError:
                    continue
                if not isinstance(item, dict):
                    continue
                if account and str(item.get("account") or "") != account:
                    continue
                records.append(item)
    except OSError:
        return []
    records.reverse()
    return records[:limit]
