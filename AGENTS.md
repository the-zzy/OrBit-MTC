# OrBitMES

部署或修改存储过程、执行复杂 SQL 或写库 SQL 时，先将实际执行内容和回滚文件保存到任务目录，按 [SQL 文件部署机制](plans/sql-file-review.md) 核对后，由管理员档 Agent 调用 `orbit-deployment.publish_sql` 发布。没有审查模型，调用即执行；只对用户明确要求上线的 SQL 调用。

直连 SQL Server 前先核对目标环境及当前执行入口的网络权限。已知沙箱禁止访问目标库时，优先使用有访问权限的现有 MCP 入口（如适用），或对本次命令使用受控的网络授权。出现套接字权限错误后，切换入口或申请授权，避免在同一沙箱内重复尝试。SQL 语法验证入口默认连接超时 5 秒，可通过 `-ConnectTimeoutSeconds` 为已知高延迟的连接单独调整。

Bash 和 PowerShell 调用项目 Python 时统一使用 `.venv/Scripts/python.exe -I -X utf8`。读写文本文件时显式指定实际编码，新建文本默认使用 UTF-8。详见 [Python 解释器和输出编码](.claude/rules/python-utf8.md)。
