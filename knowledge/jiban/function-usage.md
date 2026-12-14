# 基板功能使用频率与日志覆盖

核对范围为正式库 `jiban-mes-prod`（`OrBitXIZC`）。2026-12-11 10:51 起执行只读聚合，按数据库时钟计算向前滚动 7、30、90 天。聚合文件只保留配置标签、命令和计数。每条独立查询有自己的截止时间。统计优先用于定位已观察到事件的功能，确认使用频率时还要检查事件动作和渠道。 [源库快照](snapshot/manifest.json) [事件统计 SQL](../../tasks/jiban-mes-prod/ops/business-flow-audit/telemetry/01-event-log-coverage.sql) [事件统计结果](../../tasks/jiban-mes-prod/ops/business-flow-audit/telemetry/01-event-log-coverage.json)

## 日志覆盖

| 口径 | 近 7 天 | 近 30 天 | 近 90 天 |
| --- | ---: | ---: | ---: |
| `SysEventLog` 全部事件行 | 17,345 | 72,567 | 203,203 |
| 可由 `EventObject` 唯一匹配现有命令的事件行 | 12,363 | 51,071 | 141,297 |
| 可匹配的不同命令 | 296 | 430 | 562 |
| 无法匹配已知命令的事件行 | 4,982 | 21,496 | 61,906 |
| 事件类型 `1` 普通 | 16,884 | 70,086 | 195,255 |
| 事件类型 `2` 警告 | 441 | 2,401 | 7,652 |
| 事件类型 `3` 错误 | 20 | 80 | 296 |

`SysEventLog` 的通用记录包含 `EventType`、应用名、事件对象及消息，缺少结构化的功能动作、执行结果、实际客户端渠道和统一操作 ID。本次把事件对象去前后空格后与 PC 和 OrDroid 的命令或插件名比对，同一个标签须唯一映射到命令。全部 141,297 条匹配行是普通事件。90 天内 7,652 条警告、296 条错误均没有通过事件对象匹配到命令，不能归入功能级失败率。消息包含“按钮、点击、单击”等线索的 78 行均属于无法归属命令的错误记录。 [日志字段](snapshot/columns.jsonl#L26814) [事件类型及写入](snapshot/sql/dbo/SysWriteInEventLog.sql#L8) [动作关键词聚合](../../tasks/jiban-mes-prod/ops/business-flow-audit/telemetry/03-event-log-action-clues.json)

日志写入过程允许按应用关闭记录，`Kanban`、特定用户迁移条件及报表服务器也有跳过条件。当前 `ClearLogData` 正文在历史清理语句之前已经返回，无法据此推出系统存在 60 天保留期。本次接近 90 天起点可见事件，日志连续性及各客户端是否完整写入仍需运行侧取证。 [日志写入条件](snapshot/sql/dbo/SysWriteInEventLog.sql#L25) [清理过程](snapshot/sql/dbo/ClearLogData.sql#L13)

## 可归属的命令事件

[逐命令事件频率表](flow-config/usage-by-command.md)可查看全部已知命令的 7、30、90 天事件数。PC 和 OrDroid 同命令发布共用一行，渠道证据单列说明。

下表按 90 天内可归属到命令的全部事件行抽出前十项，混合了打开、关闭及其它普通事件。同一次会话可产生多条事件。名称以正式库插件配置为准。 [正式库插件配置](snapshot/tables/SysPlugIn.jsonl) [按命令计数](../../tasks/jiban-mes-prod/ops/business-flow-audit/telemetry/01-event-log-coverage.json)

| 命令与名称 | 近 7 天 | 近 30 天 | 近 90 天 |
| --- | ---: | ---: | ---: |
| `SMTP` SMT 上料 | 1,656 | 6,435 | 18,043 |
| `DSSS` 炉后目检 | 628 | 2,492 | 6,816 |
| `SMTM` SMT 转工单 | 603 | 2,244 | 6,210 |
| `DDJTV` 设备点检(TV) | 451 | 1,828 | 5,010 |
| `DIPTE` 线外测试扫描 | 340 | 1,464 | 4,875 |
| `SMTU` SMT 卸料 | 449 | 1,798 | 4,853 |
| `DCSR` 单板维修 | 348 | 1,435 | 4,045 |
| `DIPU` DIP 上线 | 320 | 1,366 | 3,882 |
| `ABNOR` 查询异常履历 | 359 | 1,417 | 3,744 |
| `RUKQ` 维修计件工资查询 | 323 | 1,296 | 3,607 |

`CKDF`、`AGUA`、`ACLWB` 近 90 天分别有 22、2、8 行命中，`ALFL`、`ASOS`、`APIGA` 在这个日志口径下未匹配到事件。多次扫描、批量记录和存储过程交易明细与打开事件应分别比对。 [逐命令聚合结果](../../tasks/jiban-mes-prod/ops/business-flow-audit/telemetry/01-event-log-coverage.json)

## 渠道能分到哪一步

| 事件归属依据 | 近 7 天 | 近 30 天 | 近 90 天 |
| --- | ---: | ---: | ---: |
| `EventObject` 唯一对应 PC 发布目录的命令或名称 | 7,989 | 33,728 | 93,420 |
| `EventObject` 命中双渠道的同一命令 | 4,370 | 17,311 | 47,845 |
| `EventObject` 唯一对应 OrDroid 发布目录的命令或名称 | 4 | 32 | 32 |
| 应用字段写 `OrDroid` 的全部事件 | 255 | 1,086 | 2,663 |

90 天内应用标签为 `OrDroid` 的行均无法从事件对象映射到命令。反过来，32 条只匹配 OrDroid 发布目录的事件，其应用标签也没有写 `OrDroid`。同一命令可同时发布到 PC 与 OrDroid，因此目录匹配结果表示候选发布，应用名表示日志写入者的标签。缺少实际客户端标识时，双渠道命令的使用量无法拆分。 [渠道交叉聚合](../../tasks/jiban-mes-prod/ops/business-flow-audit/telemetry/03-event-log-action-clues.json) [插件渠道和对象](plugin-channels.md)

## 其它可用证据

| 证据 | 可回答的问题 | 已验证限制 |
| --- | --- | --- |
| `SysUser`、`Resource` 的 `LatestActivePlugin/LatestActiveDate` | 当前维护的末次活动时间窗覆盖 | 7/30/90 天分别有 145/190/233 个账号行和 87/112/126 个资源行。插件值按命令、名称、插件 ID 做精确匹配均未命中。每行只保留最近状态，无法回溯次数。 [末次活动聚合](../../tasks/jiban-mes-prod/ops/business-flow-audit/telemetry/02-latest-active-coverage.json) |
| `DataChain` | 指定事务写进产品数据链的行数 | `TxnBase_DataChainMainLine` 把 `I_PlugInCommand` 写进列名为 `PluginId` 的字段。建议按具体写入过程解释计数，一个操作可以插入不止一行。 [数据链写入](snapshot/sql/dbo/TxnBase_DataChainMainLine.sql#L39) |
| `SqlProcedureIssueLog`、`ProcExecLog` | 已接入记录的过程异常或执行日志 | 字段以过程名、问题类型、时间和消息为主。共享过程对应多个发布，过程行不能直接按命令拆分。以 `ACLWB` 为例，查询过程仅在异常分支插入问题日志。 [过程执行日志字段](snapshot/columns.jsonl#L18435) [问题日志字段](snapshot/columns.jsonl#L28386) [ACLWB 异常写入](snapshot/sql/dbo/Query_AgingCabinetLoadMaintStatsDoMethod.sql#L98) |

运行侧如能提供客户端打开、按钮执行和结果事件的实际写入定义，可以逐项核对上表的可归属统计。新增证据至少需要功能命令、渠道、动作标识、结果和可去重的操作 ID。全量打开排行、按钮使用次数、功能级失败率及无日志功能的真实使用次数仍待这类证据支持。
