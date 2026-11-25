"""PreToolUse hook：Bash 里禁止裸调 python / python3 / py。

Windows 上的系统 `python` 是 WindowsApps 别名桩：退出码 49、无任何输出。
看到 exit 49 时人会误以为库或凭据坏了，实际只是解释器用错。
本仓库一律用 `.venv/Scripts/python.exe`。

判定方式：把命令按 `;`、`&&`、`||`、`|`、换行拆段，只看每段第一个词
（跳过 `VAR=值` 形式的环境变量前缀和 `&` / `then` / `do` 之类的 shell 关键字）。
第一个词是 python/python3/py 且路径里不含 `.venv` 就阻断。
"""

from __future__ import annotations

import json
import re
import sys

SHELL_KEYWORDS = {"&", "then", "do", "else", "{", "(", "!", "exec", "command", "time"}
BARE = {"python", "python3", "python.exe", "python3.exe", "py", "py.exe", "pyw", "pyw.exe"}
SEGMENT_SPLIT = re.compile(r"[;&|\n]+")
ASSIGN = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*=")


def fail(message: str) -> int:
    sys.stderr.buffer.write(message.encode("utf-8"))
    return 2


def offending_segment(command: str) -> str | None:
    for raw in SEGMENT_SPLIT.split(command):
        words = raw.strip().split()
        while words and (words[0] in SHELL_KEYWORDS or ASSIGN.match(words[0])):
            words = words[1:]
        if not words:
            continue
        head = words[0].strip("\"'")
        name = re.split(r"[/\\]", head)[-1].lower()
        if name in BARE and ".venv" not in head.lower():
            return raw.strip()
    return None


def main() -> int:
    try:
        payload = json.loads(sys.stdin.buffer.read().decode("utf-8", "replace") or "{}")
    except json.JSONDecodeError:
        return 0

    command = (payload.get("tool_input") or {}).get("command") or ""
    if not isinstance(command, str) or not command:
        return 0

    hit = offending_segment(command)
    if hit is None:
        return 0

    return fail(
        f"禁止裸调 python：`{hit}`。\n"
        "系统 `python` 是 WindowsApps 别名桩，退出码 49、无输出，"
        "会被误判成库或凭据有问题。\n"
        "改用 `.venv/Scripts/python.exe`（读脚本时加 `-I`）。"
    )


if __name__ == "__main__":
    raise SystemExit(main())
