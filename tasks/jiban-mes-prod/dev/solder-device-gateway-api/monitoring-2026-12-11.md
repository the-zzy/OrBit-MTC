# 供应商（锡膏设备）接口请求监控 — 2026-12-11

- 库：jiban-mes-prod（基板正式）
- 监控对象：`API_GetSolderData` / `API_UploadSolderData` 的入站请求（报文留档表 `dbo.xml_tmp`）
- 口径：`xml_tmp` 只有 `ID` 聚簇主键（identity，与时间单调相关），`CreateDate` / `TriggerProcedure` 均无索引 → 统计走 **ID 区间**（二分探测出当天 ID 下界，再按聚簇索引 seek），不做 CreateDate 全表扫。

---

## 一、今日结论

| 过程 | 今日调用 | 近 7 天 | 状态 |
|---|---|---|---|
| `API_GetSolderData` | **5 次** | 25 次 | 活着，但全是**重复查同一个批号** |
| `API_UploadSolderData` | **0 次** | 0 次 | **已停用近 2 个月**（最后一次 2026-10-16） |

今日（2026-12-11）全库接口报文 21319 条，供应商侧相关只有 `API_GetSolderData` 5 条。

**今日 5 次 Get 请求明细**（同一批号、同一分钟内反复重试）：

```
13:16:52  {"LotSN":"RAFYX030000103765","language":2,"requestTime":0}
13:17:01  {"LotSN":"RAFYX030000103765","language":2,"requestTime":0}
13:19:38  {"language":2,"requestTime":0,"LotSN":"RAFYX030000103765"}
13:21:47  {"LotSN":"RAFYX030000103765","language":2,"requestTime":0}
13:21:57  {"LotSN":"RAFYX030000103765","language":2,"requestTime":0}
```

- 该批号在 `WW_RMInventory` 与 `VendorDeliveryItemLot` **都存在**（各 1 行）→ 这 5 次都走通了，返回 4 个字段。
- 5 分钟内查同一批号 5 次，且 `requestTime` 恒为 `0` → 设备侧在轮询或重试，**没有拿到想要的结果就反复问**。
- 报文用**根级** `LotSN` 字段 → 与现网过程 `JSON_VALUE(@InputParParameter,'$.LotSN')` 对得上，能取到。
- `language:2` 传了，但过程**没有语言入参**，多语言没实现。

---

## 二、关键发现：Upload 侧两个月无调用，设备事件链路是断的

`API_UploadSolderData` 全库历史**只有 35 条**，全部集中在 **2026-10-12 ~ 2026-10-16**。这 35 条报文正是设备事件：

```json
{"action":"MixerSolder",   "data":{"sn":"RAFYX030000099088","location":"TT01","station":"F138","stage":"A1","systemId":"1","userId":"2111872"},
 "language":2,"requestTime":"2026-10-12T18:14:57","userId":"2111872"}
{"action":"DefrosterSolder",...}
{"action":"FreezerSolder",  ...}
```

**设备侧的事件枚举已经现成**（这正是需求12 阶段 0 第 2 条要的答案）：

| action | 含义 | 对应现有业务表 |
|---|---|---|
| `FreezerSolder` | 入冰箱 | `AccessoryInRefrigerator` |
| `DefrosterSolder` | 出冰箱/解冻 | `AccessoryOutRefrigerator` |
| `MixerSolder` | 搅拌 | `AccessoryStir` |

报文字段：`action` / `data.sn`（锡膏条码）/ `data.location` / `data.station`（工位 F138）/ `data.stage`（A1）/ `data.systemId` / `userId`（工号）/ `language` / `requestTime`（ISO 时间戳）。

**但库里没有任何承接这些事件的表** —— 搜 `Solder` / `Freezer` / `Defrost` / `Mixer` / `Stir` 只命中 `AccessoryStir`（有业务表但没有设备事件字段）和 `WaveSolderingCheck`。也就是说 Upload 就算现在补上落库逻辑，事件也无处可去（除映射到上面三张 `Accessory*` 表）。

### 事件报文流向曾在两个过程间漂移

- **2026-10-12 ~ 10-16**：事件报文打 `API_UploadSolderData`（action 型）。
- **2026-11-10 00:30~00:33**：同样的 action 型报文（`action":"FREEZER"`）打到了 **`API_GetSolderData`** —— 当时 Get 过程只认根级 `$.LotSN`，这批请求**必然全部失败**（返回 -1「参数[LotSN]不能为空」）。
- **2026-11-10 之后**：Get 侧改成只发查询报文（根级或嵌套 `data.LotSN` / `data.sn`）。

### 报文格式在 12-10 中途改过

| 时间 | 报文结构 | 现网过程能否解析 |
|---|---|---|
| 11-23 ~ 12-10 12:39 | `{"data":{"sn":...}}` / `{"data":{"LotSN":...}}` | **不能**（现网只认根级 `$.LotSN`） |
| 12-10 12:55 起 | `{"LotSN":...}` 根级 | 能 |

现网 `API_GetSolderData` 的 `modify_date` = **2026-12-10 11:00**，正好在这批格式切换中间 → 过程是被改过以适配根级格式的。**改造前 12-10 12:39 那批嵌套报文是失败的**，日志里看不到失败记录（失败也只写 `xml_tmp` 同一张表）。

---

## 三、批号扫错的样本（设备侧 OCR/扫码质量）

今日近两日出现 3 组「差一个字符」的批号，都因**两表都查不到**被拒（返回 -1「锡膏条码[X]在系统中不存在！」）：

| 供应商发来的 | 系统里真实存在的 | 差异 |
|---|---|---|
| `RAFYX0300001038201` | `RAFYX030000103820` | 多一个尾字符 `1` |
| `RSZFPY00200000010681` | `RSZFPY0020000001068` | 多一个尾字符 `1` |
| `RGFM3000000005809` | `RGFMJ000000005809` | **`J` 误识为 `3`** |

第三组是典型的 **J/3 混淆**（锡膏条码里 `J` 与 `3` 视觉接近）。这批请求供应商重试了正确的批号（同一时段 `RGFMJ000000005809` 也有成功记录），说明**现场是靠人工重扫解决的，不是系统兜住了**。

---

## 四、监控数据里的其它供应商接口（非锡膏，供对照）

今日全库报文 21319 条的构成（`xml_tmp.TriggerProcedure`）：

| 过程 | 今日 | 说明 |
|---|---|---|
| `Txn_SPIUpLoadDoMethod` | 20837 | SPI 上传（占 98%），非本次范围 |
| `SRM_CreateVendorDelivery` | 390 | SRM 供应商送货单 |
| `SRM_CreatePO` | 68 | SRM 采购订单 |
| `API_UploadStencilInspectionData` | 10 | 钢网检测上传（同族 API，正常在跑） |
| `OAInterface_LXPickingList` | 6 | OA 领料单 |
| **`API_GetSolderData`** | **5** | **本次监控对象** |
| `SRM_CreateVendorMatMove` | 2 | SRM 供应商移库 |

`ApiLog` 今日只有 1 条（`Customs/ReceivePlan`），与锡膏无关 —— 锡膏接口**不走 `ApiLog`**，只走 `xml_tmp`。

---

## 五、由此确认/修正的事实（回填到需求12）

| 项 | 之前的假设 | 监控后确认 |
|---|---|---|
| 上报报文 JSON Schema | 未知 | **已从线上报文取得**（见第二节） |
| 事件类型枚举 | 未知 | **已确定**：`FreezerSolder` / `DefrosterSolder` / `MixerSolder`（另有历史 `FREEZER` 大写写法） |
| 锡膏条码字段名 | 未知 | **`data.sn`**（事件型）/ **`LotSN`** 或 `data.LotSN` 或 `data.sn`（查询型）→ **三种都在用，要兼容** |
| 设备号/工位 | 未知 | `data.systemId` / `data.station`（F138）/ `data.location`（TT01）/ `data.stage`（A1） |
| 员工号 | 未知 | **报文里有**：`userId`（如 `2111872`）→ 需求12 阶段 0 第 3 条「设备事件没有工号」**不成立，工号有**，规则链第一关可过 |
| 语言 | 未知 | `language`（如 2）→ 过程需加语言入参 |
| 请求时间 | 未知 | `requestTime`（ISO 串，或 `0`）→ **幂等键可由 `requestTime` + `sn` + `action` 组成**，但设备侧偶尔传 0，要兜底 |
| 搅拌转速 | 无来源 | 事件报文里**也没有**转速字段 → 需与供应商确认设备能否提供 |

---

## 六、由此暴露的三个待办

1. **Upload 停了两个月** —— 要么供应商侧停用了，要么调用失败了没人管。**先问供应商：10-16 之后为什么不再上报？** 这决定需求12 是「补实现」还是「重新对接」。
2. **报文格式三套并存**（`data.sn` / `data.LotSN` / 根级 `LotSN`）→ 改造时必须**三种都兼容**，否则 11-23 ~ 12-10 那批历史调用方会继续失败。
3. **条码扫码质量**（J/3 混淆、多尾字符）→ 建议设备侧加校验或 MES 侧加「近似条码提示」（找到唯一前缀匹配时回「您是否要查 XXXXXX」），属需求12 范围外但影响现场体验。

---

## 七、14:14 复核修正：Upload 刚刚复活（重要）

首次监控（13:30 左右）时 `API_UploadSolderData` 最后一条是 2026-10-16，判定「停用近 2 个月」。**14:14 全量导出时发现新报文，供应商今天正在联调**：

| 时间 | 过程 | 报文 |
|---|---|---|
| 14:09:14 | Get | `{"LotSN":"RAFYX030000103658","language":2,"requestTime":0}` |
| 14:10:25 | **Upload** | `{"action":"DefrosterSolder","data":{"sn":"RAFYX030000103658","station":"F138","location":"TT01","stage":"A1","systemId":"1","userId":"2111872"},"language":2,"requestTime":"2026-12-11T14:10:26","userId":"2111872"}` |
| 14:12:39 | **Upload** | `{"action":"MixerSolder","data":{"sn":"RAFYX030000103658",...},"requestTime":"2026-12-11T14:12:40","userId":"2111872"}` |

**结论修正**：

- Upload **不是停用，是间歇性联调** —— 10-16 之后断了近两个月，今天 14:10 又有两条。设备侧在按「先查后报」的节奏试：先 Get 查 `RAFYX030000103658`，再报 `DefrosterSolder`（出冰箱）+ `MixerSolder`（搅拌）。
- 这两条事件**依然零落库**（Upload 无业务写入），设备端会收到「数据上传成功！」但 MES 里查不到任何记录 —— 现场如果按「上传成功」就认为入库了，会直接踩坑。
- 事件报文的 `requestTime` 今天传的是**正常 ISO 时间戳**（不是 0），`userId=2111872` 与 10 月那批一致 → 设备侧版本没变，幂等键可用 `action + sn + requestTime`。

**全量历史（14:14 导出，全表 ID 区间扫描）**：

| 过程 | 条数 | 时间跨度 | action 分布 | 条码字段位置 |
|---|---|---|---|---|
| `API_GetSolderData` | **38** | 2026-11-10 00:30 ~ 2026-12-11 14:09 | 无 action 32、`FREEZER` 6 | `data.LotSN` 16、根级 `LotSN` 12、`data.sn` 10 |
| `API_UploadSolderData` | **37** | 2026-10-12 17:32 ~ 2026-12-11 14:12 | `MixerSolder` 13、`FreezerSolder` 12、`DefrosterSolder` 12 | `data.sn` 37（**全部**） |

→ 事件型报文条码**统一在 `data.sn`**；查询型三种位置都在用（`data.LotSN` 最多）。改造时：Upload 按 `data.sn` 解析即可，Get 必须三种都兼容。

全量报文见 `monitor/请求报文样本.md`（机器可读版 `var/solder_requests_all.json`）。

> 方法修正：13:30 那次统计里 `solderRows=0`、`upload_total_ever=35` 都是**参数化写法踩坑**造成的假象 —— pymssql 会给字符串参数自动加引号，`IN ('a','b')` 预拼成带引号的串再传参会被当成**一个**字面量。14:14 改用占位符 + 内联字面量交叉校验后为 38 / 37。**此前文档里「Upload 历史仅 35 条」的结论作废。**

---

## 八、方法与留痕

- 一次性脚本（已删除）：`scripts/_solder_req_monitor.py`（ID 区间二分 + 按过程分组）、`scripts/_solder_req_final.py`（批号存在性对比）、`scripts/_apilog2.py`（ApiLog）。
- 结果文件：`var/solder_req_monitor.json`、`var/solder_req_detail.json`、`var/solder_req_final.json`、`var/supplier_req_monitor.json`、`var/apilog_today.json`。
- ⚠️ **运维注意**：对 `xml_tmp` 按 `TriggerProcedure` 过滤会走全表扫（970 万行 / 82 GB）。本次靠 ID 区间规避，但**长期监控建议给 `xml_tmp` 加 `CreateDate` 非聚簇索引 + 清理策略**（已列入需求12 的接口改造清单）。
- 本轮**只读**，未改库未发布。
