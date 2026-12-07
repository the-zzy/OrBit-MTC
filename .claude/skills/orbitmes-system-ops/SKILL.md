---
name: orbitmes-system-ops
description: 排查 OrBitXICH、OrBitXIZC 的 SQL Server 活动请求、慢请求、会话阻塞和等待，或通过 DBCC INPUTBUFFER 查看指定 SPID 最近提交的命令。
---

# OrBitMES 系统运维

1. 查看现场活动请求时，使用 [active-requests.sql](references/active-requests.sql)。`@SessionID = NULL` 时列出两个业务库中 SPID 大于 50 的活动请求，按耗时降序排列。已知 SPID 时可填入该参数，数据库过滤仍然生效。
2. 查看指定会话最近提交的命令时，使用 [input-buffer.sql](references/input-buffer.sql)，将示例 SPID `620` 换成在目标 SQL Server 实例上确认的当前 SPID。排查阻塞时优先看 `BlkBy` 中的正数 SPID。空闲的阻塞会话可能没有活动请求行，仍可单独查它的输入缓冲区。

`SQLStatement` 显示请求关联的 SQL 文本，`DBCC INPUTBUFFER` 显示会话最近提交的输入。排查时结合 `SPID`、`BlkBy`、`LastWaitType` 和 `ElapsedMS` 判断。

收到执行请求后，按项目根目录 `AGENTS.md` 核对目标环境和执行入口权限。执行活动请求查询前，将填好参数的实际 SQL 保存到任务目录，按 `plans/sql-file-review.md` 完成审查和验证。查询生成的 `KillID` 和 `KKKill` 是命令文本。实际执行 `KILL` 须取得明确授权，并在执行前重新确认目标实例和会话。
