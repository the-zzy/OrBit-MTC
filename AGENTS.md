# OrBitMES

查询或修改功能时，先确认目标库和功能，优先查看 `library/{plant}/{command}/` 中的 `object.json` 和关联 SQL 源码（存储过程源码统一在 `library/{plant}/_procedures/`，功能目录只留过程名），以实际代码为依据；`tasks/` 的历史记录、备份和交付文件只作为背景与追溯，不能代替当前源码。修改已有功能时优先在确认后的功能源码文件上直接修改，不为每次编辑另建源码副本；同名或多版本不一致时先核对来源，不能随意覆盖。`library/` 可能是历史拉取的快照，未与目标数据库核对时不得声称它与线上一致。部署仍按以下流程准备执行快照和回滚材料。

部署或修改存储过程、执行复杂 SQL 或写库 SQL 时，先将实际执行内容和回滚文件保存到任务目录，按 [SQL 文件部署机制](plans/sql-file-review.md) 核对后，由管理员档 Agent 调用 `orbit-deployment.publish_sql` 发布。没有审查模型，调用即执行；只对用户明确要求上线的 SQL 调用。

本机开发例外：用户明确要求时，可在完全权限档使用 `orbit-local-sql` 操作固定的本机 `orbit_jiban_local` 库。该入口使用 Windows 身份验证，不适用于其他数据库或正式环境；修改过程前保存原定义。正式环境仍须走上述发布流程。

功能 SQL 源码可通过 `orbit-local-sql` 的 `add_procedure_source` 或 `edit_procedure_source` 在 `library/` 中新增或原地编辑。用差异说明本次改动，保留原有业务注释，避免往文件里追加修改日志。

直连 SQL Server 前先核对目标环境及当前执行入口的网络权限。已知沙箱禁止访问目标库时，优先使用有访问权限的现有 MCP 入口（如适用），或对本次命令使用受控的网络授权。出现套接字权限错误后，切换入口或申请授权，避免在同一沙箱内重复尝试。SQL 语法验证入口默认连接超时 5 秒，可通过 `-ConnectTimeoutSeconds` 为已知高延迟的连接单独调整。

Bash 和 PowerShell 调用项目 Python 时统一使用 `.venv/Scripts/python.exe -I -X utf8`。读写文本文件时显式指定实际编码，新建文本默认使用 UTF-8。详见 [Python 解释器和输出编码](.claude/rules/python-utf8.md)。
