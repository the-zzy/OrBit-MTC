# 维护界面落点分析 —— 「品号下维护每种工装需要几套」

> 基板正式库 `jiban-mes-prod` 实测，2026-12-03。来源：用户「好像是产品下的子页签可以维护，但是缺少数量」。

## 一、结论先说

**`Product` 名下没有工装子页签**。`Product`（`MTD10000007C`）只有 5 个子页签，全部与工装无关：

| 子页签 | 用途 |
|---|---|
| `Product_CollectSetting` | 采集项设置 |
| `Product_TestRule` | 测试规则 |
| `Product_LGORT` | LGORT（订单类型） |
| `ProductInv_LGORT` | 逆变 LGORT |
| `ProductAPSPara` | APS 参数 |

所以「产品下的子页签」要么指别的对象，要么指「工具管理」页面下的产品页签。

## 二、四个候选对象逐个核实

| 对象 | 父页签 | 元数据 ID | 现有字段 | 数量 | 能不能用 |
|---|---|---|---|---|---|
| **`Tool_Product`** | `ToolManage`（工具管理） | `MTD1000000UK` | `Productid` / `Productname` / `toolManageid` / **`Useqty`** | 有 | ❌ 粒度是**工具实例**×产品。40352 行里 96% 的 `toolManageid` 已失效（指向重编号前的历史工具）；`Useqty` 历史值只有 1 或 40，语义是「用几次」不是「要几套」 |
| **`ToolManageItem`** | `ToolManage` | `MTD1000000Q2` | `productId` / `ProductName` | **无** | ⚠️ 「工具共用品号」= 一个工具多个品号共用的**关系**，不是「品号要几套工装」。95348 行有效但绑的全是 `303*`/`KGZ*` 老机型，在产 5xx 族命中 0 |
| **`TVToolList`** | 无（独立对象） | `MTD1000001S9` | `ProductId` / `ProductName` / `ProductDescription` / `ToolType` / `ToolStatus` | **无** | ❌ `ToolType` 值列表 `TVToolListToolType_ViewList` 只返回「钢网」「刀模」——是 SMT 刀具类，不是 DIP 套模/高压/测试工装。物理表 `TVToolList` 无主键，也无数量列 |
| **`Workcenter_ToolNeedQty`** | `Workcenter` | `MTD1000002AH` | `WorkcenterId` / `ToolTypeId` / **`NeedQty`** | 有 | ⚠️ 有数量，但是**线体维度**，与「按机型维护」口径不符；且只有 3 条 DIP 配置（D01/2B8=60、D01/2B9=9、D04/2B8=70），其余 38 条是 SMT Feeder 类 |

## 三、推荐做法

### 方案 A（推荐）：在 `Product` 下新建子页签 `Product_ToolingRequirement`

标准元对象（`SysPlugIn` + `SysMetadata` + `SysMetadataFieldGroup` + `SysMetadataField` + SaveData/DeleteData 过程），父对象 `Product`（`MTD10000007C`），落到物理表 `ProductToolingRequirement`（已出 MTable 脚本）。

字段：

| 界面字段 | 物理列 | 说明 |
|---|---|---|
| 品号 | `ProductId` | 隐藏，由父对象带出 |
| 机型 | `ModelName` | 只读，冗余便于查 |
| 工装类型 | `ToolTypeId` | 值列表（新写 `ToolingToolType_ViewList`，查 `dbo.UserCode` 的 `URC100000%`，中文名在 `UserCodeName`） |
| 工具类别 | `ToolGroupId` | 可空，关联 `ToolGroup` |
| **数量（套）** | `NeedQty` | **这就是「缺少数量」要补的那一列**，缺省 1 |
| 安全库存 | `SafetyQty` | 一期默认 0，不启用 |

优点：口径直白（品号 × 工装类型 × 套数）、正是需求措施 1「按机型方案分类设置所需工装夹具的类型及数量」、数据直接被 `ToolingPrepCheckDoMethod` 读、以后各类工装数量不同也能分别填。

### 方案 B：给 `ToolManageItem` 加数量列

在既有子页签上加 `NeedQty`。省一个对象，但：
- 语义拧巴（共用关系 vs 需求数量）；
- 存量 95348 行绑老机型，新数据要从零录；
- 现有「工具共用品号」的业务逻辑会被新列干扰。

**不推荐。**

### 方案 C：给 `Tool_Product` 加数量列

最省事（已有 `Useqty`），但它挂在**工具实例**上，一个品号要几套得跨多个工具实例汇总，且 96% 工具 ID 已失效。**不推荐。**

## 三点五、插件层映射（2026-12-03 补查）

前面查的是**元对象**层。落到插件命令（`SysPlugIn`，全是 `Plugin Standard.dll` 的标准元 + 两个别的）：

| 插件命令 | 插件名 | 挂的元对象 | 类型 | 与工装的关系 |
|---|---|---|---|---|
| `PROD` | 产品 | `Product`（`MTD10000007C`） | 标准元 | 5 个子页签（采集设置/测试规则/LGORT/逆变 LGORT/APS 参数）**全与工装无关** |
| `PROD2` | 半成品 | `Product` | 标准元 | 同上 |
| `PRML` | 产品机型 | `ProductModel`（`MTD1000000KU`） | 标准元 | 子页签 `Model_Product`（机型↔产品）、`Model_TestRule`、`Model_CollectSetting`，**都不是工装** |
| `TOM` | **工具管理** | `ToolManage`（`MTD1000000J3`） | 标准元 | 子页签：`Tool_Product`（有 `Useqty`）、`ToolManageItem`（**无数量**）、`ToolLendRecord`、`ToolMaintainRecord`、`ToolSpecialSetting` |
| `TOGUP` | 工具类别 | `ToolGroup`（`MTD10000026N`） | 标准元 | 子页签 `ToolGroupItem`（类别↔类型，多对多） |
| `TVTLM` | TV耗材管理 | `TVToolList`（`MTD1000001S9`） | 标准元 | `TVToolList`（品号+钢网/刀模，**无数量**），子页签 `TVToolListItem`（序列号级） |
| `TRAC` | 机型推车容纳配置 | `TrailerCapacity`（`MTD1000002C2`） | 标准元 | 字段只有 `ProductName` + **`MaxCapacity`** —— 形态上是「品号 + 数量」，但对象是推车容纳，不是工装 |
| `TOT` | 周转工具 | `TurnoverTool` | 标准元 | 子页签 `TurnoverToolItem`（批号/品号级，无数量） |
| `TLABC` | **工装板采集** | 未定位到 `MESTxnObject` 对象名 | **静态事务**（`PluginMESStaticTxn.dll`） | 插件参数 `[MESTXN:工装板采集][NoToolBar][N]`，对象名需反查；**最可能的目标，待查** |
| `TSL` | 工具存放位置 | `ToolStorageLocation` | 移动事务（`PluginMESMobile.dll`） | PDA 侧存放位置 |

> 需求卡里记的「**机型工装定义**」那个附件界面，库里确实**没有**对应的现行标准表（2026-11-23 体检结论），所以那不是现成页签，是要新建的。

## 四、要你一句话确认

1. 你在 MES 里看到的那个「能维护工装、就是没有数量」的页面，**是哪个插件命令 / 哪个对象名**？
   - 如果是 `ToolManage` 页面下的「产品」页签（= `Tool_Product`）→ 走方案 C 或 A；
   - 如果是独立对象 `TVToolList`（TV钢网刀模品号表）→ 需要另外讨论，因为它的工具类型只有钢网/刀模；
   - 如果确实没有这样的页面 → 走方案 A，新建 `Product_ToolingRequirement` 子页签。
2. 数量列默认给 **1 套**（你上轮的口径），允许改，确认？

## 五、连带要定的

| 项 | 状态 |
|---|---|
| 工装类型值列表 `ToolingToolType_ViewList` | 待写。数据源 `dbo.UserCode`（`UserCodeId` LIKE 'URC100000%'，`UserCodeName` = 中文名），既有 `SMTToolType_ViewList` 只放了两个类型，要另写一个覆盖全部工装类型。`URC100000%` 的完整清单本轮未取（查询被中断） |
| 物理表 | `ProductToolingRequirement_MTable.sql` 已写好，未在库上执行 |
| 核对过程 | `ToolingPrepCheckDoMethod.sql` 已写好，未在库上执行；它读的正是 `ProductToolingRequirement.NeedQty` |
