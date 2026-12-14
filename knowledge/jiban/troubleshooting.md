# 基板 MES 排查手册

从症状找首查链路，再按命令定位实际按钮、过程和数据键。[全功能排查索引](triage/README.md)覆盖 PC 和 OrDroid 的 1,501 个发布入口，区分已确认的业务写入、表依赖、共享过程和源码缺口。证据以 2026-12-11 的正式配置与源码快照为准。 [采集清单](snapshot/manifest.json)

## 收到任务先看什么

| 现场描述 | 首查 | 用什么判断 |
| --- | --- | --- |
| 多条线同时扫不动，或同批号错站 | 实际命令、工单 `MOId`、批号 `LotId`、当前和下一 `WorkflowStepId`，再看工作流版本和路径 | 批号当前状态、最后一次数据链移站、目标规程与现场工位是否一致。 [生产与过站](triage-reviewed/production.md) |
| SMT 上错料、转单后仍显示上个工单 | `SMTP/SMTM`，比对实际线别、机号、站位、面别、物料批号和新旧工单 | 核对 `LotOnSMT` 现态、`MOLotOnRecord` 追溯以及转单后是否重新复核。 [SMT 首查](triage-reviewed/production.md) |
| B 面完工数跳高、同板扫两次 | `DSSS` 炉后 B 面动作，从 `MOId`、`LotSN`、规程和面别核对 `DCBotMinScan` | 正式过程对命中重复的板跳过写入和过站。最终完工量按 `LotSN` 分组取最大 `FrameQnty` 再相加。 [去重](snapshot/sql/dbo/Txn_AOIAutoScanBSide.sql#L841) · [完工量](snapshot/sql/dbo/Txn_AOIAutoScanBSide.sql#L953) |
| DIP 测试或下线报未写号，维修后回不到工位 | 区分取号、写号、测试和下线的实际命令，按 `LotId` 对照当前路线及写号记录。维修保留 `WorkflowDefectId` | 路线的写号前置和已存在的写号记录是两层条件。返工换过工单时，结合数据链复原原工单。 [DIP 与维修](triage-reviewed/production.md) |
| 领料、入库或发货卡住，数量可能重复 | 先找业务单据、行、料批、箱、栈板或小车号。沿采购点收、质检、库存状态、出库及外部回执逐层核对 | 用同一业务键确认最后成功写入的位置，先判断已落账、仍待处理、主动拦截或外部回执未知。 [仓储与接口](triage-reviewed/logistics.md) |
| 终端显示成功，SAP 或 AGV 仍无动作 | 定位实际过程和本地任务号，查本地状态、消息及接口记录 | 返回码、MES 本地写入和外部确认可以处于不同阶段。按各动作的真实状态字段核对。 [接口与设备](triage-reviewed/platform.md) |
| 同命令一个端有功能、另一端无权限，或多人同时消失 | 区分 PC / OrDroid 发布，核对象关联、菜单、授权对象、动作和用户组 | 同名命令可走不同发布配置，先确认实际渠道和动作的映射。 [权限与终端](triage-reviewed/platform.md) |
| 报表少数或为空，现场操作仍然正常 | 从实际按钮的过程、日期边界、状态过滤和结果字段开始，同时核对负责写入的上游动作 | 区分查询没有读到、上游尚未写入、记录进入了其他渠道或业务分支。 [功能内部逻辑](logic/README.md) |

实际事件按影响升级。多线停工、错误放行、重复发运或错账需优先确认影响范围。单批次阻塞查最后成功的节点。只影响查询展示时，先核对入参和过滤条件。

## 全量索引如何分级

| 级别 | 默认排查顺序 |
| --- | --- |
| P1 | 人工核对的主链入口，或入口过程可直接写工单、批次、路由、质量、库存发运和全局权限等关键表。遇到实际中断、错账、错站或质量放行异常时优先查 |
| P2 | 下游过程可写关键数据、可见其他业务表写入，或 30 天内有至少 30 条可归属的事件。30 条是索引排序阈值，事件频率用于估计涉及面 |
| P3 | 当前可见路径以取数、显示为主，且没有触发更高等级规则 |
| U | 正文、动态路径、对象绑定或外部制品需要补证据。按实际症状和影响范围决定先后 |

关键写入通过 SQL 语法节点识别。过程链最多向下跟两层显式调用，脚本内调用为文本候选。一个存储过程可被多个命令、按钮共用，存在某个写入分支只说明该源码具备此行为。历史事件来自 12 月 11 日的 `SysEventLog` 采集，以命令归属，不能按同名发布拆实际终端。 [事件说明](function-usage.md) · [工作流实绩](workflow-activity.md)

## 离线查命令、消息、过程名与表名

在项目根目录执行：

```powershell
& .\.venv\Scripts\python.exe -I -X utf8 knowledge/jiban/triage.py route 'B 面完工数偏高'
& .\.venv\Scripts\python.exe -I -X utf8 knowledge/jiban/triage.py find DSSS --action BtnClear
& .\.venv\Scripts\python.exe -I -X utf8 knowledge/jiban/triage.py find CKDF --channel OrDroid
& .\.venv\Scripts\python.exe -I -X utf8 knowledge/jiban/triage.py find DCBotMinScan --writes
& .\.venv\Scripts\python.exe -I -X utf8 knowledge/jiban/triage.py find '车号与工单不匹配'
& .\.venv\Scripts\python.exe -I -X utf8 knowledge/jiban/triage.py queue
```

已知命令优先按命令查。只知道现象时，可用上表找入口，也可用返回提示中的关键词查。排查记录保留命令、实际渠道、按钮、时间、工单或批号等业务键、首个错误提示和最后一笔成功记录。

### 重建

```powershell
& knowledge/jiban/extract_logic.ps1
& .\.venv\Scripts\python.exe -I -X utf8 knowledge/jiban/triage.py build
```
