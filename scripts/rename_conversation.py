"""给工作台对话改名。

工作台没有重命名接口：对话标题是从 jsonl 首条记录的 user 文本截前 40 字生成的
（server/app.py 的 conversation_title + record_user_text）。
所以改名 = 改首条记录的 user 字段；prompt 字段保持原样（页面上下文不受影响）。

用法：
    .venv/Scripts/python.exe -I scripts/rename_conversation.py <会话id> <新标题>
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONV_DIR = ROOT / "super-agent" / "conversations"


def main() -> int:
    if len(sys.argv) < 3:
        print("用法: rename_conversation.py <会话id> <新标题>")
        return 2
    conv_id, title = sys.argv[1], sys.argv[2]
    path = CONV_DIR / f"{conv_id}.jsonl"
    if not path.exists():
        print(f"找不到对话文件: {path}")
        return 1

    lines = path.read_text(encoding="utf-8").split("\n")
    first = json.loads(lines[0])
    old = first.get("user", "")

    first["user"] = title
    lines[0] = json.dumps(first, ensure_ascii=False)
    path.write_text("\n".join(lines), encoding="utf-8")

    print(f"对话   : {conv_id}")
    print(f"原首句 : {old}")
    print(f"现首句 : {title}")
    print(f"页面标题: {title[:40]}")
    print("（工作台每次请求都重读 jsonl，刷新页面即可看到，不用重启服务）")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
