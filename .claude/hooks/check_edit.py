"""PreToolUse hook：Edit 参数与锚点体检。

上周实际踩的坑（184 条工具报错里的 22 条）：
- 10 次少传 `file_path`（只给了 old_string/new_string/replace_all），Edit 直接 InputValidationError。
- 12 次锚点没命中（old_string 在文件里不存在，或出现多处），每条都要多跑一轮。

这里在 Edit 真正执行前拦一次，把「等工具报错」变成「当场说清楚该怎么改」。
退出码 2 = 阻断，stderr 回喂给模型当原因。
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

MAX_FILE_BYTES = 1_500_000
MAX_ANCHOR_CHARS = 4_000


def fail(message: str) -> int:
    sys.stderr.buffer.write(message.encode("utf-8"))
    return 2


def resolve(path: str, cwd: str) -> Path | None:
    p = Path(path)
    candidates = [p] if p.is_absolute() else [Path(cwd) / p if cwd else p, p]
    for c in candidates:
        if c.exists():
            return c
    return candidates[0] if candidates else None


def main() -> int:
    try:
        payload = json.loads(sys.stdin.buffer.read().decode("utf-8", "replace") or "{}")
    except json.JSONDecodeError:
        return 0

    tool_input = payload.get("tool_input") or {}
    if not isinstance(tool_input, dict):
        return 0

    file_path = tool_input.get("file_path")
    if not isinstance(file_path, str) or not file_path.strip():
        return fail(
            "Edit 缺少 `file_path` 参数。\n"
            "Edit 只认 `file_path`（绝对路径或相对仓库根目录的路径），"
            "写成 `path` / `file` 会被工具层拒掉。\n"
            "正确形态：{\"file_path\": \"e:/OrBitMES/server/app.py\", "
            "\"old_string\": \"...\", \"new_string\": \"...\", \"replace_all\": false}"
        )

    old_string = tool_input.get("old_string")
    new_string = tool_input.get("new_string")
    if not isinstance(old_string, str) or not old_string:
        return fail("Edit 缺少 `old_string`。要替换的原文不能为空字符串。")
    if not isinstance(new_string, str):
        return fail("Edit 缺少 `new_string`。")

    if len(old_string) > MAX_ANCHOR_CHARS:
        return fail(
            f"锚点太长（{len(old_string)} 字符 > {MAX_ANCHOR_CHARS}），不要整段贴原文。\n"
            "长锚点一旦前面被改过就必然匹配失败，白跑一轮。\n"
            "改成一行短且唯一的锚点（例如 `        INSERT INTO #KitOn (SLotNO, LotProductId, LotSN)`）。"
        )

    cwd = payload.get("cwd") or ""
    target = resolve(file_path, cwd)
    if target is None:
        return fail(f"找不到文件：{file_path}")
    if not target.exists():
        return fail(
            f"文件不存在：{file_path}\n"
            "先用 Glob 定位真实路径再改，别手拼路径。"
        )
    if not target.is_file():
        return fail(f"{file_path} 不是文件，不能 Edit。")
    try:
        if target.stat().st_size > MAX_FILE_BYTES:
            return 0
        with open(target, "r", encoding="utf-8", errors="replace", newline="") as fh:
            raw = fh.read()
    except OSError as exc:
        return fail(f"读文件失败：{exc}")

    # 文件可能是 CRLF，模型给的锚点里是 LF → 两种都试，别误伤
    variants = [raw]
    if "\r\n" in raw:
        variants.append(raw.replace("\r\n", "\n"))
    if "\r" in raw:
        variants.append(raw.replace("\r", "\n"))

    count = 0
    for text in variants:
        count = max(count, text.count(old_string))
    if count == 0:
        preview = old_string[:120].replace("\n", "\\n")
        return fail(
            f"锚点在 {target} 里没命中（出现 0 次）。\n"
            f"old_string 开头：{preview}\n"
            "先 Read 目标片段，把锚点换成文件里的原文（含缩进），"
            "取短且唯一的一行；同一文件被改过之后旧锚点就失效了。"
        )
    if count > 1 and not tool_input.get("replace_all"):
        preview = old_string[:120].replace("\n", "\\n")
        return fail(
            f"锚点在 {target} 里出现 {count} 次，replace_all=false 会失败。\n"
            f"old_string 开头：{preview}\n"
            "往后多带一两行上下文让它唯一，或者显式改 replace_all=true。"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
