# OrBitMES

部署或修改存储过程、执行复杂 SQL 或写库 SQL 时，先将实际执行内容保存为任务目录下的 SQL 文件，按 [SQL 文件审查机制](plans/sql-file-review.md) 委派 GPT‑6.2 Sol 审查并完成验证，再执行。

直连 SQL Server 前先核对目标环境及当前执行入口的网络权限。已知沙箱禁止访问目标库时，优先使用有访问权限的现有 MCP 入口（如适用），或对本次命令使用受控的网络授权。出现套接字权限错误后，切换入口或申请授权，避免在同一沙箱内重复尝试。SQL 语法验证入口默认连接超时 5 秒，可通过 `-ConnectTimeoutSeconds` 为已知高延迟的连接单独调整。

Bash 和 PowerShell 调用项目 Python 时统一使用 `.venv/Scripts/python.exe -I -X utf8`。读写文本文件时显式指定实际编码，新建文本默认使用 UTF-8。详见 [Python 解释器和输出编码](.claude/rules/python-utf8.md)。
