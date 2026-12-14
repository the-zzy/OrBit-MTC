# 基板排查续查摘要

目标是理解每个基板功能的实际逻辑，串联工厂业务流，并按影响给排查任务排序。后续先读这页，再打开目标命令或专题；其他聊天过程无需回读。

工作台「功能」和「逻辑」可以按命令、名称、元对象、按钮、表名和配置绑定的过程反查。选中逻辑节点后，展开对应命令查看过程清单和本地定义状态。新增源码来自随后一次基板正式库只读拉取，保存于 `library/jiban/_procedures/`。原有 SQLite、逐功能逻辑文档及审查报告仍按各自的快照时间使用。 [查找手册](function-lookup.md)

| 要查什么 | 从哪里进入 |
| --- | --- |
| 已知命令、按钮、过程、表或错误提示 | [全功能排查索引](triage/README.md)；离线命令见下 |
| 只知道症状，需决定先后或找首查数据 | [排查手册](troubleshooting.md) |
| 要追一个功能的全部分支和读写 | [逐功能源码逻辑](logic/README.md) |
| 要查业务交接、工作流和真实活跃情况 | [工厂业务流与实绩](factory-flow-review.md) |

## 已确认的基线

- 正式源为 `jiban-mes-prod / OrBitXIZC`。配置与 SQL 为 2026-12-11 只读快照，功能事件同日取样，领料异常补查至 12 月 14 日。查新故障须按实际发生时间验证。
- 已覆盖 1,501 个发布入口。P1/P2/P3/U 分别是 425/761/147/168 个，表示默认排查先后。真实故障以停线、错账、误放行、受影响范围和是否仍在持续为准。
- 配置有 213 个流程根、214 个版本，192 个版本启用。30 天的正产出日报及 SKD 扫描合并识别 31 个版本，纳入已有完工量的新建工单后为 37 个。日志 30 天有 430 个命令可归属事件，事件量不能直接作为按钮点击或实际终端量。
- 已人工核对生产/质量、仓储/接口和平台/权限代表场景。其他入口有自动提取的源码证据。168 个 U 级入口仍需补正文或动态路径证据，118 个入口的跨功能关系尚未确认；两组可能重叠。

## 后续排查方式

```powershell
& .\.venv\Scripts\python.exe -I -X utf8 knowledge/jiban/triage.py route 'B 面完工数偏高'
& .\.venv\Scripts\python.exe -I -X utf8 knowledge/jiban/triage.py find DSSS --action BtnClear
& .\.venv\Scripts\python.exe -I -X utf8 knowledge/jiban/triage.py find DCBotMinScan --writes
& .\.venv\Scripts\python.exe -I -X utf8 knowledge/jiban/triage.py queue
```

一条任务先收集命令、渠道、按钮、时间、原始消息和实际单据或批号。找到最后一次成功落库或状态变更，再核对下一步条件。查既有功能优先用实际配置及正式源码，历史任务仅作线索。发布与写入按仓库规则办理。 [数据来源与复验](README.md) · [仓库指引](../../AGENTS.md)
