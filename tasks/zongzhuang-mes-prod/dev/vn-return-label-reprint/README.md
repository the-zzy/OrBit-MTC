# 越南退料制程条码开发（越南退料标签补印）

> 来源：OA 需求申请单 · 申请主题「越南退料制程条码开发」· 申请类型「新功能开发」· 系统「MES系统（深圳）」
> 状态：**已解决**（2026-10-19 结清）｜ 起始 2026-10-12 ｜ 完结 2026-10-19
> 原卡：`e:/work/15-Tasks/_archive/2026-10-12-vn-return-label-reprint/TASK.md`（交付实体仍在 `e:/work`，未搬）
> **口径（2026-11-23）**：任务业务上已完成。本卡以**库内实际存储过程与对象为准**，文档文字若与库内不一致，一律以库内为准。下方遗留项仅作历史记录，不再跟踪。

## 一句话

越南厂区退回的原材料实物与标签不一致，SAP 物料移动直接入库 ⇒ 良品出库没有条码用。已在 MES 建「越南退料标签补印」（PC 端，按采购单号补印）+「越南退料入库扫描」（PDA 端，扫一次才写库存表）两个功能。

## 业务背景

工厂端有大批量越南退回原材料，实物无标签，仓库经 PMC 与 SAP 顾问沟通，走 SAP 物料移动流程直接入库。现在这些良品要直接用于产线和其他仓库发料，但因是 SAP 直入，**出库时没有条码可用**。经财务同意由 MES 协助补印，首批物料已全部补印，后续还会有大批量，所以要固化成功能。

## OA 四项要求 → 落地情况

| # | 要求 | 落地 |
|---|---|---|
| 1 | MES 端补印功能，**以采购单号为基准**，填仓位/物料号/启动数量；供应商固定 AMTC 兆驰股份、工厂固定 1000；计量单位按料号自动获取 | PC 端静态事务 `VNReturnLot`（对象 `MTO1000001B2`）+ 补印过程 `Txn_VNReturnLot`。供应商/工厂**过程内硬编码**（`VendorId='VEN100000GWZ'`、`FactoryId='FAC10000000L'`），**不读界面传入值**；单位由 `POItem.PurchaseUOMId` 带出，缺省回退 `Product.UsageUOMId` |
| 2 | 增加入库扫描插件：补印完成后必须扫一次入库，条码才写进库存表 | PDA 移动事务 `VNReturnLotScan`（`MBO1000001AP`）+ 过程 `PDA_VNReturnLotScan` → `VNReturnLotMoveWWRM`（独立新写，**不复用**余料链路的 `PDA_ExcessStockStorageScan` / `STDRMLotSNMoveWWRMDoMethod`） |
| 3 | 防呆：只允许越南退回了的采购单号补印，其他采购单号无效，且要校验退回 PO 有效性 | 硬编码在过程内判据（供应商+工厂+PO 有效性），**不建配置表**（原 `01_VNReturnVendor_CreateTable.sql` 已作废并移除） |
| 4 | 流程参考 ESCO（现场余料清点）/ ESSS（现场余料入库） | PC 端界面照 ESCO 复制后按本需求改：去掉「重新打印标签」、只留「越南标签补印」；第一行补 `POName`；单网格拆成「物料明细」+「批号明细」两网格。PDA 端登记照 ESSS 复制，业务过程全新写 |

## 涉及环境

| 环境 | 库 / 主机 | 角色 | 状态 |
|---|---|---|---|
| 总装正式 | `OrBitXIZC` @ `172.16.8.31`（实例 `MTCS8030`） | 交付目标 | 全部批次已执行（`02`–`08` + 终态同步 `P01`–`P08`） |
| 总装测试 | `TV` @ `172.16.9.112`（实例 `MTCS112`） | 基准环境（终态定版来源） | 定版 |

> ⛔ 2026-10-13 用户明确范围：**只做总装正式**，其它库仅作背景对照，不作判据来源。

## 库内对象（2026-11-23 在总装正式复核，全部存在）

| 对象 | 名称 | 备注 |
|---|---|---|
| 表 | `dbo.VNReturnLot` | 22 列 / 4 索引 / 主键头 `VNRL`；前 17 列与 `ExcessStockSN` 同名同类型，另加 `POId`/`POItemId`/`POName`/`ItemSequence` 留痕采购单来源。当前 1 行样本 |
| 序列 | `dbo.VNReturnLot_PK` | 各环境独立推进，不移植 |
| 过程 | `dbo.Txn_VNReturnLot` | PC 补印主过程（`07` 件建；文件名 `07_VNReturnLotPrint_CreateProcedure.sql` 里的 `VNReturnLotPrint` 是**方法名**，不是过程名 —— 库里没有 `dbo.VNReturnLotPrint` 这个过程，别再找） |
| 过程 | `dbo.VNReturnLotMoveWWRM` | 写库存表 `WW_RMInventory` |
| 过程 | `dbo.PDA_VNReturnLotScan` | PDA 扫码入库 |
| 过程 | `dbo.VNReturnVendor_ViewList` / `dbo.VNReturnFactory_ViewList` | 固定单值列表（供应商/工厂） |
| 静态事务 | `MESTxnObject` `MTO1000001B2` | `VNReturnLot` 越南退料标签补印，19 字段 / 2 方法 |
| 插件 | `SysPlugIn` `SPI10000035B`（PC，`VNRT `）/ `SPI10000035C`（PDA，`VNRI `） | 同组同入口 |
| 参数 | `SPR100000458`（PC）/ `SPR100000459`（PDA） | |
| 移动事务 | `MobileObject` `MBO1000001AP` | `VNReturnLotScan` 越南退料入库扫描 |
| 菜单 | `SysMenu` 组 `SMG10000027X` 序 `03`（PC）/ `04`（PDA） | 组内共 4 项：`01` ESCO / `02` ESSS / `03` VNReturnLot / `04` VNReturnLotScan |
| 多语言 | `SysText` 7 键 | `VNReturnLot`/`VNReturnLotPrint`/`VNReturnItemList`/`VNReturnLotList`/`VNReturnLotScan`/`SPI10000035B`/`SPI10000035C` |

## 关键结论（改这个功能前先看）

- ⭐ **执行顺序有硬依赖**：`02 → 03 → 07 → 08 → 06 → 05 → 04`（`07` 先于 `08`，否则挂方法时报 Msg 2812；`06` 先于 `05`，否则一扫码报 Msg 2812；`03` 先于 `04`，两者同挂菜单组按序占位）。
- ⭐ **两库同名对象 ID 不同，ID 不可照抄**。总装正式 vs 测试：PC 事务 `MTO1000001B2` / `MTO1000001B1`；PDA 移动 `MBO1000001AP` / `MBO1000001AO`；插件 `SPI10000035B`/`SPI10000035C` vs `SPI10000035X`/`SPI10000035Y`；参数 `SPR100000458`/`SPR100000459` vs `SPR100000447`/`SPR100000448`；菜单行 `SMU100000661`/`SMU100000662` vs `SMU10000062R`/`SMU10000062S`。
- ⭐ **终态同步批顺序** `P01 → P02 → P04 → P05 → P03 → P07 → P06`（P08 后续单独执行：2026-10-16 18:27）。
- ⭐ **防呆定案 = 过程内硬编码，不建配置表**；供应商/工厂不读界面传入值。
- ⭐ **条码号段不用另开**：计数器 `SNCounter` 按 `OwnerId`（供应商）分行，本厂得 `RTEMTC1T…`、余料厂得 `RTAMTC0T…`，天然隔离不撞号。
- ⭐ **不复用、不调用余料链路的任何过程**，也不改共享的 `STDRMLotSNMoveWWRMDoMethod`。代价：库存写入逻辑有两份，需同步维护。
- ⭐ **SysText 建行铁律**：`TextControl` 必须写 `N''`，不能留 `NULL`。平台按 `(TextOwner, TextModule, TextControl)` 三元组判重，`NULL ≠ ''` ⇒ 会补建空壳行，界面回退显示英文键名。收尾顺序**不可颠倒**：① 空壳行填译文 → ② 遗留 `NULL` 改 `''` → ③ 删空壳行（只删不改会再长出来）。`09b`（一件到底）**不要执行**，实际已拆成 `09a` + 人工直删 + `09c`。
- ⭐ **过程注释块必须放第一个 `SET` 之前**；夹在 `SET … GO` 与 `ALTER` 之间会被写进 `definition` 成垃圾横幅。
- ⭐ 补印网格判据 = **列名序列一致**（所有返回网格的 `SELECT` 均 9 列同序），不用「网格段出现 2 次」。
- ⚠️ `WW_RMInventory` 是核心大表，对账查询必须带 `WHERE LotSN = …` 或 `TOP`，禁全表拉取。

## 历史遗留（不再跟踪）

1. **界面联调与四方数据对账**：PC 序 03 补印下拉各 1 行、网格含中文「未启动数」列头；PDA 序 04 扫码入库；对账 `VNReturnLot` / `POItem.ItemStartQty` / `POItem.ItemQtyReceived` / `WW_RMInventory`。
2. **PDA 端是否显示采购单号**（未拍板）：PDA 界面照抄 ESSS 只有 7 个字段，作业员扫码时看不到是哪张退货单。要显示需给 `MobileObjectParameter` 加 `POName` + 改过程回显列 ⇒ 界面要重出一份 `04`。
3. **菜单是否要多入口**（未拍板）：本批 PC/PDA 只挂 `SMG10000027X` 一个组（ESCO/ESSS 同组），ESSS 实际挂了 6 个组。
4. **是否推 SAP 过账**（未定）：倾向不推，SAP 侧很可能已有凭证，推了是重复记账。

## 交付物实体位置（未搬入本仓库）

| 内容 | 路径 |
|---|---|
| 权威任务卡 + 需求原件 | `e:/work/15-Tasks/_archive/2026-10-12-vn-return-label-reprint/` |
| 施工单 + 脚本（`00`/`02`–`09c`/`P00`–`P08`） | `e:/work/10-Projects/szmtc-tv-prod/deliverables/` |
| 测试侧交付件（`TV*`） | `e:/work/10-Projects/szmtc-tv-test/deliverables/` |
| 执行日志 | `e:/work/10-Projects/szmtc-tv-prod/support/_exec-log/` |
| 参考蓝本 ESCO/ESSS | `e:/work/10-Projects/szmtc-tv-prod/docs/functions/esco-esss-excessstock.md`、`sp/dbo/Txn_ExcessStockCount.sql`、`PDA_ExcessStockStorageScan.sql` |

> 交付实体留在 `e:/work`（体量大、含受控写通道），本目录只做摘要与指针。

## 后续改动怎么落

- 本仓库对总装正式**只有只读通道**（`zongzhuang-mes-prod` MCP 只暴露 `query`/`procedure`）。写库走 `scripts/proc_sql.ps1 -Env zongzhuang-mes-prod -Action get|put -File <路径> [-DryRun]` 或 `scripts/proc_tool.py`。
- 改过程前先 `procedure` 拉正文比对；`ALTER` 后回查 `DATALENGTH(sys.sql_modules.definition)/2` 字符数与原单期望值（注意：期望值系统性多减 1，`ALTER` 对象规范化显示为 `CREATE`，不存在少 1 字符）。
- 正式库写授权按批授予，不沿用；执行前确认连的是 `172.16.8.31`（不是基板 `192.168.0.21`、不是 TV 测试 `172.16.9.112`）。
