"""PostToolUse hook：含非 ASCII 字符的 .ps1 必须是 UTF-8 with BOM。

Windows PowerShell 5.1 按 ANSI 读取无 BOM 脚本，中文会乱码或报引号错误。
纯 ASCII 脚本不需要 BOM，直接放行。
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

BOM = b"\xef\xbb\xbf"
UTF16_BOMS = (b"\xff\xfe", b"\xfe\xff")


def main() -> int:
    try:
        payload = json.loads(sys.stdin.buffer.read().decode("utf-8", "replace") or "{}")
    except json.JSONDecodeError:
        return 0

    tool_input = payload.get("tool_input") or {}
    raw = tool_input.get("file_path") or tool_input.get("path") or ""
    if not raw:
        return 0

    path = Path(str(raw))
    if not path.is_absolute():
        path = Path(str(payload.get("cwd") or ".")) / path
    if path.suffix.lower() != ".ps1":
        return 0

    try:
        data = path.read_bytes()
    except OSError:
        return 0

    if data.startswith(BOM) or data.startswith(UTF16_BOMS):
        return 0

    try:
        data.decode("ascii")
    except UnicodeDecodeError:
        message = (
            f"{path} 含非 ASCII 字符但没有 UTF-8 BOM。"
            "Windows PowerShell 5.1 会把无 BOM 的脚本按 ANSI 读取，中文会乱码或报引号错误。"
            "请用 UTF-8 with BOM 重写这个文件。"
        )
        sys.stderr.buffer.write(message.encode("utf-8"))
        return 2

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
