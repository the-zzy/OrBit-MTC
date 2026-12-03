# 需求5 最终方案 —— 改动清单（2026-12-03 用户口径）

> 库：基板 MES **正式** `jiban-mes-prod`
> **不新建主数据表**，全部在现成对象上改。

## 一、数据模型（用户口径）

```
PROD2 半成品/产品 ──Product.ToolGroupid──► TOGUP 工具类别组（一个组合）
                                                 └─ 子页签 ToolGroupItem：ToolTypeid + 【NeedQty 数量】← 本次补这一列
TOM 工具管理（所有工具台账）──按 ToolTypeId 汇总──► 现有可用数 → 验证够不够
```

- **组合**：TOGUP 的一个工具类别组（如「夹具1组 TV电源板(套模/高压工装/测试工装)」）
- **组合构成**：组内每种工装类型需要几个 → 存在 `ToolGroupItem.NeedQty`（**新增列**）
- **产品用哪套组合**：`Product.ToolGroupid`（**物理列已有、界面没有字段，要加**）
- **现有套数**：TOM 的 `ToolManage`，`ToolStatus='1'` 的 `qty` 按 `ToolTypeId` 汇总

## 二、改动清单（5 项）

### 改动 1：`ToolGroupItem` 加数量列 + 界面字段 ✅ 已上线（2026-12-03）

> 脚本：`ToolGroupItem_NeedQty.sql`；回滚：`ToolGroupItemSaveData.rollback.sql` / `ToolGroupItemMainView.rollback.sql` / `ToolGroupItemTreeView.rollback.sql`
> 上线验证：`NeedQty` 列 int NOT NULL 存在；元数据字段 `MFG1000002M2.NeedQty` 已加且 `IsHidden=0`；三个过程 `OBJECT_DEFINITION` 均含 `NeedQty`；存量 31 行全部 `NeedQty=1`。
> ⚠️ 客户端要**重新登入**才能看到新的「数量」列。



| 位置 | 动作 |
|---|---|
| 物理表 `ToolGroupItem` | `ALTER TABLE ADD [NeedQty] INT NOT NULL DEFAULT 0`（现有列：`ToolGroupItemID` varchar(12) / `ToolGroupId` varchar(12) / `ToolTypeid` varchar(12) / `CreateDate`） |
| 元数据 `MTD10000026O`（`ToolGroupItem`，父 `ToolGroup`）字段组 `ToolGroupItem Default Group` | 加字段 `NeedQty`（显示、不隐藏、不只读、不必填、默认值 1） |
| 过程 `ToolGroupItemSaveData`（现 3487 字符） | **必须加 `NeedQty` 参数并写入**，否则保存时丢列 |
| 过程 `ToolGroupItemMainView`（现 880 字符） | **必须 SELECT 出 `NeedQty`**，否则界面不显示 |
| 过程 `ToolGroupItemTreeView`（1583）/ `ToolGroupItemDeleteData`（1464） | 一般不用改（TreeView 只取树列）；DeleteData 按列名删，不用改 |

⚠️ 改过程按项目规矩：先 `get` 备份到本目录 → 改脚本 → `put -DryRun` → `put` → 查 `OBJECT_DEFINITION` 确认。

### 改动 2：`Product`（PROD2）界面加「工具类别」字段

| 位置 | 动作 |
|---|---|
| 物理表 `Product.ToolGroupid` | **已存在且有索引 `IDX_Product_toolgroup`**，不用动 |
| 元数据 `MTD10000007C`（`Product`，插件 `PROD`/`PROD2`） | 加两个字段：`ToolGroupId`（隐藏）+ `ToolGroupName`（显示，值列表 = 工具类别组 ViewList） |
| 过程 `ProductSaveData` / `ProductMainView` | 视现有实现决定是否要加这两个字段的读写（`Product` 过程很大，改动要谨慎） |

⚠️ `Product` 元对象现有 67 个字段，分组有：Product Default group / Product Workflow Group / Product PCBA Feature Group / Product FG Feature Group / Product Standard Group。新字段放 **Product Default group**。

### 改动 3：核对过程改口径（`ToolingPrepCheckDoMethod.sql` 已落盘，要重写）

```
需求套数(工具类型) = Σ over 当天计划的(品号 × 线体)组合 [ 该品号挂的组 → 组内该类型的 NeedQty ]
现有可用(工具类型) = SUM(ToolManage.qty) WHERE ToolStatus='1' AND ToolTypeId=X
缺口 = 需求 − 可用
```

- 计划源：`DIPPlan`（Excel 导入，已出 `ToolingPlanImportDoMethod.sql`）
- 类型映射：`ToolGroupItem.ToolTypeid`（**varchar(12)**）↔ `ToolManage.ToolTypeId`（**char(12)**）→ join 要显式 `CAST` 到同一类型，别让索引失效
- 「差在哪」：输出到品号级明细 + 未挂组合的品号（`Product.ToolGroupid` 为空）

### 改动 4：作废新建表

`ProductToolingRequirement_MTable.sql` **作废，不执行**（组合数量挂在 `ToolGroupItem`，不需要品号级需求表）。文件保留作历史记录。

### 改动 5：静态事务页 `ToolingPrepCheck`（不变）

- `SelectFile`：选 Excel → 解析正表 → 写 `FileUrl`/`XmlData`/`LineCount`
- `ImportPlan`：调 `ToolingPlanImportDoMethod` 落库 → 调 `ToolingPrepCheckDoMethod` → 按 `RowType` 拆两个网格
- 主网格：按工具类型汇总（是否满足、差多少）；副网格：品号级明细 + 未挂组合标记
- 实现参照：基板库既有的 4 个 Excel 导入型静态事务对象（`Import SMTTool` 等），网格 `ControlLine=13`，方法 `SQLDoTxn` 留空（逻辑在客户端脚本）

## 三、口径遗留（一句话确认即可）

`ToolGroupItem.NeedQty` 的语义 = **「一个产品用这套组合时，这类工装需要几套」**。所以 5 个品号都挂「夹具1组」且组内套模=1 → 需求套模 = 5（每品号×线体组合一套）。
如果你的意思是「这个组不管多少产品共用，总共就备 N 套」，那需求算法要改成直接取组内数量、不乘品号数 —— 说一声我改。

## 四、还缺的东西

| 项 | 状态 |
|---|---|
| `ToolGroupItemSaveData` / `MainView` / `TreeView` 定义 | ✅ 已读、已改、已上线（改动 1） |
| 工装类型值列表 `ToolingToolType_ViewList` | ✅ 已写已上线（取值范围自动跟随 `ToolManage` 在用类型） |
| 工装类型清单（11 个 + 中文名 + 可用量） | ✅ 已取，见 [tool-type-list.md](tool-type-list.md) |
| 「产品挂组合」链路验证 | ✅ 已通：`Product.ToolGroupid` 有 36 个产品挂了组合，组内 `NeedQty` 合计 3（每类 1 个） |
| `ToolingPrepCheckDoMethod.sql` 按新口径重写 | ✅ 已重写落盘（**未上线**） |
| `Product` 的 `SaveData`/`MainView` 现有定义 | ❌ 未读（改动 2 要照着现有写法加 `ToolGroupId`/`ToolGroupName` 字段） |
| 工具类别组的值列表过程（给 `ToolGroupName` 用） | ❌ 未写（`ToolGroup` 的 ViewList 过程名待查） |
| `ObjectScript.cs`（客户端脚本）、静态事务页 SQL | ❌ 未写 |
| `DIPPlan` 表 + `ToolingPlanImportDoMethod` 上线 | ❌ 未上线（脚本已写好） |

## 六、遗留的数据补录工作量（非程序问题）

链路通了，但**Excel 里的 424 个品号一个都没挂组合**（库里只有 36 个产品挂了组，且全是老机型，不在 Excel 计划里）→ 核对时 100% 落 `MISS` 行，需求侧算不出任何数字。详见 [excel-tooling-coverage.md](excel-tooling-coverage.md)。
而且 **PROD2 界面上现在根本挂不了组合**（`Product` 元对象 67 个字段里没有 `ToolGroupid`），所以**改动 2 从「可选」变成「必做」**。
补救顺序：① 做改动 2（PROD2 界面能挂组合）→ ② 补录 424 个品号的组合挂载（映射规则由工艺/工程给）→ ③ 按需要调整各组合的 `NeedQty`（TOGUP 页面）→ ④ 导入 Excel 核对。

另外「高压工装可用仅 7 套、分板工装 0 套、初测工装 0 套」—— 这三类只要有需求就必然报缺口，是真实的缺料信号，不是程序错。

## 五、执行授权

正式库未写入任何内容。改动 1、2 涉及 **ALTER 表 + 改既有过程 + 改元数据字段组**，属于线上对象改动，执行前需要你明确授权，并先备份（`get` 存 `*.rollback.sql`）。
