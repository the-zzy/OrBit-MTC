# 锡膏设备网关 API：现有锡膏插件功能盘点与替代关系

- 库：jiban-mes-prod（基板正式）
- 目标：搞清 `API_GetSolderData` / `API_UploadSolderData` 打算替代（或并存）哪些现有锡膏功能
- 依据：`SysPlugIn` / `MESTxnObject` / `MobileObject` / `MESTxnObjectMethod` / `MobileObjectMethod` 实际查库结果 + 已落盘的 `var/procs/jiban-mes-prod/*.sql` 过程正文

---

## 一、图里 11 个插件 = 一整条锡膏实物生命周期

图片是 MES 插件列表。查库确认这 11 个都在 `SysPlugIn` 里（`IsActivity=1`），类型分两支：

| 插件命令 | 名称 | 类型 | 对象 | 落地表（过程） |
|---|---|---|---|---|
| ABKS | 锡膏退回 | 静态事务 | `AccessoryBackspace` | `AccessoryBackspace` |
| AGUE | 锡膏领用 | 静态事务 | `AccessoryGetUse` | `AccessoryGetUse` |
| AIFT | 锡膏入冰箱 | 静态事务 | `AccessoryInRefrigerator` | `AccessoryInRefrigerator` |
| AORT | 锡膏出冰箱 | 静态事务 | `AccessoryOutRefrigerator` | `AccessoryOutRefrigerator` |
| AGUA | 锡膏搅拌 | 静态事务 | `AccessoryStir` | `AccessoryStir` |
| APER | 锡膏房空瓶回收 | 静态事务 | `AccessoryPlantEmptyRecoveryBottle` | `AccessoryPlantEmptyRecoveryBottle` |
| AYFG | 锡膏上料 | 静态事务 | `AccessoryFeeding`（`Txn_AccessoryFeedingDoMethod` 已禁用，提示「请使用PDA上料」） | `AccessoryFeeding` / `AccessoryPickingOutStorage` |
| SPBT | 锡膏条码启动 | 静态事务 | `SolderPasteBarcodeTest`（走 `Txn_TestA`） | —（测试对象） |
| SDPU | 锡膏上线 | 移动事务(PDA) | `SolderPutUpLinePda`（描述：DIP锡条扫描） | 过程 `PDA_SoldrUplineCheck` |
| AFUL | 锡膏料号增加 | 移动事务(PDA) | `AccessoryManualAdd` | 过程 `PDA_MOAccessoryManualAddDoMethod` |
| AYOR | 剩余锡膏明细 | 查询元 | `AccessoryOutStorageReturnDetails`（MetadataId `MTD1000000O9`） | 只读 |

另有移动事务 `SolderUplineScan`（过程加锡膏，`PDA_AccessoryUplineScan`）。

各业务表实际有量：`AccessoryOutRefrigerator` 40.6 万、`AccessoryEmptyBottleRecovery` 40 万、`AccessoryInRefrigerator` 39 万、`AccessoryGetUse` 38.8 万、`AccessoryPlantEmptyRecoveryBottle` 38.6 万、`AccessoryStir` 29.9 万、`AccessoryPickingOutStorage` 27.3 万、`AccessoryUpline` 25.8 万、`AccessoryFeeding` 7.9 万。**这批表是活的生产数据，不是历史遗留。**

另外两张 API 专用表（历史设备对接用，字段形态与上表不同）：
- `ApiAccessoryRefrigerator`（3583 行）：`VendorId / AccessoryType(bit) / LotSN / ProductId / MoveDate / Operator` —— 供应商侧冰箱移库
- `ApiAccessoryGetUse`（921 行）：`VendorId / POName / POItem / LotSN / ProductId / UseDate / Operator`

---

## 二、现有实现里被编码进去的业务规则（设备对接必须继承）

从 `var/procs/jiban-mes-prod/` 已落盘的过程正文读出的校验链（`Txn_Accessory*DoMethod` 系列）：

1. **员工号必填 + 合法性校验**（`Txn_ScanOperatorPersonInfo` / `Txn_ScanOperatorStockScanOperator` / `Txn_ScanOperatorStirScanOperator`），失败 `RETURN -2`。
2. **线别必填 + 有效性校验**（`Txn_AccessoryGetUse` / `AccessoryStir` / `AccessoryBackspace` 都有）。
3. **辅料条码必填 + 必须有对应状态记录**，否则「没有出冰箱或者为非法数据」（领用/搅拌）、「没有领用，无需退回」（退回）、「未出仓库，不可入冰箱」。
4. **锡膏出冰箱未超过 4 小时不允许领用 / 搅拌**（`'ServerMessage:锡膏出冰箱未超过4个小时，不允许领用！'`）。
5. **解冻状态机**：超时解冻不可领用；解冻时间未到不可领用（`AccessoryThawingStateQueryDoMethod` / `AccessoryThawingState` 看板配套）。
6. **FIFO 强制**：必须先使用 `@FirstOutSN` 那瓶锡膏，否则「请先使用 XXX 这瓶锡膏」。
7. **空瓶未回收不允许领用新锡膏**（`'线体有空瓶未回收，不能领取新锡膏！'`）。
8. **状态唯一性**：已出冰箱不能再出、已入冰箱未出不能退回、已退回过不可再次退回、已空瓶回收不能再次入冰箱。
9. **锡膏超过 6 个月未使用需确认处理**（出冰箱时告警）。
10. **空瓶回收 = 全链作废**（`Txn_AccessoryPlantEmptyRecoveryBottleDoMethod`）：一次把 `AccessoryInRefrigerator / AccessoryOutRefrigerator / AccessoryGetUse / AccessoryFeeding / AccessoryUpline / AccessoryPlantEmptyRecoveryBottle` 六张表的 `IsCancel` 全置 1，并要口令密码。

这 10 条是这套业务的**真正价值所在**，也是 API 化时最容易丢的东西。

---

## 三、替代关系判断

`API_GetSolderData`（查锡膏信息）+ `API_UploadSolderData`（上传锡膏数据）看形态是**设备侧自动采集**的读/写通道：对锡膏设备（搅拌机、冰箱、点胶/印刷机）自动读写锡膏瓶状态，取代人工扫码。

对照上表，**当前两个过程实际覆盖的功能是 0**：

| 现有功能 | 现有落库表 | API 覆盖情况 |
|---|---|---|
| 锡膏领用 | `AccessoryGetUse` | 无 |
| 锡膏入/出冰箱 | `AccessoryInRefrigerator` / `AccessoryOutRefrigerator` | 无 |
| 锡膏搅拌 | `AccessoryStir` | 无 |
| 锡膏上料 | `AccessoryFeeding` / `AccessoryPickingOutStorage` | 无 |
| 过程加锡膏 / 上线 | `AccessoryUpline` | 无 |
| 空瓶回收 | `AccessoryPlantEmptyRecoveryBottle` / `AccessoryEmptyBottleRecovery` | 无 |
| 锡膏退回 | `AccessoryBackspace` | 无 |
| 剩余锡膏明细 | 查询元 `MTD1000000O9` | 无（且该查询元依赖上面那批表，API 不落库它就永远查不到设备数据） |
| 锡膏条码启动 | `SolderPasteBarcodeTest` | 无（测试对象） |
| 锡膏料号增加 | `AccessoryManualAdd` | 无 |

`API_GetSolderData` 现在做的是**锡膏批号查询**（LotSN → 料号 / ProductionDateCode / ProductionLotNO），只读，供设备或上位机先查一下这个条码在不在系统里。
`API_UploadSolderData` 上传侧**什么都没写**，只往 `xml_tmp` 落报文。

**结论**：这两个过程是「接口骨架」，不是「替代实现」。要替代图中 11 个功能，缺的是整套状态机写入 + 那 10 条业务规则。

---

## 四、替代方案要点（建议）

**方案 A：设备 API 只做采集，MES 侧仍走原有事务对象（推荐）**

- 设备侧（搅拌机/冰箱/点胶机）通过网关推事件 → 落一张**新的设备事件表**（如 `SolderDeviceEvent`：设备号、事件类型、锡膏条码、读数、时间戳、原始报文）。
- 再由 MES 侧（定时任务或人工触发）**转写**到现有 `Accessory*` 表，复用 `Txn_Accessory*DoMethod` 里的规则，或在过程内复制规则。
- 优点：现有 40 万行历史数据、看板、查询元全部继续可用；`AccessoryThawingState` 等衍生功能不用重做。
- 代价：多一层转写，要处理转写幂等与时延。

**方案 B：API 直接写现有表**

- `API_UploadSolderData` 按事件类型分支，直接 INSERT/UPDATE `AccessoryGetUse` 等表。
- 优点：链路短。
- 代价：规则要在 API 过程里重写一遍（现在一条都没写）；两个入口（人工扫码 + 设备）并发写同一批表，状态机冲突没人兜底。

倾向 A：现有表是活的、规则复杂、还有看板和查询元依赖，转写层更稳。

**无论哪个方案，API 侧必须补齐的基础项**：

1. **错误码 + 中英文案**（设备端要分支处理，不能靠匹配中文）。
2. **幂等键**：设备流水号 / 事件 ID，唯一索引，重复推送直接忽略。
3. **事件类型枚举**：至少覆盖领用 / 入冰箱 / 出冰箱 / 搅拌 / 上料 / 空瓶回收 / 退回 / 上线。
4. **状态一致性**：API 写的状态必须能被现有查询元 `AccessoryOutStorageReturnDetails` 和 `AccessoryThawingState` 看板查到，否则设备数据成了孤岛。
5. **Operator 来源**：设备事件没有员工号，现有一切都要求员工号必填 → 要定「设备自动事件用设备号 + 班组」的映射规则。
6. **xml_tmp 收口**：不再无条件写；或加 `CreateDate` 索引 + 清理策略。
7. **`@LotSN` 宽度改 `NVARCHAR(100)`**，与库列一致。

---

## 五、待确认 / 未完成

- [ ] 这次设备对接**到底替代哪几个**功能？11 个全替，还是只替其中几个（如搅拌、冰箱温度、点胶用量）？—— 需业务给范围。
- [ ] 设备侧上报的**实际报文格式**（字段、设备号、事件类型、时间戳、锡膏条码字段名）。现有代码一个字段都没解析。
- [ ] 方案 A 还是 B。
- [ ] 设备事件没有员工号 → 现有校验链第一关就过不了，规则怎么定（设备号代替工号？绑定班组？）。
- [ ] 4 小时规则、解冻状态机、FIFO、空瓶回收这些**是否要设备侧自动执行**，还是仍然人工扫码触发（这决定 API 需不需要复制规则，工作量差一个数量级）。
- [ ] `ApiAccessoryRefrigerator` / `ApiAccessoryGetUse` 这两张历史 API 表（3583 / 921 行，字段形态与 `Accessory*` 不同）现在还有没有人写、要不要合并口径 —— 未查引用。
- [ ] `AccessoryUpline.AccessoryLotSn` 是 `nchar(60)`，`AccessoryBarcodeScan` 是 `nvarchar(100)`，条码口径不统一，未逐一核。
- [ ] `PDA_SoldrUplineCheck` / `PDA_AccessoryUplineScan` / `PDA_AccessoryFeedingDoMethod` 的正文已落盘但**未读完**（上料/上线/空瓶回收的细节规则待补）。
- [ ] `SolderPasteBarcodeTest`（SPBT）走的 `Txn_TestA` 未读，判断它是否真是生产用还是遗留测试。
- [ ] `AYOR` 查询元 `MTD1000000O9` 的取数过程未拉，无法确认它查的是哪几张表。
- [ ] 库内 `OrDroidPlugin` 表**没有**这 11 个命令 → 说明 OrDroid 侧用另一套命令名映射到同一批 `MobileObject`，未查清。
