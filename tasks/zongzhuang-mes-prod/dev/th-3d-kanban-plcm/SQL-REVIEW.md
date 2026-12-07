# 总装温湿度看板正式库只读试跑

> 需求 2 的部署审查材料包见同目录 `SQL-REVIEW-INPUT.md`（发布文件清单、库内证据、待重点看的位置）。
> 审查会话不连业务库，请以 `SQL-REVIEW-INPUT.md` 里的证据为准。

## 2026-12-07 GPT‑6.2 Sol 审查结论（需求 2）

- 审查编号：`297e9dd631ad43908558e2700af3eed3`
- 模型：`gpt-6.2-sol`；源：`zongzhuang-mes-prod`；`deploy=false`（只审查）
- 提交文件（顺序）：`02-THPlatform_ViewList.sql` → `02-UserCode-plc-device-type.sql` →
  `02-tpdd-register-plc-devices.sql` → `02-APIBP_PLCEnvPull.sql` → `02-Interface_PLC_ValueSetAndGet.sql`
- **结论：blocked（阻断）**。快照依赖顺序（平台 → 取数过程 → 采集入口）审查认为合理，但存在下列阻断项：

| # | 文件 | 阻断问题 |
|---|---|---|
| 1 | 05 `02-Interface_PLC_ValueSetAndGet.sql` | `EXEC dbo.APIBP_PLCEnvPull @I_EndTime = GETDATE()` —— T-SQL 的 EXEC 实参不能写函数表达式，该 ALTER 批次过不了语法检查；须先赋值给局部变量再传。同时未接收过程返回码与输出消息（`RETURN -1`、阈值非法不会被记录）；日志 INSERT 自身失败可能落入外层 CATCH 并改变主流程返回 |
| 2 | 03 `02-tpdd-register-plc-devices.sql` | 脚本内事务：CATCH 中无保存点的 `ROLLBACK` 会撤销调用方整个事务 → 事务应由执行器统一管理；同 SN 已存在时直接跳过（配置有误也不报）；槽位只保证本批五台互异，未核对既有槽位；02 脚本按参数值取父节点，参数漂移会写进别的父节点，应核对实际父节点为 `URC1000003T0` |
| 3 | 04 `02-APIBP_PLCEnvPull.sql` §3~6 | `ISNUMERIC`+`CAST` 部分输入仍会转换失败 → 应用 `TRY_CONVERT`；点位关联未排除已取消项，重复匹配时保留行不确定；每次上传扫描全部启用 PLC 台账，未限定本次上传设备，旧值可落库，缺温度时间时每次调用都新增缺值行；历史分支丢弃单点/非法/非正样本，与「缺值补 0 并标记」口径不一致；日志值=上传原值×0.1、实时点位另乘 Rhythm×PYL，历史×10 能否与实时同口径需样本证明 |
| 4 | 04 §5（LAG / SeedT / SeedH / 解除分支） | 缺值会中断前态：高温→缺值→正常漏写解除，高温→缺值→高温重复触发；首条种子可能取到晚于回填样本的告警，回填或重跑会产生错误事件 → 应按温湿度分别延续最近有效状态、限定种子早于窗口首样本；告警表只有 `NOT EXISTS`，缺唯一约束证据 |
| 5 | 清单与恢复 | `procedures` 传空，但 01/04/05 定义或修改了 `dbo.THPlatform_ViewList`、`dbo.APIBP_PLCEnvPull`、`dbo.Interface_PLC_ValueSetAndGet`；§3.4 只有核心过程旧定义摘要，无法逐行确认，且摘要称省略的 `TypeId='3'` 注释校验实际仍在发布文件里（摘要措辞需更正）；未提供验收脚本、核心过程恢复脚本、设备回滚脚本的**实际内容**；回滚顺序应为先恢复调用方，再按本次实际写入范围恢复对象与数据 |
| 6 | 测试证据 | 没有与本版五个 SQL 快照哈希关联的实测结果；需求 1 的核对与只读预览不能证明本版通过 |

- 待验证项：同一执行器的 `GO` 分批与失败停止、目标库对象与权限、两条既有拉取过程的过滤、五台设备回传与看板挂点、
  阈值覆盖、缺值与告警分支、重跑与回滚结果。
- 状态：**暂停发布**。修复项落地后需按同一编号重新提交审查（哈希会变）。

### 第二轮审查（编号 `1b62649a96e240118f38d33d71d0147e`）结论与处理

第二轮仍为 **blocked**。审查认可的：发布顺序 01→05 合理、三个列名过程都有对应 SQL 定义、01 保留原参数并新增 PLC、
05 用局部变量传参并接住返回码与输出消息、快照里没有跨库语句或 sqlcmd。

| 第二轮阻断项 | 处理 | 状态 |
|---|---|---|
| 清单须明确 06/07 仅回滚、08 仅验收，避免按 8 个快照顺序执行 | 下次提交 `paths` 只放 5 个发布文件；回滚与验收文件在证据包里注明用途，不进执行清单 | 待提交 |
| 07（设备回滚脚本）自行控制事务；按全部 PLC SN 删除，会误删本次因幂等跳过的既有行 | **未改**（本轮预算用尽） | **待改** |
| 06（核心过程回滚脚本）`@mark` 写成 `NCHAR(1)` 被截断、定位失败会静默结束 | 改为 `@begin/@end NVARCHAR(100)` + 唯一标记 `-- <<PLCM-PLUGIN-INSERT-BEGIN>>` / `-- <<PLCM-PLUGIN-INSERT-END>>`（发布文件已同步加这两个标记）；定位失败一律 `RAISERROR` 中止；切除后校验不再含 `APIBP_PLCEnvPull` | 已改 |
| 05 的 `@PlcDevList` 无非空/交集校验；空列表会按全部台账取数；组装在保护块外；NVARCHAR→VARCHAR 截断 | 设备号列表组装移入 `TRY` 内；`@I_DeviceList` 与 `@PlcDevList` 统一 NVARCHAR(1000)；先算与台账 `Platform='PLC'` 启用设备的交集，交集为 0 则整段跳过不调用 | 已改 |
| 04 §2 畸形阈值静默回退默认值 | **未改** | **待改** |
| 04 §3 实时单缺值仍用点位时间；历史 D12/D14 共用 D12 的 PYL；按还原前值判正；同设备同时间的实时/历史取舍未定义 | **未改**（实时缺值整点占位与历史不丢弃已在本轮改） | **待改** |
| 04 §4~6 `NOLOCK` 去重并发下仍可能撞唯一键；失败会留下先前写入 | **未改** | **待改** |
| 04 §5 实时调用按默认 7 天窗口读取全部来源明细补写告警，超出本次上传范围 | **未改** | **待改** |
| 03 同 SN 检查只比 Platform/楼层/槽位，型号或停用/取消的既有行会静默跳过 | **未改** | **待改** |
| 02 用 `CHAR(12)` 收参数可能截断成期望父节点；`TOP 1` 未识别重复参数 | **未改** | **待改** |
| 08 验收【A】【B】未限定目标五台，缺型号与 warning，未与 D12/D14 对照 | **未改** | **待改** |
| 05 完整生产旧定义、既有两条拉取过程兼容性、目标库权限与依赖、执行器 GO 分批与遇错停止、与本版哈希绑定的回传/历史/告警/重跑/回滚实测 | 需要执行环境 | **待验证** |

### 2026-12-07 修复记录（对照上面 6 组阻断项）

| # | 阻断项 | 处理 |
|---|---|---|
| 1 | EXEC 实参写了 `GETDATE()`；未接返回码；日志 INSERT 失败会改主流程返回 | `02-Interface_PLC_ValueSetAndGet.sql`：时间与设备号列表先存局部变量再传（`@PlcEndTime`、`@PlcDevList`，设备号来自本次上传的 `#EpValue`）；改用 `EXEC @PlcRet = dbo.APIBP_PLCEnvPull …` 接返回码与输出消息，返回码 ≠0 时写 `SqlProcedureIssueLog`；日志写入再包一层 `TRY/CATCH`，日志表故障不影响主流程 |
| 2 | 脚本内事务会回滚调用方事务；同 SN 静默跳过；槽位未核对；父节点参数漂移 | `02-tpdd-register-plc-devices.sql`：去掉脚本内事务（执行器统一管理）；同 SN 已存在且配置不一致 → `RAISERROR` 中止不覆盖；目标 (Floor, LocationNo) 被其它启用设备占用 → `RAISERROR`；末尾统一复核 5 行最终配置。`02-UserCode-plc-device-type.sql`：父节点必须等于核查值 `URC1000003T0`，否则 `RAISERROR` 中止 |
| 3 | `ISNUMERIC`+`CAST` 会失败；点位未排除已取消项；未限定本次上传设备；旧值落库；缺值行无限新增；历史与实时口径不一致 | `02-APIBP_PLCEnvPull.sql`：转换全改 `TRY_CONVERT`；点位 `LEFT JOIN` 补 `IsCancel=0`、`IsEnable=1`；新增 `@I_DeviceList`（逗号分隔设备号，空=台账全部），核心过程传入本次上传设备号；缺值行 `RecordDate` 改整点占位（同一小时不重复新增）；历史分支不再丢弃单点/非法/非正样本，缺的写 NULL、落库补 0 并标 `缺值`，与实时口径一致；历史还原系数改为 `10 × PYL`（取点位表 PYL），并在回执里提示 `ProductCapacity.Rhythm≠1` 时历史与实时口径不等价 |
| 4 | 缺值中断前态（漏解除/重复触发）；种子可能取晚于样本的告警 | `02-APIBP_PLCEnvPull.sql`：状态链改为「温湿度各自延续最近一条有效状态」（缺值不中断）；前态用 `#StateAll` 快照自关联（避免 DML 目标表被同语句引用）；种子限定「早于该设备窗口首样本」的告警；告警表已有唯一索引 `(SN, WrId, RecordDate)`（只读核对无重复行），证据已补进 `SQL-REVIEW-INPUT.md` §3.1 |
| 5 | `procedures` 传空；摘要措辞不准；缺回滚/验收脚本内容；回滚顺序 | 下次提交 `procedures` 列 `dbo.THPlatform_ViewList`、`dbo.APIBP_PLCEnvPull`、`dbo.Interface_PLC_ValueSetAndGet`；`SQL-REVIEW-INPUT.md` §3.4 更正措辞（`TypeId='3'` 的注释校验仍在发布文件里，只删了 4 段调试 SELECT）；补入两份回滚脚本与验收脚本的路径与内容要点、回滚顺序（先恢复调用方再清数据与台账） |
| 6 | 没有与本版快照哈希关联的实测结果 | 仍**未完成**：`Get-FileHash` 8 个文件、`scripts/validate_sql_parse.ps1 -EnvName zongzhuang-mes-test` 语法验证、测试库行为验证三项需要执行环境（管理员/发布人跑），补齐后再放行 |


目标为总装正式 `OrBitXIZC`。用户指定正式库验证，因为测试库无法跨库。两次调用均独立连接，仅有过程内或批次内的表变量写入，无需数据库回滚。

| 实际执行文件 | SHA256 | GPT‑6.2 Sol 审查 | 实测执行并取回结果 | 结果 |
|---|---|---|---:|---|
| `test-production-all.sql` | `0A33C5747E75311A791604EB2435190586E61B7412D7BD7DCDB3D92ADE930540` | 通过 | 747.7 ms | 1 行 1 列，27,082 字符 |
| `test-production-plc.sql` | `C9A556D1540A93A9CEFB02956D8781C24528B9332439102D34254474942FC4B0` | 通过 | 618.3 ms | 1 行 1 列，29,194 字符 |

以 `export-preview.py` 依次读取并执行实际 SQL 文件，取完整 `value` 并写入自包含 HTML。耗时是客户端从执行到取回结果的一次测量。

`WebAPI_THKanbanAll` 是总装指向基板的同义词。五台设备使用总装正式 `WebAPI_THKanbanFlash` 的现有逻辑生成独立预览批次，按设备号读取总装 PLCM 的 D12/D14。三至五楼的临时槽位为 1 或 2，现有仓库槽位为 3。PLC 点位沿用原看板离线判定，没有添加历史曲线、阈值及持久化台账配置。

---

# SQL 审查 · 需求 1：总装三至五楼 PLCM 温湿度历史数据落库

打开 `dbo.PLC_ReadAndWriteItem.IsWritePLC_ReadAndWriteItemLog`，让 `dbo.Interface_PLC_ValueSetAndGet`（`@TypeId='2'`）把温湿度历史写入 `dbo.PLC_ReadAndWriteItemLog`。

- 需求与预期影响
  - 写入路径由现有过程负责：`Interface_PLC_ValueSetAndGet` 每 5 分钟把 `PLC_ReadAndWriteItem.ReadValue ÷ 10` 写入 `PLC_ReadAndWriteItemLog`（过程内硬编码 `CAST(b.ReadValue AS FLOAT) * 0.1`）。本次只开开关，不新建表、不改过程、不改列。
  - 正式库预期影响：8 行（`3007667`、`SZ4F1M`、`SZ5F1M`、`SZ5F7M` 各 2 行 `D12`/`D14`）。`SZ4F8-1M`、`SZ4F8-2M` 开关本来就是 1，不在范围内。
  - 副作用：五台全开约 2 880 行/天（约 105 万行/年），现表 922 433 行（2024-11-13 起），库内没有保留期清理作业，需单独评估。
- 测试环境 / 目标环境
  - 测试：总装 MES 测试 `zongzhuang-mes-test`（172.16.9.112，TV）
  - 目标：总装 MES 正式 `zongzhuang-mes-prod`（172.16.8.31，OrBitXIZC）
- 执行入口与批次顺序
  - 单文件单批次：`sql/01-enable-th-history-log.sql`（`GO` 结尾）。回滚文件 `sql/01-enable-th-history-log-rollback.sql` 独立执行。
- 发布文件及 SHA256
  - `sql/01-enable-th-history-log.sql`
  - `sql/01-enable-th-history-log-rollback.sql`
  - `sql/01-verify-th-history-log.sql`（只读验收，不参与发布）
  - SHA256：**待补**。本会话没有 PowerShell/Bash 执行能力，需发布人执行 `Get-FileHash -Algorithm SHA256 -LiteralPath <文件>` 后填入本节，发布前由后端重算比对。
- 备份与回滚文件
  - 回滚：`sql/01-enable-th-history-log-rollback.sql`。发布前这 8 行的 `IsWritePLC_ReadAndWriteItemLog` 均为 0、`WritePLC_ReadAndWriteItemLogTime` 均为 NULL，回滚即恢复这两个值；已写入的历史行不删除。
- GPT-6.2 Sol 结论（通过 / 阻断 / 未完成）
  - **未完成**。本会话无法委派独立只读审查会话，需由管理员在工作台用 `@部署审查` 走一次审查，或另开只读审查会话按下方清单审这三个文件。
  - 未完成即视为阻断，暂不发布。
- 问题与处理记录（位置、触发条件、影响、改法、验证）
  - 写法与批次：单条 `UPDATE ... FROM` + `JOIN`，T-SQL 方言，批次内无 `GO` 以外的分隔，适配现有执行器。
  - 对象与参数：`PLC_ReadAndWriteItem.IsWritePLC_ReadAndWriteItemLog`(bit)、`WritePLC_ReadAndWriteItemLogTime`(datetime)、`PLC_ReadAndWrite.EquipmentNumber`、`AddressRW`、`AddressArea`、`IsEnable`、`IsCancel` 均已在正式库核对存在且类型一致。
  - 幂等与范围：`WHERE` 带 `IsWritePLC_ReadAndWriteItemLog = 0`，重复执行不会重复改写；正式库命中 8 行，测试库命中 4 行（测试库只有 `SZ4F1M`、`SZ5F1M` 两台设备的 `D12`/`D14`，没有 `3007667`、`SZ4F8-*`、`SZ5F7M`）。
  - 事务：外层 `BEGIN TRANSACTION` / `TRY-CATCH` + `ROLLBACK` + `THROW`，失败不留半开状态。
  - 业务键：按 `EquipmentNumber` + `AddressRW` + `AddressArea` 定位，`ReadValue` 不参与匹配，避免误伤同设备其他点位。
  - 清空 `WritePLC_ReadAndWriteItemLogTime`：`Interface_PLC_ValueSetAndGet` 以该字段是否超过 5 分钟决定是否写日志，清空后下一轮采集即可落第一条。
  - 风险提示（不阻断，但必须跟进）：五台设备的最后一次读数均为陈旧值（`SZ5F7M` 2025-12-05、`SZ4F1M` 2026-03-16、`3007667` 2026-09-30、`SZ4F8-1M` 2026-11-25、`SZ5F1M` 2026-12-05）。开关打开后若采集链路未恢复，`PLC_ReadAndWriteItemLog` 仍不会有新行——这是现场/网络问题，不是本次 SQL 的问题。
- 验证结果（命令、环境、预期和实际结果）
  - 只读核对（已完成，MCP 只读查询）：
    - 正式库开关现状：`3007667`/`SZ4F1M`/`SZ5F1M`/`SZ5F7M` 的 `D12`/`D14` 均为 0；`SZ4F8-1M`/`SZ4F8-2M` 为 1。
    - 正式库 `PLC_ReadAndWriteItemLog` 共 922 433 行，最新一条 2026-12-07 11:58:17（来自 `YN00000`，说明写入链路本身正常）。
    - 测试库 `PLC_ReadAndWriteItemLog` 共 196 563 行，最新 2026-01-28；测试库目标行 4 行，开关均为 0。
  - 语法验证：**未完成**。需 `scripts/validate_sql_parse.ps1 -SqlFile <文件> -EnvName zongzhuang-mes-test`，本会话无 PowerShell 执行能力。
  - 行为验证（发布后）：执行 `sql/01-verify-th-history-log.sql` 的【B】段，最近 30 分钟应有约 6 行/点位；无行说明采集链路未恢复。
- 发布前核对（环境、文件哈希、执行顺序）
  - 目标库：`zongzhuang-mes-prod`（172.16.8.31，OrBitXIZC）。
  - 文件哈希：按上面的 SHA256 待补项补齐并与后端重算一致。
  - 执行顺序：先发布文件，后验收查询；回滚文件仅在需要时执行。
  - 放行状态：GPT-6.2 Sol 审查未完成、语法验证未完成 → **暂不发布**。
- 执行结果与发布后复核
  - 待执行。执行后记录：受影响行数、验收查询【B】结果、抽样比对点位值与历史值（历史值 ×10 = 点位值）。

---

# SQL 审查 · 需求 2：TPDD 插件新增 PLC 设备 + 温湿度历史落在插件表

- 需求与预期影响
  - `dbo.TemperatureDevice` 台账新增 5 行（`Platform='PLC'`，SN = PLC 设备号），`dbo.TemperatureDeviceData` 由新过程 `dbo.APIBP_PLCEnvPull` 写入温湿度历史，`dbo.TemperatureDeviceDataWarn` 写入阈值告警。看板 `dbo.WebAPI_THKanbanFlash` 按 `TemperatureDevice`(Floor+LocationNo) 挂点、按 `TemperatureDeviceData` 取最新一条，因此不再改看板代码即可显示这批设备。
  - 不新建表、不改列；既有 `APIBP_1weilianHistoryPull` / `APIBP_QuectelEnvPull` 都按 `Platform` 过滤，新增 `Platform='PLC'` 不影响它们。
  - **改动核心采集过程 `dbo.Interface_PLC_ValueSetAndGet`**（`@TypeId='2'` 数据上传解析分支，生产高频调用）：在点位表与 PLC 日志表写完之后，加一段调用 `dbo.APIBP_PLCEnvPull` 的逻辑。按用户口径「没有调度，就在当前读数的存储过程里加一段逻辑（新存储过程）保存数据到温度明细表」，落库不另设作业。
  - 用户 2026-12-07 的口径：槽位随便挂、同一层不重复即可；现场从现在开始读数；读数有就取、没有就写默认值；插件历史表不需要保留期清理。
- 测试环境 / 目标环境
  - 测试：总装 MES 测试 `zongzhuang-mes-test`（172.16.9.112，TV）
  - 目标：总装 MES 正式 `zongzhuang-mes-prod`（172.16.8.31，OrBitXIZC）
- 执行入口与批次顺序
  1. `sql/02-THPlatform_ViewList.sql`（台账「数据来源平台」下拉新增 `'PLC'`）
  2. `sql/02-UserCode-plc-device-type.sql`（供应商设备类型新增 `'PLCM 温湿度'`）
  3. `sql/02-tpdd-register-plc-devices.sql`（台账新增，5 行）
  4. `sql/02-APIBP_PLCEnvPull.sql`（空壳 + ALTER 建过程）
  5. `sql/02-Interface_PLC_ValueSetAndGet.sql`（核心读数过程加新增段）
  6. `sql/02-verify-tpdd-plc.sql`（只读验收）
  - 回滚：`sql/02-Interface_PLC_ValueSetAndGet-restore.sql`（按标记字符串切除新增段后 ALTER 回去，不做 DROP+CREATE）、`sql/02-tpdd-register-plc-devices-rollback.sql`（先删插件历史与告警行，再删台账行）；平台/型号两项按原定义回退即可
- 发布文件及 SHA256
  - `sql/02-THPlatform_ViewList.sql`、`sql/02-UserCode-plc-device-type.sql`、`sql/02-tpdd-register-plc-devices.sql`、`sql/02-tpdd-register-plc-devices-rollback.sql`、`sql/02-APIBP_PLCEnvPull.sql`、`sql/02-Interface_PLC_ValueSetAndGet.sql`、`sql/02-Interface_PLC_ValueSetAndGet-restore.sql`、`sql/02-verify-tpdd-plc.sql`
  - SHA256：**待补**（本会话无 PowerShell/Bash 执行能力，需 `Get-FileHash -Algorithm SHA256`）。
- 备份与回滚文件
  - 回滚文件如上；台账新增前的原始 6 行已在只读查询中留档（SN/Location/Floor/LocationNo/Platform 清单见 `plan.md`），回滚只删 `Platform='PLC'` 且 SN 在五台清单内的行。
- GPT-6.2 Sol 结论（通过 / 阻断 / 未完成）
  - **未完成**。本会话无法委派独立只读审查会话，需管理员在工作台用 `@部署审查` 或另开审查会话。
  - 未完成即视为阻断，暂不发布。
- 问题与处理记录（位置、触发条件、影响、改法、验证）
  - 存储过程规范：新建过程 `APIBP_PLCEnvPull` 无显式事务（符合 `.claude/skills/stored-procedure-rules`），TRY/CATCH + `SqlProcedureIssueLog` 记录，返回值 0 / -1 且消息带 `ServerMessage:` 前缀；未用游标（状态判定用 `LAG` 集合实现）。
  - 创建方式：按规则 6.3「空壳 + ALTER」，不写 `DROP + CREATE`。
  - 值口径：`PLC_ReadAndWriteItem.ReadValue` 已是 °C / %RH；`PLC_ReadAndWriteItemLog.ReadValue` 是 ÷10 的原始值，过程内 ×10 还原后才写入插件表，避免看板读到 1/10 的值。
  - 幂等：`TemperatureDeviceData` 上有唯一索引 `IX_TemperatureDeviceData_SN_RecordDate (sn, RecordDate)`，插入用 `NOT EXISTS` + `ROW_NUMBER()` 去重；告警同样用 `NOT EXISTS (SN, WrId, RecordDate)`。
  - 脏值防护：温度或湿度 ≤ 0 的采样整条丢弃，不写入插件表（避免把「无读数」当成 0 ℃ 展示）；被丢弃的量在回执里体现。
  - 空值防护：`SELECT TOP 1 @var = ...` 前先 `SET @var = ''`（规则 8.1）；`SUM` 全部 `ISNULL(...,0)`（规则 8.2）。
  - 告警编码：与插件既有来源一致（1 高温 / 2 低温 / 3 高湿 / 4 低湿，101~104 解除），只在状态变化时落一条，首条状态从 `TemperatureDeviceDataWarn` 最后一条反推。
  - 阈值来源：默认 18~28 ℃ / 40~70 %（与插件现有来源一致），可用 `SysParameter` 的 `[TH Monitor PLC StdTemperature]` / `[TH Monitor PLC StdHumidity]` 覆盖；阈值非法（上下限颠倒）直接 `RETURN -1`。
  - 台账槽位：`LocationNo` 是看板槽位（三/四/五楼各 4 个），**当前脚本里是按工作中心线序填的占位值，必须现场确认后修改**；否则看板会挂到错误的格子里。
  - 编码核对：`StdTemperature` 是 varchar 列，库内 `℃` 存 GBK 字节 `A1E6`（与现有 1weilian 行一致），看板 `REPLACE(..., N'℃', N'')` 在库内比对成立，未发现乱码问题。
  - 采集前置：`PLC_ReadAndWriteItemLog` 只有开了历史开关的点位才有行（需求 1 的脚本）；用户 2026-12-07 说明现场从现在开始读数，采集恢复后新增段即会持续写入插件明细表。
  - **核心过程改动的风险**：新增段在 `@TypeId='2'` 分支内、每次采集回传后执行一次，整段用 TRY/CATCH 包住，异常只写 `dbo.SqlProcedureIssueLog`，不影响 PLC 采集主流程与返回值；新增段只读 `PLC_ReadAndWrite*`、只写 `TemperatureDeviceData` / `TemperatureDeviceDataWarn` / `TemperatureDevice.ModifyDate`。
  - 缺值口径：读数缺失、非数值或 ≤ 0 时，插件明细表写默认值 0，并在 `warning` 列标 `缺值`；告警判定跳过 ≤ 0 的值，缺值不会误报超限。
  - 台账槽位：按用户口径「随便挂、同一层不重复」，脚本固定为 3 楼 1 号、4 楼 1/2 号、5 楼 1/2 号；`Location` 用工作中心描述。现场要改只改 `sql/02-tpdd-register-plc-devices.sql` 的 `@DevMap`。
- 验证结果（命令、环境、预期和实际结果）
  - 只读核对（已完成）：正式库 `TemperatureDevice` 6 行（`Platform` 仅 `1weilian` 4 行、`quectel` 2 行）；`TemperatureDeviceData` 5 个 SN 共 7 377 行；唯一索引 `(sn, RecordDate)` 存在；`Fn_GetObjectPKId`、`TemperatureDeviceData_PK`、`TemperatureDeviceDataWarn_PK`、`SqlProcedureIssueLog` 均存在。
  - 语法验证：**未完成**（无 PowerShell 执行能力），需 `scripts/validate_sql_parse.ps1 -SqlFile <文件> -EnvName zongzhuang-mes-test`。
  - 行为验证（发布后）：`sql/02-verify-tpdd-plc.sql` 的【B】应有 5 台各一条最新记录，【D】【E】应有告警行；若无新行，先查采集链路。
- 发布前核对（环境、文件哈希、执行顺序）
  - 目标库：`zongzhuang-mes-prod`（172.16.8.31，OrBitXIZC）；测试库先跑同一套文件。
  - 文件哈希待补；执行顺序按上面 1→2→3。
  - 放行状态：审查与语法验证均未完成 → **暂不发布**。
- 执行结果与发布后复核
  - 待执行。
