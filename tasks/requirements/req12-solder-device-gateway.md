---
title: 需求12：锡膏设备网关接口逻辑补充 + 剩余锡膏明细报表对象开发
status: 已完成（2026-12-11 接口已上基板正式：API_UploadSolderData Rev14 / API_GetSolderData Rev9，供应商实测查询/入库/回温/搅拌/回流全通过；错误码字典 SOLDER_00~26 与留痕窄表已上线；2026-12-14 按用户口径收口）
type: 新功能开发
library: jiban-mes-prod
link: tasks/jiban-mes-prod/dev/solder-device-gateway-api/
recorded: 2026-12-10
---

# 需求12：锡膏设备网关接口逻辑补充 + 剩余锡膏明细报表对象开发

## 背景

锡膏相关设备（搅拌机、冰箱、点胶/印刷）要通过**设备调用网关 → 编排 → 存储过程**接入 MES，取代或补充现有的人工扫码流程。库里已建好两个接口过程 `API_GetSolderData` / `API_UploadSolderData`，但**都只是报文暂存壳**。

同时现场要一张**剩余锡膏明细**报表/看板，逐瓶追踪锡膏流转链路，并新增「搅拌转速」「48 小时后无领用」两列，另要一条独立的**锡膏冰箱温湿度**记录线（半小时一次，供应商提供）。

## 现状

### 接口侧

| 过程 | 实际行为 | 覆盖能力 |
|---|---|---|
| `API_GetSolderData` | 参数校验 → 写 `xml_tmp` 留档 → 查批号信息（4 字段）→ 返回 | 只有「锡膏批号信息查询」 |
| `API_UploadSolderData` | 参数校验 → 写 `xml_tmp` 留档 → 直接返回「数据上传成功！」 | **零业务落库** |

- 与库里 11 个锡膏插件（领用/入出冰箱/搅拌/上料/空瓶回收/退回/上线/明细/料号增加/条码启动）比对：**覆盖 0 个**。
- `API_GetSolderData` 存在**校验表 ≠ 取数表**（查 `WW_RMInventory`、取 `VendorDeliveryItemLot`），会返回「成功 + 空结果集」。
- `@LotSN NVARCHAR(50)` vs 库列 `nvarchar(100)`，长条码被截断。
- 无错误码、无多语言、无幂等键；CATCH 把 `ERROR_MESSAGE()` 原样回吐给外部设备。
- `xml_tmp` 961 万行 / 约 80 GB，只有 ID 聚簇主键、无 CreateDate 索引。

### 报表侧

- 现有查询元 `MTD1000000O9`（剩余锡膏明细）两个页签（工厂级/产线级）取数都是 `GROUP BY` 汇总，**只出「剩余数」**，无逐条码明细列。
- 与需求图最接近的是 `AccessoriesMaterialDetailDoMethod`（辅料明细），已输出领料人/入出冰箱时间/线体/产线领取人/产线领用时间等，三段 UNION。
- **「搅拌转速」无来源**：`AccessoryStir` 表无该列，全库搜「搅拌转速/转速」零命中；人工扫码填不出转速 → 必须设备上报。
- **「48 小时后无领用」有现成口径**：`AccessoryTimeOutSendMsgToOADoMethod` 的 `@OutTime=2880` 分钟 + `IsUsed=0` + `IsCancel=0`，并排除特例条码 `RAFWTO0000001492`。
- **锡膏冰箱温湿度无表**：现有 `TemperatureDevice`（16 行）/`TemperatureDeviceData`（34.1 万行）/`TemperatureDeviceDataWarn`（2.1 万行）是**厂区环境**维度，不是锡膏冰箱。

### 库里已有的锡膏业务规则（API 化时不能丢）

员工号必填+合法性、线别必填+有效、辅料条码须有对应状态记录、**出冰箱未满 4 小时不许领用/搅拌**、解冻超时/未到不可领用、**FIFO 强制先开指定那瓶**、**线体有空瓶未回收不许领新膏**、各状态唯一性（已出不能再出/已退不可再退/已回收不能再入冰箱）、超 6 个月未用需确认、**空瓶回收一次作废 6 张表的 `IsCancel`**。

## 范围

**做**：
1. `API_GetSolderData` 修正（口径统一、宽度、错误码、异常处理、隔离级别、xml_tmp 收口）。
2. `API_UploadSolderData` 补业务（报文解析 → 按事件类型写 `Accessory*` 表、幂等、错误码、规则接入）。
3. 剩余锡膏明细报表对象开发（逐条码明细 + 搅拌转速列 + 48 小时无领用列 + 二次入冰箱时间）。
4. 锡膏冰箱温湿度数据线（独立表，设备维度，半小时一条）。

**不做**（除非另行确认）：改造图1 那 11 个既有插件本身；厂区环境温湿度那条线（`TemperatureDeviceData` / `WebAPI_TH*`）。

## 待确认（阻塞）

1. **上传报文的 JSON Schema** 与事件类型枚举。
2. **设备事件没有员工号** —— 业务规则第一条就卡「员工号必填」，用设备号代替还是绑定班组？
3. **4 小时限制 / 解冻状态机 / FIFO / 空瓶未回收禁领** 由设备侧自动执行（API 复制规则）还是仍人工扫码触发（API 只落库）？**这一条决定工作量差一个数量级**。
4. **「48 小时后无领用」计时起点**：出冰箱还是二次入冰箱之后？
5. 是否沿用现有推送的特例排除 `RAFWTO0000001492`。
6. 搅拌转速量纲（rpm？精度？是否留设备号与上报时间戳）。
7. 锡膏冰箱型号与数量 → 温湿度表建一张带设备类型还是按冰箱分表。
8. 温湿度供应商上报格式与断网补传。
9. 温湿度（设备维度）与条码维度报表如何并存。
10. 报表挂在哪：新建看板，还是并入已有的「SMT辅料管控看板」。
11. Get 的取数表统一到 `VendorDeliveryItemLot` 还是 `WW_RMInventory`。

## 线上报文实测（2026-12-11 监控补齐）

监控 `xml_tmp` 后，**上报报文 JSON Schema 与事件枚举已从线上取得**（不再需要口头问供应商）：

- **事件类型枚举**：`FreezerSolder`（入冰箱）/ `DefrosterSolder`（出冰箱·解冻）/ `MixerSolder`（搅拌），历史还有大写 `FREEZER` 写法。
- **事件报文字段**：`action`、`data.sn`（锡膏条码）、`data.location`、`data.station`（工位 F138）、`data.stage`（A1）、`data.systemId`、`userId`（工号，如 2111872）、`language`、`requestTime`（ISO 串或 `0`）。
- **查询报文字段**：锡膏条码在三种位置并存 —— 根级 `LotSN`、嵌套 `data.LotSN`、`data.sn`，**改造必须三种都兼容**。
- **工号有**：`userId` 字段存在 → 需求12 阶段 0 第 3 条「设备事件没有员工号」不成立，现有业务规则第一关可过。
- **搅拌转速仍缺**：事件报文里没有转速字段，需另与供应商确认。
- **Upload 不是停用，是间歇性联调**（14:14 复核修正）：全量历史 **37 条**，10-12~10-16 集中一批，断了近两个月后 **2026-12-11 14:10 / 14:12 又上报 2 条**（`DefrosterSolder` + `MixerSolder`，sn `RAFYX030000103658`）。设备侧按「先 Get 查、再 Upload 报」的节奏在试。⚠️ 这两条事件**依然零落库**，设备端会收到「上传成功」但 MES 查不到记录。
- **Get 全量 38 条**：无 action 32、`FREEZER` 6；条码字段位置 `data.LotSN` 16 / 根级 `LotSN` 12 / `data.sn` 10 → **Upload 按 `data.sn` 解析，Get 必须三种都兼容**。
- 事件型报文条码**统一在 `data.sn`**；`requestTime` 今天传的是正常 ISO 时间戳（早期有传 0 的），`userId=2111872` 与 10 月一致 → 幂等键可用 `action + sn + requestTime`。
- **库里无承接设备事件的表**：搜 Solder/Freezer/Defrost/Mixer/Stir 只命中 `AccessoryStir` 与 `WaveSolderingCheck`。

详见 `tasks/jiban-mes-prod/dev/solder-device-gateway-api/monitoring-2026-12-11.md`。

## 交付目录

`tasks/jiban-mes-prod/dev/solder-device-gateway-api/`

| 文件 | 内容 |
|---|---|
| `plan.md` | 任务计划：阶段 0~3、交付物清单、待确认汇总 |
| `review.md` | 两个 API 过程缺陷清单（11 项，分级） |
| `current-logic.md` | 当前逻辑逐步行号说明与可覆盖场景 |
| `target-scope.md` | 11 个锡膏插件盘点、业务表行数、10 条业务规则、替代关系判断 |
| `report-requirements.md` | 报表需求拆解：每列来源、三条标注的缺口 |
| `monitoring-2026-12-11.md` | 供应商接口请求监控：报文 Schema、事件枚举、Upload 停用、扫码质量 |

## 归档说明（2026-12-11）

**接口部分已上线基板正式库并经供应商实测通过**：正式库现网 `API_GetSolderData` Rev9 / `API_UploadSolderData` Rev14。

| 能力 | 状态 |
|---|---|
| 四个动作落库（入库 / 回温 / 搅拌 / 回流） | ✅ 回流 = 二次入冰箱，与入库同一套逻辑 |
| 空瓶卡控 `SOLDER_24` | ✅ 已实测 |
| 领用卡控 `SOLDER_26`（已领用未退回不能入库） | ✅ 已上线，未实测 |
| 回流次数上限 5 次 `SOLDER_25` | ✅ 已上线，未实测 |
| 转速 `data.mixspeed` → `MixSpeed` 列 | ✅ 已实测（两张表补列） |
| 回流超时 `data.reflowTimeout` | ✅ 只记录不校验，已实测 |
| 留痕 `SolderDeviceApiLog` + 原始报文 `xml_tmp` | ✅ 每次调用都写 |
| 错误码字典 14 条 | ✅ |

发布编号、供应商实测明细、未实测分支见 `tasks/jiban-mes-prod/dev/solder-device-gateway-api/测试记录.md` 第八节；现网接口口径见同目录 `接口契约.md`。

**报表部分未做**：剩余锡膏明细（搅拌转速 / 二次入冰箱时间 / 48 小时未领用），需求与已定口径见 `report-requirements.md`；锡膏冰箱温湿度无专用表，本期不做。

## 归档说明

尚未写库、尚未发布。等阶段 0 的 11 条口径确认后，先做 `API_GetSolderData` 修正（范围小、可独立上线），再按事件类型补 `API_UploadSolderData`，报表对象并行推进。
