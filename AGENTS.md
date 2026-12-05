# OrBitMES

部署或修改存储过程、执行复杂 SQL 或写库 SQL 时，先将实际执行内容保存为任务目录下的 SQL 文件，按 [SQL 文件审查机制](plans/sql-file-review.md) 委派 GPT‑6.2 Sol 审查并完成验证，再执行。

Bash 和 PowerShell 调用项目 Python 时统一使用 `.venv/Scripts/python.exe -I -X utf8`。读写文本文件时显式指定实际编码，新建文本默认使用 UTF-8。详见 [Python 解释器和输出编码](.claude/rules/python-utf8.md)。
