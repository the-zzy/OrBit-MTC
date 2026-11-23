"""PreToolUse hook：阻止把 secrets/ 里的凭据读进对话。

`permissions.deny` 只覆盖 Read 工具；Bash、Grep、Glob 仍可能读到同一批文件。
本 hook 在这些工具执行前拦截引用了 secrets 路径的调用。

退出码 2 = 阻断，stderr 回喂给模型当原因。
"""

from __future__ import annotations

import json
import re
import sys

SECRET_PATH = re.compile(r"secrets[/\\]", re.IGNORECASE)
READ_VERBS = re.compile(
    r"\b(cat|type|more|less|head|tail|strings|findstr|grep|rg|Get-Content|Select-String|Import-Csv|"
    r"python|python3|node|sqlcmd|copy|xcopy|cp)\b",
    re.IGNORECASE,
)
SECRET_WORD = re.compile(r"(^|[\s\"'=])(\./)?secrets($|[\s\"'\\/])", re.IGNORECASE)
SECRET_TARGET = re.compile(r"(^|[\\/])secrets([\\/]|$)", re.IGNORECASE)
EXCLUDE_OPT = re.compile(r"--exclude(?:-dir)?(?:=|\s+)\S*secrets\S*", re.IGNORECASE)


def fail(message: str) -> int:
    sys.stderr.buffer.write(message.encode("utf-8"))
    return 2


def mentions_secrets(text: str) -> bool:
    cleaned = EXCLUDE_OPT.sub(" ", text)
    if SECRET_PATH.search(cleaned):
        return True
    return bool(SECRET_WORD.search(cleaned) and READ_VERBS.search(cleaned))


def main() -> int:
    try:
        payload = json.loads(sys.stdin.buffer.read().decode("utf-8", "replace") or "{}")
    except json.JSONDecodeError:
        return 0

    tool = str(payload.get("tool_name") or "")
    tool_input = payload.get("tool_input") or {}
    if not isinstance(tool_input, dict):
        return 0

    hit = False
    if tool in {"Read", "Grep", "Glob", "LS", "NotebookRead"}:
        for key in ("file_path", "path", "pattern", "notebook_path"):
            value = tool_input.get(key)
            if isinstance(value, str) and SECRET_TARGET.search(value):
                hit = True
                break
    elif tool in {"Bash", "PowerShell", "shell"}:
        command = tool_input.get("command")
        if isinstance(command, str) and mentions_secrets(command):
            hit = True

    if not hit:
        return 0

    return fail(
        "secrets/ 里的凭据不读进对话。请改用 secrets/{名字}.env 由脚本自行加载，"
        "不要在命令或搜索里引用该目录。"
    )


if __name__ == "__main__":
    raise SystemExit(main())
