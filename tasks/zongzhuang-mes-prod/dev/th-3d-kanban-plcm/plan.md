# 总装温湿度 3D 看板接入 PLCM

状态：2026-12-08 两批已上线总装正式库（台账侧 + 取数过程/采集入口），PLC 温湿度已能写入插件温湿度明细表 `dbo.TemperatureDeviceData`，插件「温湿度历史数据」与看板可查这 5 台 PLCM 设备。仍缺：需求 1 历史日志开关未发、现场采集链路未恢复。目标环境：总装 MES 正式 `zongzhuang-mes-prod / OrBitXIZC`。发布与核对记录见 [DEPLOY-STATUS.md](DEPLOY-STATUS.md)。

## 原需求与本次范围

承接 [Work 任务卡](../../../../../work/15-Tasks/2026-10-26-tv-th-kanban/TASK.md)中的 TV 现场动态监测需求，包括点位统一展示、历史查询与导出、阈值告警、最大值/最小值/平均值/超限次数统计，以及电脑端权限。楼宇图沿用楼层和房间联动，点击房间后切换右侧读数、预警和趋势。

本次拟接入三至五楼的五台 PLCM 设备。楼层按总装工作中心关联核实，设备与模房名称、楼宇图槽位的对应关系待现场确认。历史数据、告警和统计所需的数据口径列为后续待定项。

## 拟接入设备

2026-12-07 11:03（北京时间）只读查询总装正式库 `OrBitXIZC.dbo.PLC_ReadAndWriteItem`。以下为温度 `D12` 和湿度 `D14` 的最后保存值，每台设备的两个点位更新时间一致。

| 楼层 | 设备号 | 工作中心 | 温度（°C） | 湿度（%RH） | 最后更新时间 | 距核查时间 |
|---|---|---|---:|---:|---|---:|
| 三楼 | `3007667` | `Z301` | 24.79 | 58.61 | 2026-09-30 08:00:03 | **68 天** |
| 四楼 | `SZ4F1M` | `Z411` | 23.55 | 52.24 | 2026-03-16 18:17:41 | **约 266 天** |
| 四楼 | `SZ4F8-1M` | `Z408` | 20.12 | 63.56 | 2026-11-25 19:00:06 | 11 天 16 小时 |
| 五楼 | `SZ5F1M` | `Z508` | 19.55 | 68.03 | 2026-12-05 13:59:58 | 1 天 21 小时 |
| 五楼 | `SZ5F7M` | `Z507` | 23.17 | 65.63 | 2025-12-05 10:23:31 | **367 天** |

近七天只有 `SZ5F1M` 有新读数。按超过 30 天未更新统计，`SZ5F7M`、`SZ4F1M`、`3007667` 共三台。未更新时间按正式库最后保存读数计算，看板验收用的陈旧判定时间待确认。

看板显示最后更新时间，缺值和陈旧值按约定状态展示。另一个候选 `SZ4F8-2M` 未绑定工作中心，初次核查时温湿度均为 0，本次先按已确认的五台列入。

## 存储过程与数据源

| 对象 | 正式库核查结果 |
|---|---|
| `dbo.WebAPI_THKanbanFlash` | 总装正式库的 3D 楼宇看板存储过程，最后修改于 2026-11-05 18:52:02。按楼层和槽位读取 `TemperatureDevice`，通过 `TemperatureDeviceData` 取值；二楼读基板，总装楼层读本地台账及明细。过程内未直接引用 PLCM 点位表。 |
| `dbo.WebAPI_THKanbanAll` | 总装正式库同义词，指向基板正式同名过程。旧任务卡记录其为移植版看板入口。 |
| `dbo.WebAPI_GetHumitureAndDustParticleDataSet` | 总装现有环境数据接口。按工作中心关联设备，从 `dbo.PLC_ReadAndWriteItem` 取温湿度和 A 区 `D2` 尘埃粒子，可参考点位取数。 |
| `dbo.Interface_PLC_ValueSetAndGet` | PLC 数据回传过程。更新 `dbo.PLC_ReadAndWriteItem`，按点位历史写入配置记录到 `dbo.PLC_ReadAndWriteItemLog`。 |

已导出总装正式库的 [WebAPI_THKanbanFlash.sql](../../../../var/procs/zongzhuang-mes-prod/WebAPI_THKanbanFlash.sql) 供核对。已检查旧卡所列图位 `KBI10000010H` 及另外三个相关看板，`SQLPROCEDUREMethod` 均为空，现存组件脚本文本也未匹配到上述看板过程名称。实施前通过实际页面请求确认运行入口和组件绑定。

## 接入与验收

总装测试和正式库均未找到 `dbo.WebAPI_THKanban`，两个环境都存在 `dbo.WebAPI_THKanbanFlash`。待确认以现有 Flash 过程接入，还是在总装测试库新建指定名称。台账已有 `Platform` 和 `SupplierDeviceType`，建议以 `Platform = 'PLC'` 区分取数来源，用 `SN` 关联 PLCM 设备号，型号字段保留作设备型号。

[HTML 静态测试预览](plc-preview.html)使用已核实的正式库读数快照，测试楼层和设备选择、D12/D14 读数及更新时间展示。

- [ ] 确认五台设备的模房、点位名称及各层图上槽位。
- [x] 通过设备主表 `dbo.PLC_ReadAndWrite` 关联点位表，按已确认的设备和 `D12` 温度、`D14` 湿度读取 `ReadValue` 与 `UpdateTime`；如需同屏显示 0.5 μm 尘埃粒子，取 `D2`。（2026-12-07 已核实，见下节）
- [x] 核对五台温湿度点位的历史开关、可用历史及采样周期（2026-12-07 已核实，见下节）；当天/当月趋势、导出与统计口径仍待定。此前已核实的是 `D2` 无日志。
- [ ] 确认点位阈值、陈旧判定时间、告警接收人和查看权限。
- [ ] 验收三至五楼切换及房间点击联动、设备和读数一致、更新时间准确、缺值和陈旧状态正确。

## 2026-12-07 取数口径核查结果

只读查询总装正式库 `OrBitXIZC`（`zongzhuang-mes-prod`），核查时间 2026-12-07 上午。

### 实时读数口径

点位取数链路为 `dbo.PLC_ReadAndWrite`（`EquipmentNumber`）→ `dbo.PLC_ReadAndWriteItem`（`D12` 温度、`D14` 湿度，`AddressArea='温湿A区'`）。点位表 `ReadValue` 即最终读数，无需换算；五台读数与本卡上表一致：`3007667` 24.79/58.61、`SZ4F1M` 23.55/52.24、`SZ4F8-1M` 20.12/63.56、`SZ5F1M` 19.55/68.03、`SZ5F7M` 23.17/65.63。现有过程 `dbo.WebAPI_GetHumitureAndDustParticleDataSet` 也是直接取点位表值、不做换算，实时口径与该过程一致。

### 历史与采样

- 历史日志 `dbo.PLC_ReadAndWriteItemLog` 存的是**原始值**（未放大）：日志 `2.012` 对应点位 `20.12`。历史曲线、导出与统计必须 **×10** 才与实时显示的 °C / %RH 一致（依据 `WebAPI_GetHumitureAndDustParticleDataSet` 注释：2026-03-17 起“总长度=5 且含 1 位小数”的值乘 10）。
- 历史开关 `IsWritePLC_ReadAndWriteItemLog`：五台中只有 `SZ4F8-1M` 的 `D12`/`D14` 为 1；`3007667`、`SZ4F1M`、`SZ5F1M`、`SZ5F7M` 为 0（无历史）；`SZ4F8-2M` 为 1 但无日志行。`D2` 尘埃粒子五台全为 0，且五台均无 `D2` 日志。
- 采样周期约 5 分钟一条（例 18:57:07 → 18:52:03 → 18:47:00），满量约 285 条/天。
- 可用历史只有 `SZ4F8-1M`：`D12`/`D14` 各 58834 条，2026-03-17 09:56 ~ 2026-11-25 18:57；跨 254 天只有 231 天有数据（缺 23 天），61 天不足 250 条（最低 76 条）。
- 全库 9 台“尘埃粒子”PLC 设备：五台已绑工作中心；`SZ4F8-2M`、`VN1F1M`、`VN1F2M`、`YN00000` 未绑工作中心。其中 `YN00000` 采集链路正常（2026-12-07 11:40 仍有读数，日志自 2026-06-02 起每 5 分钟一条），可作采集正常时的参照。

### 涨幅口径（仅 `SZ4F8-1M` 有历史可算）

- 温度 `D12`：58834 个样本中上升 16438 个（28%），最大单步（5 分钟）**+3.73 °C**，平均步变 +0.0008 °C；单步跳变 >2 °C 仅 15 次。
- 湿度 `D14`：上升 19735 个（34%），最大单步 **+17.21 %RH**，平均步变 -0.0031 %RH；单步跳变 >5 %RH 43 次、>2 %RH 169 次，属单点尖峰，趋势与涨幅统计需先去尖峰。
- 日极差（温度，×10 后）最近 15 天为 2.28 ~ 5.31 °C，日均 20 ~ 25 °C；历史最高 28.30 °C、最低 17.87 °C，无负值、无 >100 值。

结论：涨幅/趋势/导出/统计目前只能落在 `SZ4F8-1M` 一台上；其余四台要先开 `D12`/`D14` 历史日志开关才有数据基础。

### 楼层与台账

- 楼层来自 `dbo.Workcenter.WorkcenterDescription`：`Z301`「TV总装 三楼1线」、`Z411`「TV总装 四楼11线」、`Z408`「TV总线 四楼8线」、`Z508`「TV总装 五楼8线」、`Z507`「TV总装 五楼7线」。`Workcenter.WorkFloorId` 五台全为 NULL，楼宇图楼层只能按工作中心名称/描述解析。注意 `SZ4F8-1M` 绑的是 `Z408`「TV总线」，不是总装线。
- 设备台账 `dbo.TemperatureDevice` 里没有这批 PLCM 设备：`Platform` 只有 `1weilian`(4) 和 `quectel`(2)，没有 `PLC`；六台设备号都不在台账（台账仅 6 行：-1 层两台、三/四/五楼仓库各一台、模组仓两台）。本卡原提的“以 `Platform='PLC'` 区分来源、用 `SN` 关联设备号”目前无法直接落地，需先补台账行，或改为按 `PLC_ReadAndWrite.WorkcenterId` 关联工作中心。
- 阈值：`dbo.TemperatureDeviceDataWarn` 只是 1weilian/quectel 设备的告警记录表（`SN`/`DeviceName`/`WarnContent`/`RecordDate`），库内没有 PLCM 的阈值配置，阈值需另定。

### 本轮未完成 / 待确认

- 模房名称与楼层图槽位（现场确认）。
- 温度、湿度阈值上下限，陈旧判定时间，告警接收人，看板查看权限。
- 是否为 `3007667`、`SZ4F1M`、`SZ5F1M`、`SZ5F7M` 打开 `D12`/`D14` 历史日志开关（运维写库动作，本轮只读未做）→ 见「需求 1」章节，脚本已备好，待审查后发布。
- 湿度单点尖峰的去噪规则（涨幅与均值统计口径依赖它）。
- 尘埃粒子 `D2` 是否同屏展示（全部无历史，只能显示实时值）。
- 过程入口：沿用 `dbo.WebAPI_THKanbanFlash` 还是新建 `dbo.WebAPI_THKanban`（测试库），以及组件与页面请求的绑定关系。
- `SZ4F8-2M` 是否纳入（无工作中心、读数为 0）。
- `VN1F1M`/`VN1F2M`/`YN00000` 是否属于总装范围（均未绑工作中心）。

## 需求 1：设备温度历史数据落库

2026-12-07 完成方案与脚本，**未发布**（缺 GPT-6.2 Sol 审查与测试库语法验证）。

### 落库机制（现有机制，不新建表）

`dbo.Interface_PLC_ValueSetAndGet`（`@TypeId='2'`）每次采集后：

1. 写 `PLC_ReadAndWriteItem.ReadValue = 采集值 × Rhythm × PYL`，`UpdateTime = GETDATE()`（本批点位 `PYL=1`、`Rhythm=1`）。
2. 取 `IsWritePLC_ReadAndWriteItemLog = 1` 的点位写入 `dbo.PLC_ReadAndWriteItemLog`，**历史值 = 点位值 ÷ 10**（过程内硬编码 `CAST(b.ReadValue AS FLOAT) * 0.1`）。
3. 按 `WritePLC_ReadAndWriteItemLogTime` 距今超过 5 分钟才写，因此采样周期 5 分钟一条。

落库口径：**历史表里的值 ×10 才是 °C / %RH**（`D12` 温度、`D14` 湿度；`D2` 尘埃粒子同规则 ×10 还原）。看板历史曲线、导出、最大/最小/平均、超限次数统计都按这个口径取数。

### 现状（五台设备的温度历史为什么没有）

- 开关状态：`3007667`、`SZ4F1M`、`SZ5F1M`、`SZ5F7M` 的 `D12`/`D14` 开关为 0 → **不落库**；`SZ4F8-1M`、`SZ4F8-2M` 为 1（`SZ4F8-1M` 有 58 834 条历史，`SZ4F8-2M` 开关虽开但无数据）。
- 更关键：五台设备的最后一次读数全是陈旧值（`SZ5F7M` 2025-12-05、`SZ4F1M` 2026-03-16、`3007667` 2026-09-30、`SZ4F8-1M` 2026-11-25、`SZ5F1M` 2026-12-05），说明 **PLC 采集链路本身就没在出数**。同一库的 `YN00000` 每 5 分钟正常写一次（2026-12-07 11:58 仍有行），所以不是写入机制坏了，是这五台设备的采集/网络没恢复。
- 结论：**光开开关不会产生历史**，必须同时恢复现场采集链路（Modbus 502 可达、采集服务在跑）。

### 交付物

| 文件 | 作用 |
|---|---|
| `sql/01-enable-th-history-log.sql` | 发布文件：给 4 台设备 `D12`/`D14` 打开历史开关，并把 `WritePLC_ReadAndWriteItemLogTime` 置 NULL（让下一轮采集立即落第一条）。正式库命中 8 行，事务 + TRY/CATCH，幂等。 |
| `sql/01-enable-th-history-log-rollback.sql` | 回滚文件：把这 8 行恢复为开关 0、时间为 NULL；已写入的历史行不删。 |
| `sql/01-verify-th-history-log.sql` | 只读验收：A 开关与最后读数、B 最近 30 分钟落库行数（正常约 6 行/点位）、C 近 7 天按天最大/最小/平均（含 ×10 还原）。 |
| `SQL-REVIEW.md` | 审查记录：需求、影响行数、幂等与范围自查、测试库只读核对结果；GPT-6.2 Sol 结论 **未完成**、语法验证 **未完成**，暂不发布。 |

发布前必须补：三个文件的 SHA256（`Get-FileHash -Algorithm SHA256`）、GPT-6.2 Sol 审查结论、`scripts/validate_sql_parse.ps1 -SqlFile sql/01-enable-th-history-log.sql -EnvName zongzhuang-mes-test` 语法验证。管理员可在工作台用 `@部署审查` 走这一步。

### 配套（后续需求，不是本次范围）

- 阈值告警可照 `dbo.PLC_ReadAndWriteAlert` 的现成套路做（企业微信推送 `SendMsgToOADoMethod`，责任人按 `TVBonusPosition` 的模组工程师/品质主管/主管/模房拉长 + 工作中心名映射楼层）。注意该过程监控的是 `SZ3F1M`，而正式库里三楼设备是 `3007667`（`SZ3F1M` 在正式库不存在），沿用它三楼会漏告警。
- `D2` 尘埃粒子是否也开历史（五台现在都没有），看板上要不要同屏显示。
- 历史表没有保留期清理作业，五台全开约 2 880 行/天（现表 92 万行），需评估清理策略。

## 需求 2：在 TPDD 插件新增设备，温湿度历史存在插件表里

2026-12-07 完成方案与脚本，**未发布**（缺 GPT-6.2 Sol 审查与测试库语法验证）。

### 插件（TPDD）现状（总装正式库）

| 对象 | 作用 |
|---|---|
| `dbo.TemperatureDevice` | 设备台账。`SN` 是主键，`Floor` + `LocationNo` 决定看板楼宇图的槽位，`Location` 是房间显示名，`Platform` 区分来源。现有 6 行：`Platform` 只有 `1weilian`(4) 和 `quectel`(2)，**没有 PLC**。 |
| `dbo.TemperatureDeviceData` | 插件历史/实时数据表。`temperature`/`humidity` 存字符串，`StdTemperature`/`StdHumidity` 存标准区间（如 `18-28℃`、`40-70%`），`RecordDate` = 采集时间。唯一索引 `(sn, RecordDate)`。现有 5 个 SN、7 377 行。 |
| `dbo.TemperatureDeviceDataWarn` | 告警表。`WrId`：1 高温 / 2 低温 / 3 高湿 / 4 低湿，101~104 为对应解除。 |
| `dbo.APIBP_1weilianHistoryPull` / `dbo.APIBP_QuectelEnvPull` | 插件的拉取过程样板：取数 → 幂等落库 → 告警状态变化落库 → 回写台账 `ModifyDate`。都按 `Platform` 过滤设备。**现状：移远这条在跑（每 10 分钟一批，最后一条 2026-12-07 11:29:49）；易维联那条自 2026-11-09 起没数据了。** 调度入口不在 SQL Agent（作业步骤里没有 `APIBP_*`），由 SQL Agent 之外的调度器驱动，具体待运维确认。 |
| `dbo.WebAPI_THKanbanFlash` | 看板过程。二层读基板库（`[172.16.9.111].OrBitXIZC.dbo.TemperatureDevice/Data`），其余楼层读本库；挂点只看 `Floor` + `LocationNo`，取每台最新一条。**只要台账有行 + 数据表有行，看板就能显示，不用改看板代码。** |

### 方案

1. **先在插件里开出新类型**（用户口径：数据来源平台要选一个新的类型）：
   - 台账「数据来源平台」字段（`SysMetadataField`：`MetadataFieldId=MDF100000G5P`，`IsValueListUsage=1`，`ValueList='THPlatform_ViewList'`，`ControlLine=1` 必填下拉）的选项来自过程 `dbo.THPlatform_ViewList`，当前只有 `'1weilian'`、`'quectel'` → **改这个过程加 `'PLC'`**（基板正式库没有这个过程，基板台账也没有 Platform 字段，不用改）。
   - 台账「供应商设备类型」字段（`MDF100000G5S`）下拉来自 `dbo.THSupplierDeviceType_ViewList`，它动态查 `dbo.UserCode`（父节点 = `SysParameter '[UCOD:Supplier Device Type]'`，当前 `URC1000003T0`），现有 4 项 TH4xW / HD-9W / WT308W / TH40W-EX → **在 UserCode 加一项 `'PLCM 温湿度'`**。
2. **台账新增 5 台**：`SN` = PLC 设备号（`3007667`/`SZ4F1M`/`SZ4F8-1M`/`SZ5F1M`/`SZ5F7M`），`Platform='PLC'`，`Floor` 按工作中心描述推导（3/4/4/5/5），`LocationNo` = 看板槽位。
2. **新增过程 `dbo.APIBP_PLCEnvPull`**：把 PLC 温湿度写进插件表
   - 实时：`PLC_ReadAndWrite` + `PLC_ReadAndWriteItem` 的 `D12`/`D14`（`ReadValue` 已是 °C / %RH），`RecordDate` = 点位 `UpdateTime`；
   - 历史：`PLC_ReadAndWriteItemLog`（**日志值是点位值 ÷ 10，写入前 ×10 还原**），`RecordDate` = 日志 `CreateDate`；
   - 阈值默认 18~28 ℃ / 40~70 %（与插件现有来源一致），可用 `SysParameter` `[TH Monitor PLC StdTemperature]` / `[TH Monitor PLC StdHumidity]` 覆盖；
   - 告警按插件既有编码写 `TemperatureDeviceDataWarn`（只在状态变化时落一条），看板预警与「超限次数」统计直接可用；
   - 幂等：`(sn, RecordDate)` 去重；温度或湿度 ≤ 0 的采样整条丢弃，不把「无读数」当 0 ℃ 展示。
3. **回填历史的前提**：日志表要有数据，得先执行需求 1 的开关脚本；而五台设备当前读数全是陈旧值，**采集链路恢复后才会持续产生新行**。

### 交付物

> 2026-12-08 更新：本批发布清单已改为**两文件方案**（`02a` 存储过程-修改 + `02b` 表-新增），
> 下面的旧文件名（`02-THPlatform_ViewList.sql` / `02-UserCode-plc-device-type.sql` /
> `02-tpdd-register-plc-devices.sql` 三件套）**已作废**，保留仅作追溯。
> 当前清单见 `SQL-REVIEW.md` 与 `SQL-REVIEW-INPUT-BATCH1.md`。
>
> 当前发布清单（第一批，仅台账侧）：
>
> | 序 | 文件 | 类别 | 内容 |
> |---:|---|---|---|
> | 1 | `sql/02a-THPlatform_ViewList.sql` | 存储过程-修改 | 下拉加 `'PLC'`，末尾新增带默认值的 `@I_ReturnMessage` |
> | 2 | `sql/02b-tpdd-insert-plc-devices.sql` | 表-新增 | 纯数据：码表加型号 `'PLCM 温湿度'` + 台账加 5 行 |
> | — | `sql/02b-tpdd-insert-plc-devices-rollback.sql` | 仅回滚 | 按 SN 主键 + `UserCodeId` 删，恢复旧过程定义 |
>
> 第一批不含取数过程 `APIBP_PLCEnvPull` 与采集入口 `Interface_PLC_ValueSetAndGet`（另批）。

| 文件 | 作用 |
|---|---|
| `sql/02-THPlatform_ViewList.sql` | 台账「数据来源平台」下拉新增 `'PLC'`（原过程只有 `1weilian`/`quectel`）。 |
| `sql/02-UserCode-plc-device-type.sql` | `dbo.UserCode` 新增供应商设备类型 `'PLCM 温湿度'`（父节点取 `SysParameter '[UCOD:Supplier Device Type]'`），按名称幂等。 |
| `sql/02-tpdd-register-plc-devices.sql` | 台账新增 5 行（`Platform='PLC'`），按 `SN` 幂等。 |
| `sql/02-tpdd-register-plc-devices-rollback.sql` | 回滚：先删插件历史/告警行，再删台账行。 |
| `sql/02-APIBP_PLCEnvPull.sql` | 新建过程 `dbo.APIBP_PLCEnvPull`（空壳 + ALTER，符存储过程强制规则）：把 PLC 温湿度写进插件明细表 + 阈值告警。 |
| `sql/02-Interface_PLC_ValueSetAndGet.sql` | **核心读数过程**：在 `@TypeId='2'` 分支、点位表与 PLC 日志写完之后加一段调用 `APIBP_PLCEnvPull` 的逻辑（无调度，靠采集回传驱动）。整段 TRY/CATCH，失败只记 `SqlProcedureIssueLog`。其余逻辑未改。 |
| `sql/02-Interface_PLC_ValueSetAndGet-restore.sql` | 回滚：按新增段标记做字符串切除后把过程原样 ALTER 回去（不做 DROP+CREATE）。批次 1 先只读展示将切除的内容。 |
| `sql/02-verify-tpdd-plc.sql` | 只读验收：A 台账挂点 / B 每台最新一条 / C 近 7 天按天最大·最小·平均 / D 告警明细 / E 按天超限次数。 |
| `SQL-REVIEW.md` | 追加「需求 2」审查记录（结论：未完成，暂不发布）。 |

### 待确认

- **各设备的模房名与楼宇图槽位（`Location` / `LocationNo`）**：按用户口径「随便挂、同一层不重复」，脚本固定为 3 楼 1 号、4 楼 1/2 号、5 楼 1/2 号，`Location` 用工作中心描述；现场要改只改 `sql/02-tpdd-register-plc-devices.sql` 的 `@DevMap`。
- 阈值是否用默认 18~28 ℃ / 40~70 %（现按插件其它来源的默认值），还是按楼层/模房单独定。
- **核心过程改动的发布顺序**：建议先发 `02-APIBP_PLCEnvPull`（新建过程）与台账，再发 `02-Interface_PLC_ValueSetAndGet`（核心过程），避免核心过程里引用到还不存在的过程；也可整包一次发布，但发布后要立刻抽查采集是否正常。
- 插件历史表的保留期：用户口径「不需要」，本次不做清理作业（表会持续增长，五台全开约 2 880 行/天）。
- 需求 1 的日志开关是否发布（决定历史回填是否有数据源；日常增量不依赖它）。
- 审查与验证（用户口径：还没写完）：SHA256、GPT-6.2 Sol 审查、`validate_sql_parse.ps1 -EnvName zongzhuang-mes-test` 语法验证三项仍缺，缺任一项按机制都算阻断。
