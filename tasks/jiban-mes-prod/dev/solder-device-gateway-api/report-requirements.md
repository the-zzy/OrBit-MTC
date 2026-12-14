# 锡膏设备网关 API：报表/设备数据需求补充（图2）

- 库：jiban-mes-prod（基板正式）
- 依据：用户附图（剩余锡膏明细表头 + 标注）+ 查库已确认的过程与表结构
- 前序交付：同目录 `review.md`（API 过程评审）、`target-scope.md`（11 个锡膏插件盘点）

---

## 一、图里要什么

表格列（从左到右，截断处按图标注补）：

| 列 | 数据来源（已核实） | 现状 |
|---|---|---|
| 辅料条码 | `AccessoryGetUse.AccessoryBarcodeScan` / `AccessoryPickingOutStorage.AccessoryBarcodeScan` | 有 |
| 产品名称 | `Product.prdname` + `ProductRoot.ProductName` | 有 |
| 入冰箱时间 | `AccessoryInRefrigerator.CreateDate` | 有 |
| 出冰箱时间 | `AccessoryOutRefrigerator.CreateDate` | 有 |
| 搅拌时间 | `AccessoryStir.CreateDate` | **表里无该列**（`AccessoryStir` 只有 `AccessoryStirId / AccessoryBarcodeScan / ProductId / WorkcenterId / ScanOperator / ResourceId / UserId / BottleIsReturn / IsCancel / CreateDate`），需从 `CreateDate` 派生 |
| **搅拌转速（新增字段）** | **无来源** | **必须新增**：`AccessoryStir` 无转速列，全库也搜不到「搅拌转速/转速」相关过程或列 |
| 线体 | `AccessoryGetUse.WorkcenterId` → `Workcenter` | 有 |
| 产线领用时间 | `AccessoryGetUse.CreateDate` | 有 |
| 产线领取人 | `AccessoryGetUse.ScanOperator` → `PersonInfo.PersonName` | 有 |
| 二次入冰箱时间 | `AccessoryInRefrigerator` 同条码第二条有效记录（`IsOut` / `IsCancel` 判定） | 有（需派生） |

标注三条：

1. **新增字段「搅拌转速」** —— 只能是设备侧上报，`AccessoryStir` 表要加列（+ 采集接口落库）。
2. **「48小时后无领用」** —— 图右侧箭头指的是「二次入冰箱时间」右边的下一列，含义是：出冰箱后 48 小时仍未被产线领用的锡膏要标出来。
   **口径已经在库里**：`AccessoryTimeOutSendMsgToOADoMethod` 里 `@OutTime=2880` 分钟 = 48 小时，条件是
   `DATEDIFF(MINUTE, AccessoryOutRefrigerator.CreateDate, GETDATE()) > 2880 AND IsUsed=0 AND IsCancel=0`
   → 说明「48 小时」在现有业务里已经等于「锡膏出冰箱后未领用的超时阈值」，且已有 OA 推送。
   **可复用的标记位**：`AccessoryOutRefrigerator.IsUsed`（bit，not null）就是「是否已被领用」；据此 `DATEDIFF(MINUTE, 出冰箱时间, GETDATE()) > 2880 AND IsUsed=0` 即「48小时后无领用」。
3. **「需要单独一个半小时一次的冰箱温湿度记录 供应商提供」** —— 要一条**独立的**冰箱温湿度记录线，每 30 分钟一条，数据由供应商提供。

---

## 二、三条需求的落地缺口

### 需求 1：搅拌转速（新增字段）

- 表现有 `AccessoryStir` 无转速列；全库 `sys.sql_modules` 搜「搅拌转速」「转速」**零命中**。
- 现有搅拌动作是人工在 PDA/PC 上扫条码（`AccessoryStir` 静态事务对象），**人工填不出转速** → 转速只能由搅拌设备提供。
- 这条直接坐实了「设备网关」是必需项：`API_UploadSolderData` 要能上报搅拌事件 + 转速。
- 落地：`AccessoryStir` 加列（转速值 + 设备号/上报时间），`API_UploadSolderData` 增加搅拌事件分支写入；或走设备事件表再转写。

### 需求 2：48 小时后无领用（标记列）

- 数据全在，不用新采集：`AccessoryOutRefrigerator.IsUsed` + `CreateDate`。
- 现成参考：`AccessoryTimeOutSendMsgToOADoMethod` 的 2880 分钟口径。
- 注意两个口径差异，需业务确认：
  - 现有超时推送是「出冰箱后超 48 小时且 IsUsed=0」，**不分是否二次入冰箱**；
  - 图里这一列排在「二次入冰箱时间」之后，若要按**二次入冰箱**重新计时，则不能用 `AccessoryOutRefrigerator.CreateDate`，要用第二次入冰箱后的那条 `AccessoryInRefrigerator.CreateDate`。两种口径结果不同。
- 该过程还有个特例：排除条码 `RAFWTO0000001492`。报表要不要同样排除，需确认。
- 超时提醒的推送对象走 `TypeCodeItem` 里 `TypeCodeId='TPCX0000000M'` 维护的人。

### 需求 3：冰箱温湿度（半小时一条，供应商提供）

- **没有锡膏冰箱专用的温湿度表**。库内现有温湿度是**厂区环境**用的通用设备表，不是锡膏冰箱：
  - `TemperatureDevice`（台账，16 行）、`TemperatureDeviceData`（34.1 万行）、`TemperatureDeviceDataWarn`（2.1 万行）
  - `TemperatureDeviceData` 列：`sn / ClientId / deviceName / deviceTypes / temperature / StdTemperature / humidity / StdHumidity / formaldehyde / tvoc / pm25 / pm10 / pm100 / carbonDioxide / ammonia / light / pressure / ph / do1 / do2 / di1 / warning / status / electricity / CreateDate?`
  - 这套是**怀兴（移远）平台**那条线（与需求10 温湿度设备同一域），**不是锡膏冰箱专用**。
- 基板库另有一整套 WebAPI 温湿度看板（`WebAPI_THKanbanLean` / `WebAPI_THOverviewCard` / `WebAPI_THRoomTrendBundle` / `WebAPI_GetTHBuildingOverview_Kanban` / `WebAPI_GetTHFloorOverview_Kanban` / `WebAPI_THAlertList` / `WebAPI_THDeptPassRate` / `WebAPI_THEnvIndicatorTrend` / `WebAPI_THRoomDetailCard`）和 `Sync_Humiture` 同步过程 —— 同样是**厂房环境**，不是锡膏冰箱。
- 结论：**锡膏冰箱温湿度要新建一条独立数据线**，表结构参考 `TemperatureDeviceData` 但要区分冰箱（设备类型/位置），且写入靠设备上报（半小时一次）。
- 一条重要口径：温湿度数据**按设备维度**，而表格是**按辅料条码维度**。图里没有「冰箱温湿度」列 —— 说明它是**另一张表/另一个报表**，不是这一张的列。落库表与展示表要分开。

---

## 三、这张表归谁

- 图里这个表（辅料条码 + 入/出冰箱 + 搅拌 + 线体 + 领用 + 二次入冰箱）**不是** `AYOR` 剩余锡膏明细查询元（`MTD1000000O9` / `AccessoryOutStorageReturnQuery`）。那个查询元两个页签的取数是：
  - 工厂级：`AccessoryInventoryQueryDoMethod` + `AccessoryInventoryItemQueryDoMethod` → 只出**按料号汇总的「剩余数」**（`AccessoryPickingOutStorage` 汇总），列是 `ProductName / ProductDescription / 剩余数`
  - 产线级：`AccessoryInventoryProductionLineQueryDoMethod` + `AccessoryInventoryProductionLineItemQueryDoMethod` → `AccessoryGetUse` 汇总，同样只出剩余数
  - 两级子查询都是 `GROUP BY` 汇总，**没有逐条码明细列**
- 与图里列最接近的是 **`AccessoriesMaterialDetailDoMethod`（辅料明细）**，它已经输出了：领料人/领料时间/入冰箱操作员/入冰箱时间/出冰箱操作员/出冰箱时间/线体(`WorkcenterName`)/产线领取人/产线领用时间/车间空瓶回收时间/仓库空瓶回收时间，三段 UNION（`AccessoryPickingOutStorage` / `StockListItemLot` / `AccessoryGetUse`）。
  → **图里这张表大概率是 `AccessoriesMaterialDetailDoMethod` 的改造版**：在它基础上加「搅拌时间」「搅拌转速」「二次入冰箱时间」「48小时后无领用」。
  注意 `AccessoriesMaterialDetailDoMethod` 拉取时文件名未落到 `var/procs/`（`SAVED ... bytes=13678` 提示成功但目录里找不到该文件），**正文未完整读**，改前必须重新拉取核对。

---

## 四、结论

| 需求 | 现有实现能覆盖吗 | 需要做什么 |
|---|---|---|
| 搅拌时间 | 能（`AccessoryStir.CreateDate` 派生） | 报表加列 + 关联 |
| 搅拌转速 | **不能** | 表加列 + 设备上报 + 采集接口 |
| 48 小时后无领用 | **能**（`IsUsed` + `CreateDate`，2880 分钟口径已有先例） | 报表加列；确认计时起点（首次出冰箱 or 二次入冰箱）、是否排除特例条码 |
| 冰箱温湿度（半小时） | **不能**（现有温湿度是厂区环境，非锡膏冰箱） | 新建冰箱温湿度表 + 设备上报通道 + 独立报表；数据是设备维度，与条码维度表分离 |

三条需求里有两条（转速、温湿度）**都必须依赖设备侧上报**，这与前序结论一致：`API_UploadSolderData` 目前零落库，必须实现。

---

## 五、待确认 / 未完成

- [ ] 图里这张表**是不是** `AccessoriesMaterialDetailDoMethod` 的改造版？若是，改造哪个过程、哪个插件/查询元挂载？（`AccessoriesMaterialDetailDoMethod` 正文未读到，`var/procs/` 里也缺该文件，需重新拉取）
- [ ] `AccessoriesMaterialDetailDoMethod` 挂哪个插件/菜单？（本轮未查 `SysPlugIn` 里对该过程的引用）
- [ ] 「搅拌转速」的单位、量纲、精度（rpm？），以及是否要留设备号和上报时间戳。
- [ ] 「搅拌时间」取 `AccessoryStir.CreateDate` 还是最后一条搅拌记录？一次领用多次搅拌取哪个。
- [ ] 「48 小时后无领用」的计时起点：出冰箱（`AccessoryOutRefrigerator.CreateDate`，与现有 2880 分钟推送一致）还是二次入冰箱后？两者结果不同。
- [ ] 该列是否沿用现有推送的特例排除（`RAFWTO0000001492`）。
- [ ] 锡膏冰箱有几种型号 / 几个？需要建几张温湿度表还是一个表带设备类型区分？
- [ ] 冰箱温湿度数据的**供应商上报格式**（设备号、时标、精度、传输协议）和半小时一次的容错（断网补传？）。
- [ ] 冰箱温湿度是独立报表还是要并进图里这张表（按条码维度没法放设备维度数据）。
- [ ] 温湿度是否复用怀兴/移远那条 `TemperatureDeviceData` 通道并加设备类型区分，还是基板本地另建。
- [ ] 「搅拌转速」与「温湿度」两路设备上报，是否都走 `API_UploadSolderData`，还是拆两个过程（一个过程两种事件，事务和幂等会更复杂）。
- [ ] 现有 `AccessoryStir` 表加列是否影响已有 `Query_AccessoryStirDoMethod`（搅拌查询）等读方。

---

## 六、已定口径（2026-12-11 用户确认）

| 项 | 决定 | 实现含义 |
|---|---|---|
| **报表「线体」列** | **取领用操作的线体** | 用 `AccessoryGetUse.WorkcenterId` → `Workcenter.WorkcenterName`，**不是** `AccessoryStir.WorkcenterId` |
| **设备搅拌记录** | **不需要线体** | `AccessoryStir.WorkcenterId` 保持默认空串，Upload 分支不改、不建工位映射表 |
| 搅拌转速 | 仍缺 | 设备 `MixerSolder` 报文无转速字段（实测 3 条报文只有 `action / data.{location,sn,stage,station,systemId,userId} / language / requestTime / userId`），`AccessoryStir` 也无该列 → 报表该列先留空 |

补充说明：

- `AccessoryStir.WorkcenterId` 列默认值就是 `('')`，设备记录写入空串等价于用默认值。
- 设备报的 `station`=F138 / `location`=TT01 在 `Resource`、`Workcenter` 表里都查不到对应主键，不做映射。
- 人工搅拌记录的线体是产线（如 `WKC1000001MI`=S39 / SMT 39线、`WKC1000001J4`=S23 / SMT 23线），与设备工位不是同一口径。
- 报表口径：一瓶多次领用时线体取**最新一条**领用记录；该瓶尚未领用时线体为空。
- 产线领取人用 `LEFT JOIN PersonInfo`（设备工号如 `Z17028143` 在 `PersonInfo` 查不到，`INNER JOIN` 会漏记录）。
