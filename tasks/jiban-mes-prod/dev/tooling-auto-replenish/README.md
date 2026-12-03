# 需求5：套模、工装数量自动补充及申请 —— 交付说明

> 库：基板 MES **正式** `jiban-mes-prod`（172.16.9.111 / OrBitXIZC）
> 形态：**静态事务对象**（`MESTxnObject` / `PluginMESStaticTxn.dll`）
> 本文件是本批交付的入口。已落盘的文件、口径、部署步骤、未完成项全在这里。

---

## 一、需求与口径（已与用户确认）

| 项 | 口径 |
|---|---|
| 场景 | 对应机型的套模、工装夹具没有或数量不能满足生产时，核对出来并推给工程 |
| 需求套数来源 | **人工维护**：品号 → 每种工装需要几套（当前统一 1 套），存在 `ProductToolingRequirement` |
| 计划来源 | PMC 的「DIP-2车间生产计划表」Excel，客户端解析后落 `DIPPlan` |
| 核对范围 | 选定日期当天，Excel 计划里出现的品号 |
| 现有可用 | `ToolManage` 里 `ToolStatus='1'` 的 `qty` 之和，按**工具类型**聚合 |
| 输出 | 网格显示：是否满足、差多少、差在哪个品号、当天有没有品号漏维护 |
| 触发 | 用户在页面上「选 Excel → 导入 → 看结果」 |

**已知的口径边界（写进报表说明里）**：工装台账 `ToolManage` 不按 DIP 线体细分（52% 挂「基板工程部 101020404」、28% 无归属、D01 仅 557 条且全报废），所以「现有可用」是**全厂池化数量**，缺口是总量口径，不是逐线体隔离。

---

## 二、本批已落盘的文件

| 文件 | 内容 | 状态 |
|---|---|---|
| `ProductToolingRequirement_MTable.sql` | 机型工装需求主数据表（品号×工装类型×套数） | ✅ 写完，**未在库上执行** |
| `DIPPlan_MTable.sql` | DIP 生产计划表（Excel 导入落库） | ✅ 写完，**未在库上执行** |
| `ToolingPlanImportDoMethod.sql` | 导入过程：XML → `DIPPlan`（按 `BatchNo` 幂等覆盖） | ✅ 写完，**未在库上执行** |
| `ToolingPrepCheckDoMethod.sql` | 核对过程：当天工装准备情况，单结果集 + `RowType` 分三类行 | ✅ 写完，**未在库上执行** |
| `table-design.md` | 表设计说明（列清单、索引） | ✅ |
| `tooling-qty-rule.md` | 套数口径 A/B/C/D 的实测对比（A=66 / B=119 / C=148 / D=145） | ✅ |
| `excel-structure.md` | PMC Excel 实际结构（3 个 sheet、列位、日期矩阵） | ✅ |
| `status-2026-12-03.md` | 本轮复核结论 + 待拍板清单 | ✅ |
| `tools/pilot_models.py` | 取未来窗口 DIP 机型清单 | 脚本已修好，**输出未验证** |
| `tools/xlsx_sheets.py` | 解析任意 xlsx 的 sheet 名与表头 | ✅ 已跑过 |
| `tools/dump_txn_object.py` | 把静态事务对象的 ObjectScript 落盘 | ✅ 已跑过 |

---

## 三、导入机制（照抄基板库既有对象 `Import SMTTool`，已核实）

基板正式库已有 4 个同类 Excel 导入型静态事务对象：`Import SMTTool` / `Import SMTCapacity` / `Import SMTMount` / `XMBOMImport`。机制如下：

```
客户端 ObjectScript（C#）
  1. OpenFileDialog 选文件 → Scripter.SetParameterValue("FileUrl", 路径)
  2. 读 Excel（Interop 按行列读，正表需要精确按行号取，见第四节）
  3. 组 DataTable（列名固定）→ DataSet.GetXml() → Scripter.SetParameterValue("XMLData", xml)
  4. 拼 EXEC 串 → Scripter.GetSqlDataSet(sql) 执行
     ⚠️ xml 里含单引号必须转义成 ''，否则拼出来的 SQL 语法错
服务端过程
  5. CAST(@XMlData AS XML) → 解析 <NewDataSet><Table1>...</Table1></NewDataSet> → 落库
  6. 客户端把过程返回的结果集 SetParameterDataSet(网格参数名, ds) 填进网格
```

已核实的既有对象参数/方法取值（照抄用）：

| 项 | 值 |
|---|---|
| 网格 `ControlLine` | `13`（`Import SMTTool` 的 `DataGrid` 用的就是 13，不是 10） |
| 隐藏中转参数 | `XmlData`（`IsHidden=1`、`IsReadOnly=1`） |
| 方法 `SQLDoTxn` | 既有导入对象全为空（逻辑在客户端脚本，方法只是把手） |
| 客户端执行 SQL | `Scripter.GetSqlDataSet(str)`，可 `Scripter.OrBitUserId` / `Scripter.ResourceId` |

---

## 四、静态事务对象设计（待实施，参数/方法取值已定）

**对象名**：`ToolingPrepCheck`（中文名：工装准备情况核对）
**插件命令**：待定（须全库未占用，char(5) 大写；参照既有 4 位短码风格）
**`MESTxnObjectType`** = `50`，`ColumnCount/FieldWidth/FieldSpace` = `4 / 200 / 20`

### 参数行（`MESTxnObjectParameter`，33 列写全，无 NULL）

| 参数名 | DataType | IsGrid | 说明 |
|---|---|---|---|
| `FileUrl` | C | 0 | Excel 路径（只读，选文件后回填） |
| `PlanDate` | D | 0 | 计划日期，默认今天 |
| `LineCount` | C | 0 | 解析到的行数（只读） |
| `XmlData` | C | 0 | **隐藏**，Excel 解析结果 XML |
| `ToolingPrepGrid` | C | 1 | 主网格：按工具类型汇总（是否满足/差多少） |
| `ToolingDiffGrid` | C | 1 | 副网格：品号级明细 + 漏维护标记 |

网格 `ControlLine` = `13`；输入框 `ControlLine` = `0`（参照 `Import SMTTool`）。

### 方法行（`MESTxnObjectMethod`，27 列写全）

| 方法名 | 可见 | 动作 |
|---|---|---|
| `SelectFile` | 是 | 选 Excel → 解析正表 → 写 `FileUrl`/`XmlData`/`LineCount` |
| `ImportPlan` | 是 | 调 `ToolingPlanImportDoMethod` 落库 → 调 `ToolingPrepCheckDoMethod` → 拆 `RowType` 填两个网格 |

### Excel 解析要点（正表）

- 工作表名 `正表`（第 1 个 sheet）
- 第 1~2 行：标题，`Z2` = `制表日期：2026-11-09` → **导入批次号 `BatchNo` 取这个值**
- 第 3 行：日期序列号，从 **Z 列（26 列）** 开始 → `DateTime.FromOADate(value)`
- 第 5 行：列头；**数据从第 6 行起**
- 固定列位：`E=品号`、`F=线别`、`G=工单号`、`J=机型`
- 每个日期列有量 → 生成一行：`PlanDate / WorkcenterName / MOName / ProductName / ModelName / PlanQty`
- 用 Interop 按行列读（`sheet.Cells[r,c].Value2`），**不要用 OleDb**，正表标题多行、日期横向，OleDb 按位置读会错行

### 结果集拆分（客户端）

`ToolingPrepCheckDoMethod` 返回单个结果集，`RowType` 区分：

| RowType | 去哪个网格 |
|---|---|
| `SUM` | `ToolingPrepGrid` |
| `DETAIL` / `MISS` | `ToolingDiffGrid` |

---

## 五、部署步骤（正式库，等你点头再执行）

```bash
# 1) 解析校验（不执行）
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/validate_sql_parse.ps1 -SqlFile <脚本> -EnvName jiban-mes-prod

# 2) 建表 + 登记元对象（两张 MTable 脚本已含 SysObjectSaveData 之外的部分，
#    元对象登记需单独执行，见 dev-create-table Step 6）
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env jiban-mes-prod -Action put -File <脚本> -DryRun
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env jiban-mes-prod -Action put -File <脚本>

# 3) 存储过程：先 get 备份 → put -DryRun → put → 查 OBJECT_DEFINITION 确认
```

⚠️ 正式库建表、登记元对象、发存储过程前需要你明确授权。

---

## 六、未完成 / 待确认清单

### 未写完的交付物
1. **`ObjectScript.cs`（客户端脚本）** —— 未写。要点已在第四节（选文件、Interop 读正表、生成 XML、转义单引号、调两个过程、拆 `RowType` 填网格）。
2. **静态事务页 SQL**（参数行 + 方法行 + `SysText` 文案 + 回退脚本）—— 未写，取值已定（第四节）。
3. **`ToolingToolType_ViewList` 值列表过程** —— 未写。用途：维护「品号下每种工装」时选工具类型。已知工具类型中文名在 `dbo.UserCode`（`UserCodeId` = `URC1000000O9` 这类，`UserCodeName` = 中文名），既有 `SMTToolType_ViewList` 就是查 `UserCode` 的例子，但它只放了两个类型，需另写一个覆盖全部工装类型的。
4. **「品号工装需求」维护界面** —— 未做。形态待定：标准元对象（MES 原生 CRUD）或静态事务页带增删改按钮。
5. **工装补充申请单**（表 + 标准元对象）—— **本期不做**（用户 2026-12-03 确认）。
6. **企微推送**（`API_SendWXGroupImage` / `API_SendWXGroupMsg`）—— **本期不做**（用户 2026-12-03 确认）。

### 待你确认的
1. **插件命令**（5 位大写，全库唯一）与对象名是否用 `ToolingPrepCheck`。
2. **维护界面形态**：标准元对象 还是 静态事务页。
3. **工装类型清单范围**：哪些 `UserCode` 算「工装类型」（`URC100000%` 全部，还是只 `ToolManage` 里实际在用的 11 个）。
4. **正式库执行授权**：建表、元对象登记、存储过程是否现在发。
5. **PMC Excel 的制表日期** 是否固定可作 `BatchNo`（重复导入同一批次会覆盖）。
6. ~~**申请单与企微**是否本期一起做~~ → **本期都不做**（2026-12-03 用户确认）。
7. **维护界面落点** —— 见 [maintain-ui-options.md](maintain-ui-options.md)：`Product` 名下没有工装子页签，推荐在 `Product` 下新建子页签 `Product_ToolingRequirement`（品号 × 工装类型 × **数量**）。需要你确认页面上那个「能维护工装但没数量」的是哪个对象。

### 没查完的
1. `UserCode` 里全部 `URC100000%` 的清单（工装类型中文名，用于 ViewList 与网格显示）—— 查询被中断，未取。
2. `Product.prdname` 上是否有索引（`DIPPlan` 导入时按 prdname 关联 `Product`，88 万行；无索引则每次导入一次全表扫描）。
3. `ToolManage.ToolStatus` / `DeleteFlag` 上是否有索引（核对过程按 `ToolStatus='1'` 聚合，6 万行）。
4. `Import SMTTool` 对象脚本全文（已落盘 `var/txn_Import_SMTTool.txt`，未逐行读完，只取了关键段）。
