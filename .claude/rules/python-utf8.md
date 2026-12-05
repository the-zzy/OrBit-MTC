# Python 解释器和输出编码

上周 8 次脚本失败是同一个原因：Windows 控制台默认 GBK，Python 往 stdout 写中文时报
`UnicodeEncodeError: 'gbk' codec can't encode character`。

## 解释器

一律用 `.venv/Scripts/python.exe`，加 `-I`（隔离模式）和 `-X utf8`：

```
.venv/Scripts/python.exe -I -X utf8 scripts/xxx.py
```

系统的 `python` 是 WindowsApps 别名桩：退出码 49、无输出。看到 49 就换解释器，
不要怀疑库或凭据。`.claude/hooks/check_python_exe.py` 会直接拦裸调 python。

## 编码

Bash 和 PowerShell 里的 Python 命令统一使用 `-I -X utf8`。`-I` 会忽略 `PYTHONUTF8` 和 `PYTHONIOENCODING`，所以要用 `-X utf8` 显式启用 UTF-8，让标准输出和标准错误在工具捕获时正确显示。

读文件时显式给编码，别用系统默认：

```python
text = Path("x.sql").read_text(encoding="utf-8")   # 读
Path("x.sql").write_text(text, encoding="utf-8")                     # 写
```

## 大结果

- 脚本输出重定向到文件再筛，不要直接打进对话。
- MCP 查询只取需要的列和行数，超过 30 行先聚合或收窄。
