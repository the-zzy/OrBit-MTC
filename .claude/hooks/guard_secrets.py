"""PreToolUse hook：挡住把 `secrets/` 里的凭据读进对话。

`permissions.deny` 只覆盖 Read 工具；Bash、Grep、Glob 仍可能读到同一批文件。
本 hook 在这些工具执行前拦截引用了 secrets 路径的调用。

上周的教训：原来的规则「命令里出现 secrets/ 就拦」太粗，
- `ls secrets/`（只看文件名）也被拦 → 14 次白跑；
- 一条复合命令里只有一小段提到 secrets，整条被拦 → 连带后面无关的部分也白写；
- 报错文案只说「不要引用该目录」，没说该怎么改，于是下次照踩。

现在分两种：
- **凭据值**：读内容（cat / head / tail / sed 取值 / python 打开 / grep 整行）→ 仍然阻断。
- **只要名字**：`ls secrets/`、`Glob secrets/*`、`git ls-files`、`grep -oE '^[A-Za-z_]+=' secrets/x.env`
  （只吐变量名）→ 放行。

脚本要连库，让脚本自己加载凭据：用 `scripts/secret_env.py`，
命令里只出现脚本名，不出现目录名。

退出码 2 = 阻断，stderr 回喂给模型当原因。
"""

from __future__ import annotations

import json
import re
import sys

SECRET_PATH = re.compile(r"secrets[/\\]", re.IGNORECASE)
SECRET_WORD = re.compile(r"(^|[\s\"'=])(\./)?secrets($|[\s\"'\\/])", re.IGNORECASE)
SECRET_TARGET = re.compile(r"(^|[\\/])secrets([\\/]|$)", re.IGNORECASE)
EXCLUDE_OPT = re.compile(r"--exclude(?:-dir)?(?:=|\s+)\S*secrets\S*", re.IGNORECASE)

# 读内容的动作
CONTENT_VERBS = re.compile(
    r"\b(cat|type|more|less|head|tail|strings|findstr|grep|rg|Get-Content|Select-String|"
    r"Import-Csv|python|python3|node|sqlcmd|copy|xcopy|cp)\b",
    re.IGNORECASE,
)
# 只列名字的动作
NAME_ONLY_VERBS = re.compile(
    r"(^|[\s;&|(])(ls|dir|Get-ChildItem|gci|Get-Item|git\s+ls-files|git\s+status)\b",
    re.IGNORECASE,
)
# grep 只吐变量名：-oE '^[A-Za-z_]+='
KEY_NAME_ONLY = re.compile(
    r"(?is)grep\s+[^\n]{0,40}?-o\w*\s+['\"]?\^[^'\"\n]{0,40}="
)
SEGMENT_SPLIT = re.compile(r"[;&|\n]+")


def fail(message: str) -> int:
    sys.stderr.buffer.write(message.encode("utf-8"))
    return 2


def mentions_secrets(text: str) -> bool:
    cleaned = EXCLUDE_OPT.sub(" ", text)
    if SECRET_PATH.search(cleaned):
        return True
    return bool(SECRET_WORD.search(cleaned) and CONTENT_VERBS.search(cleaned))


def segment_is_name_only(segment: str) -> bool:
    """这一段只要文件名/变量名，不涉及凭据值。"""
    if KEY_NAME_ONLY.search(segment):
        return True
    if NAME_ONLY_VERBS.search(segment):
        return True
    return False


def bash_has_content_read(command: str) -> bool:
    """命令里有没有「把 secrets 内容读出来」的动作。"""
    cleaned = EXCLUDE_OPT.sub(" ", command)
    for raw in SEGMENT_SPLIT.split(cleaned):
        seg = raw.strip()
        if not seg:
            continue
        if not mentions_secrets(seg):
            continue
        if segment_is_name_only(seg):
            continue
        # 这一段提到 secrets 且带读内容的动作 → 危险
        return True
    return False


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
    if tool in {"Read", "Grep", "LS", "NotebookRead"}:
        for key in ("file_path", "path", "pattern", "notebook_path"):
            value = tool_input.get(key)
            if isinstance(value, str) and SECRET_TARGET.search(value):
                hit = True
                break
    elif tool == "Glob":
        # Glob 只返回文件名，允许
        for key in ("pattern", "path"):
            value = tool_input.get(key)
            if isinstance(value, str) and SECRET_TARGET.search(value):
                hit = False
                break
    elif tool in {"Bash", "PowerShell", "shell"}:
        command = tool_input.get("command")
        if isinstance(command, str) and mentions_secrets(command):
            hit = bash_has_content_read(command)

    if not hit:
        return 0

    return fail(
        "secrets/ 里的凭据值不读进对话。\n"
        "可以做的：\n"
        "  - 只看文件名：ls secrets/ 、Glob secrets/*\n"
        "  - 只看变量名：grep -oE '^[A-Za-z_]+=' secrets/{名字}.env\n"
        "  - 让脚本自己加载：scripts/secret_env.py（库用法 load_env('jiban-mes-prod')），"
        "命令里只写脚本名，别写目录名\n"
        "不可以做的：cat / head / tail / sed 取值 / python 打开 secrets 下的文件 / grep 整行。"
    )


if __name__ == "__main__":
    raise SystemExit(main())
