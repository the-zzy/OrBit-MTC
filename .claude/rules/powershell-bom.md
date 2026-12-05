# PowerShell 脚本编码

Windows PowerShell 5.1 按 ANSI 读取无 BOM 的脚本，中文会乱码或报引号错误。

- 含非 ASCII 字符的 `.ps1` 一律写 UTF-8 with BOM（`EF BB BF`）；纯 ASCII 可以不带。
- `PreToolUse` hook `.claude/hooks/check_ps1_bom.py` 在 `Write` 落地前按 `content` 判定，`PostToolUse` 在 `Edit` 后读盘复查；不合规就阻断并把原因回喂给模型。
- 生成或重写脚本时显式写 BOM，不要用默认文本模式覆盖已有 BOM。
- 写入含中文的脚本前，选用能显式保留 BOM 的写入方式，例如 Python 的 `encoding="utf-8-sig"`。现有脚本修改后先检查文件头，再用 PowerShell 解析器检查语法，解析通过后再按任务范围执行。
