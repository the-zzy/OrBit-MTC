# API_GetSolderData / API_UploadSolderData 当前逻辑与可覆盖场景

- 库：jiban-mes-prod（基板正式）
- 源码：`library/jiban/_procedures/API_GetSolderData.sql`、`library/jiban/_procedures/API_UploadSolderData.sql`（2026-12-10 从库里拉取，与现网一致）
- 前序：`review.md`（缺陷清单）、`target-scope.md`（11 个锡膏插件盘点）、`report-requirements.md`（图2 报表需求）

---

## 一、调用契约（两个过程完全一致）

```sql
CREATE PROCEDURE dbo.XXX
    @I_ReturnMessage   NVARCHAR(MAX) = '' OUTPUT,  -- 返回消息
    @InputParParameter NVARCHAR(MAX) = ''          -- 传入 JSON
```

- **入参**只有一个：整包 JSON 报文。
- **出参**只有一个：`@I_ReturnMessage`（OUTPUT），内容是 `ServerMessage:xxx` 文本。
- **返回值**：`0` = 成功，`-1` = 失败（各分支都是这两种，无第三种）。
- **没有** 业务数据输出参数。查询结果靠 `SELECT` 结果集返回（只有 Get 有）。

⚠️ 调用写法提醒：题目里给的调用样例

```sql
EXEC dbo.API_GetSolderData @I_ReturnMessage = N'' , @InputParParameter = N''
```

有两个问题：
1. **`@I_ReturnMessage` 没写 `OUTPUT`** —— T-SQL 里不给 `OUTPUT` 关键字就取不回值，消息会被丢弃。要写成 `@I_ReturnMessage = N'' OUTPUT`。
2. **两个参数都传空串** —— 直接命中第一关校验，返回 `-1` + `ServerMessage:参数[InputRequest]不能为空！`。
   注意参数名对不上：过程参数叫 `InputParParameter`，报错文案却写 `InputRequest`，编排侧按文案做字段匹配会找不到。

---

## 二、API_GetSolderData 逻辑

按代码顺序：

| 步 | 动作 | 失败返回 |
|---|---|---|
| 1 | `@InputParParameter` 为空 → 报错 | -1 `参数[InputRequest]不能为空！` |
| 2 | **INSERT `dbo.xml_tmp`**（`xmlcol`=原始报文, `TriggerProcedure`=过程名, `CreateDate`=GETDATE） | — |
| 3 | `ISJSON(@InputParParameter) = 0` → 报错 | -1 `传入的参数[InputRequest]非JSON格式！` |
| 4 | `JSON_VALUE(@InputParParameter, '$.LotSN')` 取锡膏批号，为空 → 报错 | -1 `参数[LotSN]不能为空！` |
| 5 | **存在性校验**：`NOT EXISTS (SELECT 1 FROM dbo.WW_RMInventory WHERE LotSN = @LotSN)` → 报错 | -1 `锡膏条码[xxx]在系统中不存在！` |
| 6 | **取数**：`SELECT a.LotSN, b.prdname AS ProductName, a.ProductionDateCode, a.ProductionLotNO FROM dbo.VendorDeliveryItemLot a INNER JOIN dbo.Product b ON b.ProductId = a.ProductId WHERE a.LotSN = @LotSN` | — |
| 7 | 置消息 `锡膏信息获取成功！`，返回 0 | 0 |

外层包 `SET NOCOUNT ON` + `SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED` + `BEGIN TRY / BEGIN CATCH`（CATCH 里回 `过程执行失败，失败原因[...]` 并返回 -1）。

**返回字段只有 4 个**：批号 / 料号（`Product.prdname`）/ 生产日期码（`ProductionDateCode`）/ 生产批号（`ProductionLotNO`）。

**关键口径问题**（详见 `review.md`）：第 5 步查 `WW_RMInventory`（原料库存），第 6 步取 `VendorDeliveryItemLot`（供应商送货明细）—— **校验表 ≠ 取数表**。校验过但取数表没有该批号时，过程返回 0 +「锡膏信息获取成功！」+ **空结果集**，设备端拿到「成功」却无数据。

---

## 三、API_UploadSolderData 逻辑

| 步 | 动作 | 失败返回 |
|---|---|---|
| 1 | `@InputParParameter` 为空 → 报错 | -1 `参数[InputRequest]不能为空！` |
| 2 | **INSERT `dbo.xml_tmp`**（原始报文留档） | — |
| 3 | `ISJSON(...) = 0` → 报错 | -1 `传入的参数[InputRequest]非JSON格式！` |
| 4 | **直接置消息 `数据上传成功！` 返回 0** | 0 |

**没有任何业务落库、没有任何字段解析、没有 INSERT 到业务表。** 上传的锡膏数据只留在 `xml_tmp.xmlcol` 里（该表 961 万行 / 约 80 GB，只有 ID 聚簇主键、无 CreateDate 索引）。

对比同族 `API_UploadPanelBindingData`：它解析 `$.UnitList` 并写 `dbo.DataChainAssembly`。Upload 与它同名同族却缺了实现部分 —— 是模板复制后未实现。

---

## 四、可以覆盖哪些场景

### 现成能用的

| 场景 | 覆盖度 | 说明 |
|---|---|---|
| **锡膏/辅料批号信息查询**（设备或上位机拿一个批号，问 MES：这个批号在不在、什么料号、日期码、生产批号） | ✅ Get 能用 | 入参 `{"LotSN":"xxx"}`；出参 4 个字段 + 消息 |
| **报文留档/审计**（谁在什么时候传了锡膏报文） | ✅ 都能用 | 两个过程都往 `xml_tmp` 写一行原文，可用于事后追查设备调用 |
| **参数合法性拦截**（非 JSON、空参数、批号不存在） | ✅ 都能用 | 返回 -1 + 中文文案 |

### 不能用（要做必须先改造）

| 场景 | 为什么不能用 |
|---|---|
| 锡膏上传入库（设备传使用记录 → 进 MES） | Upload 零落库，业务表没有数据 |
| 锡膏领用 / 入冰箱 / 出冰箱 / 搅拌 / 上料 / 空瓶回收 / 退回 / 上线 | 对应 `AccessoryGetUse`、`AccessoryIn/OutRefrigerator`、`AccessoryStir`、`AccessoryFeeding`、`AccessoryPlantEmptyRecoveryBottle`、`AccessoryBackspace`、`AccessoryUpline` 七张表，一个都没写 |
| 搅拌转速采集 | `AccessoryStir` 无转速列，全库无来源（人工填不出，只能设备报） |
| 锡膏冰箱温湿度（半小时一条） | 无锡膏冰箱专用表；现有 `TemperatureDeviceData` 是厂区环境维度 |
| 48 小时未领用告警 | 现有机制在 `AccessoryTimeOutSendMsgToOADoMethod`（2880 分钟 + 推 OA），不走 API |
| 幂等 / 防重传 | 无幂等键，设备断线重传会产生重复行 |
| 错误码分支处理 | 只有中文文案，无错误码字典、无多语言参数，设备端只能整串匹配 |

---

## 五、覆盖度小结

- **Get**：一个只读查询接口 + 一个报文日志写入点，能覆盖「锡膏批号信息查询」这一件事。
- **Upload**：目前**只覆盖「报文留档」**，不具备任何业务覆盖能力。
- 与图1 那 11 个锡膏插件（领用/入出冰箱/搅拌/上料/空瓶回收/退回/上线/明细/料号增加/条码启动）比对：**覆盖 0 个**。
- 与图2 报表需求（搅拌转速、48 小时无领用、冰箱温湿度）比对：**搅拌时间/48 小时无领用靠现有表可派生，但 API 不参与；搅拌转速和冰箱温湿度必须靠设备上报，当前无通道**。

一句话：这两个过程目前是「**锡膏批号查询 + 报文留档**」两个壳，设备化对接需要的**上传入库 + 转速 + 温湿度**三条链都还没建。

---

## 六、待确认

- [ ] 编排侧（BP+WG / ESB）是否已按 `SELECT ... AS value` 或结果集约定接这两个过程？@I_ReturnMessage 是否带 `OUTPUT`？
- [ ] Upload 的报文 JSON Schema（现无任何字段解析）与目标业务表。
- [ ] Get 的取数表到底是 `VendorDeliveryItemLot` 还是 `WW_RMInventory`（两者对同一 LotSN 都有数据，抽样 `X26…` / `RAFYX…` 品号、日期码一致）。
- [ ] 锡膏批号是否会出现超 50 字符（`@LotSN NVARCHAR(50)` vs 列 `nvarchar(100)`）。
- [ ] 错误码字典与多语言方案。
- [ ] xml_tmp 是否继续留档，还是换窄表 + 清理策略。
