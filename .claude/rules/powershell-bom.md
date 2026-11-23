# PowerShell 脚本编码

Windows PowerShell 5.1 按 ANSI 读取无 BOM 的脚本，中文会乱码或报引号错误。

- 含非 ASCII 字符的 `.ps1` 一律写 UTF-8 with BOM（`EF BB BF`）；纯 ASCII 可以不带。
- `PostToolUse` hook `.claude/hooks/check_ps1_bom.py` 会在写入后检查，不合规就把原因回喂给模型。
- 生成或重写脚本时显式写 BOM，不要用默认文本模式覆盖已有 BOM。
