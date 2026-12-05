---
name: dev-report-metadata
description: >-
  开发 MES 查询元对象（报表）：新建 SysPlugIn / SysMetadata / SysMetadataFieldGroup /
  SysMetadataQuery / SysMetadataMethod，配取数过程，按用户组挂菜单或 PC 端页签。
  用户要「做报表」「加查询界面」「加元字段组」「报表按钮」「把报表挂到某个组」时用。
---

# 开发查询元对象（报表）

查询元对象 = `Plugin Query.dll` 插件驱动的**只读报表界面**。网格列由**取数过程的结果集**决定，
查询条件由 `SysMetadataQuery` 决定，两者分开。

> 只查不改 → 读 `mes-meta-query`。
> 改已有元对象 / 改过程 → 先读本技能 + `stored-procedure-rules`。
> 标准元（列表 + 保存，`Plugin Standard.dll`，字段在 `SysMetadataField`）→ `dev-standard-metadata`。本技能的插入列名可以借，`IsFullReadOnly=1` 和 `SOB1000000TO` 不能借。
> PDA → `dev-mobile-txn`。PC 采集页 → `dev-static-txn`。

## 参照对象

**`MTD1000001SV` / `SMTCheck`**（基板 MES，插件命令 `SMTS `）是最小样板：一个页签 + 2 个查询条件 + 1 个按钮。
拿不准就照它抄字段，**不要凭印象填列名**：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/query_meta.ps1 `
  -Env jiban-mes-prod -Action query -Key SMTCheck
```

多页签样板：`MTD1000000RF` / `QualityReportQuery`（6 个元字段组，同组可挂多个按钮）。

## 五张表各管什么

| 表 | 一句话 | 关键列 |
|---|---|---|
| `SysPlugIn` | 插件（入口） | `PluginId` `PluginCommand`(char5,带尾空格) `PluginName` `PluginType`='1' `PluginFileName`='Plugin Query.dll' `MetadataId` `SOPId`/`WorkflowId`(12 空格) |
| `SysMetadata` | 元对象（报表本体） | `MetadataId` `MetadataName` `ObjectId` `IsTreeViewStyle`=1 `IsFullReadOnly`=1 `TreeWidth`=120 `TreeColumnCount`=1 |
| `SysMetadataFieldGroup` | **页签** | `MetadataFieldGroupId` `MetadataId` `FieldGroupSequence` `FieldGroupName` `FieldGroupHeight`=500 `ColumnCount`=1 `FieldWidth`=200 `FieldSpace`=20 |
| `SysMetadataQuery` | **查询条件**（不是网格列） | `MetadataQueryId` `MetadataFieldGroupId` `FieldName` `DataType`('C'/'D'/'I'/'N') `FieldSequence` `IsValueListUsage` `ValueList` |
| `SysMetadataMethod` | **按钮** | `MetadataMethodId` `MetadataFieldGroupId` `MethodSequence` `MethodName` `SQLDoMethod` `MainViewParameter` `IsAcceptMainViewAsParameter`=1 `IsPreview`=1 |

**`ObjectId` 填什么**：多数查询元用公共查询对象 `SOB1000000TO`（`_MyQuery`），也有指向具体业务表的
（如 SMTCheck → `SOB1000000UN` = `SMTMount`）。**新报表一律用 `SOB1000000TO`**，不要为此新建 `SysObject`。

## 三条对齐关系（错了界面就不对）

1. **`MainViewParameter` = 该页签所有查询条件的 `FieldName`，逗号分隔，顺序一致**。
   这些名字会**按名传给取数过程的过程参数** —— 名字对不上就传不进去。
2. **取数过程的结果集 = 网格列**（列名即表头，顺序即列序）。
   `SysMetadataQuery` 里**没有**网格列的定义，别把两件事混了。
3. **一个页签可以有多个按钮**，各自一个 `SQLDoMethod`；点哪个按钮就跑哪个过程，网格被替换。

## 取数过程（DoMethod）怎么写

照 `SMTCheckQueryDoMethod` 抄头部，**12 个固定接口参数必须原样带上**：

```sql
@I_Sender NVARCHAR(200) = '' , @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,
@I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , @I_LanguageId CHAR(1) = '1' ,
@I_PlugInCommand VARCHAR(5) = '' , @I_OrBitUserId CHAR(12) = '' ,
@I_OrBitUserName NVARCHAR(100) = '' , @I_ResourceId CHAR(12) = '' ,
@I_ResourceName NVARCHAR(100) = '' , @I_PKid CHAR(12) = '' ,
@I_ParentPKId CHAR(12) = '' , @I_Parameter NVARCHAR(100) = ''
```

后面接业务参数，**名字必须和 `MainViewParameter` 一致**。

- 返回：`RETURN 0` + `SET @I_ReturnMessage = N'ServerMessage:获取数据成功!'`；失败 `RETURN -1` + 具体原因。
- 过程规则见 `stored-procedure-rules`（TRY/CATCH、禁显式事务、**8.1 变量不置空 / 8.2 SUM 空集 / 8.3 游标 / 8.4 保留字别名** 四条陷阱最容易踩）。
- 只读取数过程**不要**自己判"当前是生产服务器还是报表服务器"，那是平台的事。

## ID 必须按目标库实时算

各表计数器正式库 ≠ 测试库，**硬编码会撞到别人的对象**（`MBO10000018X` 在正式库 = 老化柜负载维保）。
做法：模板里写占位符 `{{MTD_ID}}` / `{{SMQ_ID1}}`，用脚本连目标库取"该表该前缀现值最大 base36 +1"再替换。

可复用 `tasks/jiban-mes-prod/dev/smt-kitting-release-gate/config/gen_config.py`（支持
`{{前缀_ID}}` 和 `{{前缀_IDn}}` 两种占位，同表连续取号），模板放在交付目录的 `config/` 下，
生成结果落 `config/generated/{环境}.xxx.sql`。

## 插入要幂等

- 全部按**名字**判断存在与否，已存在就复用，不要按 ID 硬判。
- 写法用「先查 → 没有才插 → 再用查到的 ID 往下走」：
  ```sql
  DECLARE @MtdId CHAR(12) = '';
  SELECT TOP 1 @MtdId = MetadataId FROM dbo.SysMetadata WHERE MetadataName = 'XXX';
  IF ISNULL(@MtdId,'') = '' BEGIN SET @MtdId = '{{MTD_ID}}'; INSERT ... END
  ```
- ⚠️ **`SELECT TOP 1 @var = ...` 查不到行时变量不会被置空**（`stored-procedure-rules` 8.1）。
  循环里每轮都要 `SET @var = ''` 再查，否则会拿上一轮的 ID 去改别人的行。
- 批处理（多个页签/条件/按钮）用**临时表 + `WHILE`**，别用游标（`DECLARE @c CURSOR` 本库不认）。

## 挂到界面上（两种，别混）

**A. 菜单挂载（PC 端菜单树）** —— 查询元走这条路。插件行和菜单的列、取号、幂等在 `dev-plugin`，下面只留菜单这四列：

```sql
INSERT INTO dbo.SysMenu (MenuId, MenuGroupId, PlugInId, MenuSequence)
VALUES (@MenuId, '<目标菜单组 MenuGroupId>', '<插件 PluginId>', '<顺序号>');
```

- 查目标组：`SysMenuGroup` → `SysUserGroup` → `SysApplication`（MES / WMS 分开）。
- `MenuSequence` 按**字符串**排序，插在末位要看清同组现有值。
- 常见组（基板 MES）：`J.WareHouse`（TV 基板仓库）、`B.Inquiry`（通用查询）、`01.SMT`（SMT 上料）。

**B. PC 端页签挂载（移动事务用）** —— 走 `SysParameter` 的 `[MOBILETXN:xxx]` 参数组，
**不是** `SysMenu`。见 `dev-mobile-txn`。普通插件行见 `dev-plugin`。

## 交付物清单

```text
proc/{取数过程}.sql                  每层/每个按钮一个 DoMethod
config/{报表元对象}.insert.sql.tpl   占位符模板（幂等插入）
config/gen_config.py                 ID 实时计算脚本
config/generated/{环境}.xxx.sql      生成结果（按目标库生成后再执行）
testdata/seed_xxx_testdata.sql       造数脚本（报表分支覆盖用，幂等）
```

部署脚本把上面这些按顺序跑，单步失败即中断；正式库先 `-DryRun`。

## 自检清单

```text
□ 五个表的列名、取值都对齐参照对象 MTD1000001SV
□ MainViewParameter 与 SysMetadataQuery.FieldName 一一对应，且与过程参数名一致
□ 取数过程结果集的列 = 想在网格里看到的列（顺序一致）
□ ID 是按目标库实时算的，模板里没有硬编码 ID
□ 插入幂等，重跑不产生重复行
□ **界面标题都有中文**：每个查询条件字段、每个页签组，都有一行 `SysText`
  （`TextOwner='[Public Text]'`，`TextModule` = 字段名 / 组名，`Text1`=英文、`Text2`=简中、`Text3`=繁中）。
  漏了条件那几行，条件标题显示英文名。
□ **插件翻译行按插件主键**：另有一行 `TextModule = SysPlugIn.PluginId`（`SPI100000xxx`），
  三列都填 —— 客户端「插件多语言翻译」区读的是这一行，漏了整片空白。
  ⚠️ 不是 `PluginName`、不是 `PluginDescription`、不是元对象名；口径来自 `dbo.SysPluginMainView` 源码
  （2026-12-04 连错三版才查清，别靠反查老插件猜）。约定和验证 SQL 见 `dev-plugin` §3.1
□ 变量查询前先置空；SUM 包 ISNULL；没有 @游标；别名没裸保留字
□ 菜单挂载的组 / 顺序已跟用户确认
```
