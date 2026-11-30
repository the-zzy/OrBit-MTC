# Python 解释器和输出编码

上周 8 次脚本失败是同一个原因：Windows 控制台默认 GBK，Python 往 stdout 写中文时报
`UnicodeEncodeError: 'gbk' codec can't encode character`。

## 解释器

一律用 `.venv/Scripts/python.exe`，加 `-I`（隔离模式，不吃用户 site 和环境变量里的注入）：

```
.venv/Scripts/python.exe -I scripts/xxx.py
```

系统的 `python` 是 WindowsApps 别名桩：退出码 49、无输出。看到 49 就换解释器，
不要怀疑库或凭据。`.claude/hooks/check_python_exe.py` 会直接拦裸调 python。

## 编码

`.claude/settings.json` 已经设了 `PYTHONIOENCODING=utf-8` 和 `PYTHONUTF8=1`，
本会话内所有 Bash 里的 Python 都自动生效。

脚本自己往 stdout 打中文时，再加一道保险更稳（终端、管道、重定向时都一致）：

```python
import sys
try:
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass
```

读文件时显式给编码，别用系统默认：

```python
text = Path("x.sql").read_text(encoding="utf-8", errors="replace")   # 读
Path("x.sql").write_text(text, encoding="utf-8")                     # 写
```

## 大结果

- 脚本输出重定向到文件再筛，不要直接打进对话。
- MCP 查询只取需要的列和行数，超过 30 行先聚合或收窄。
