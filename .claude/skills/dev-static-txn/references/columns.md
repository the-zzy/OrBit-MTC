# 全列清单与标准过程

> 技能入口：[`../SKILL.md`](../SKILL.md)
> 核实环境：基板正式库 OrBitXIZC（jiban-mes-prod），2026-11-24，`describe_table` 逐列拉取。

## 1. `MESTxnObjectParameter`（33 列）

| # | 列 | 类型 | 默认值 | 含义 |
|---|---|---|---|---|
| 1 | `MESTxnObjectParameterId` | char(12) | newid 取 12 位 | 主键，`SysGetObjectPKId @ObjectName='MESTxnObjectParameter'` 取 |
| 2 | `MESTxnObjectId` | char(12) | 无 | 所属对象 |
| 3 | `TxnParameterName` | nvarchar(200) | 无 | 参数名，同对象内唯一 |
| 4 | `DataType` | char(1) | `'C'` | `C` 文本 / `D` 日期 / `B` 勾选 / `I` 整数 |
| 5 | `ParameterSequence` | char(2) | 无 | 序号 |
| 6 | `IsValueListUsage` | bit | 无 | 用 ValueList 时置 1 |
| 7 | `ControlLine` | int | 无 | 必填。网格 10 / 控件 0（对象内取值对齐） |
| 8 | `ValueList` | nvarchar(200) | 无 | 值列表过程名 |
| 9 | `LinkToValueListParameter` | nvarchar(200) | 无 | `[方法名]` 或 `字段名` |
| 10 | `IsReadOnly` | bit | 无 | |
| 11 | `IsHidden` | bit | 无 | |
| 12 | `HiddenCondition` | nvarchar(200) | 无 | |
| 13 | `IsPicture` | bit | `0` | |
| 14 | `IsSplitLine` | bit | `0` | |
| 15 | `IsGrid` | bit | 无 | 1 网格 / 0 输入框 |
| 16 | `IsShowTime` | bit | 无 | 日期是否带时间 |
| 17 | `IsOpenFile` | bit | `0` | |
| 18 | `IsSaveValueToLocal` | bit | 无 | |
| 19 | `IsMustInput` | bit | 无 | |
| 20 | `IsMustBeUpper` | bit | 无 | |
| 21 | `IsValidation` | bit | 无 | |
| 22 | `MustValueMoreThan` | float | 无 | |
| 23 | `MustValueLessThan` | float | 无 | |
| 24 | `MustLengthMoreThan` | int | 无 | |
| 25 | `MustLengthLessThan` | int | 无 | |
| 26 | `MustIncludedChar` | nvarchar(100) | 无 | |
| 27 | `RegularExpression` | nvarchar(max) | 无 | |
| 28 | `AccessCode` | nvarchar(40) | 无 | |
| 29 | `UIStyleLabel` | nvarchar(400) | 无 | 标题样式 |
| 30 | `UIStyleControl` | nvarchar(400) | 无 | 控件样式 |
| 31 | `DefaultValue` | nvarchar(100) | 无 | |
| 32 | `DefaultChart` | nvarchar(20) | 无 | |
| 33 | `CreateDate` | datetime | `getdate()` | |

**无默认值 ⇒ INSERT 不写就是 NULL**：第 2~12、15~16、18~32 列里的 nullable 且无 default 的那些（`IsValueListUsage` `ControlLine` `ValueList` `LinkToValueListParameter` `IsReadOnly` `IsHidden` `HiddenCondition` `IsGrid` `IsShowTime` `IsSaveValueToLocal` `IsMustInput` `IsMustBeUpper` `IsValidation` `MustValueMoreThan` `MustValueLessThan` `MustLengthMoreThan` `MustLengthLessThan` `MustIncludedChar` `RegularExpression` `AccessCode` `UIStyleLabel` `UIStyleControl` `DefaultValue` `DefaultChart` `MESTxnObjectId` `TxnParameterName` `ParameterSequence`）。

**有默认值，写不写都是 0**：`IsPicture` `IsSplitLine` `IsOpenFile` `CreateDate`。

## 2. `MESTxnObjectMethod`（27 列）

| # | 列 | 类型 | 默认值 |
|---|---|---|---|
| 1 | `MESTxnObjectMethodId` | char(12) | newid 取 12 位 |
| 2 | `MESTxnObjectId` | char(12) | 无 |
| 3 | `MESTxnObjectMethodName` | nvarchar(100) | 无 |
| 4 | `MethodSequence` | char(2) | 无 |
| 5 | `SQLDoTxn` | nvarchar(200) | 无 |
| 6 | `TxnParameter` | nvarchar(2000) | 无 |
| 7 | `IsHidden` | bit | 无 |
| 8 | `RefreshGridParameter` | nvarchar(200) | 无 |
| 9 | `IsBeforeRunningConfirm` | bit | 无 |
| 10 | `IsResetWhenDone` | bit | 无 |
| 11 | `IsAutoRunWhenTabActive` | bit | 无 |
| 12 | `IsPlaySound` | bit | 无 |
| 13 | `PromptMessage` | nvarchar(200) | 无 |
| 14 | `AccessCode` | nvarchar(40) | 无 |
| 15 | `LabelCopies` | int | `1` |
| 16 | `LabelLeftMargin` | int | `0` |
| 17 | `LabelTopMargin` | int | `0` |
| 18 | `LabelFileSP` | nvarchar(100) | 无 |
| 19 | `LabelFileName` | nvarchar(200) | 无 |
| 20 | `IsWriteToPort` | bit | `0` |
| 21 | `PortNumber` | nvarchar(100) | `'LPT1:'` |
| 22 | `UIStyle` | nvarchar(400) | 无 |
| 23 | `IsPreview` | bit | 无 |
| 24 | `IsShowDataSetWindow` | bit | 无 |
| 25 | `ButtonPicture` | nvarchar(40) | 无 |
| 26 | `CreateDate` | datetime | `getdate()` |
| 27 | `UDialogParameter` | nvarchar(200) | `''` |

**无默认值 ⇒ NULL 风险**：`SQLDoTxn` `TxnParameter` `IsHidden` `RefreshGridParameter` `IsBeforeRunningConfirm` `IsResetWhenDone` `IsAutoRunWhenTabActive` `IsPlaySound` `PromptMessage` `AccessCode` `LabelFileSP` `LabelFileName` `UIStyle` `IsPreview` `IsShowDataSetWindow` `ButtonPicture` `MESTxnObjectId` `MESTxnObjectMethodName` `MethodSequence`。

## 3. `MESTxnObject`（25 列）

| 列 | 类型 | 默认值 |
|---|---|---|
| `MESTxnObjectId` | char(12) | newid 取 12 位 |
| `MESTxnObjectName` | nvarchar(100) | 无 |
| `MESTxnObjectDesc` | nvarchar(200) | 无 |
| `IsActivity` | bit | `1` |
| `MESTxnObjectType` | char(2) | 无（`50` 常规） |
| `ColumnCount` | int | `3` |
| `FieldWidth` | int | `200` |
| `FieldSpace` | int | `20` |
| `IsThirdDllUsage` | bit | 无 |
| `ThirdDllFileName` | nvarchar(200) | 无 |
| `DTxnSubmitParameter` | nvarchar(1000) | 无 |
| `DTxnSubmitTxn` | nvarchar(200) | 无 |
| `IsDefaultMESTxn` | bit | `0` |
| `IsStaticRun` | bit | `0` |
| `IsUserUI` | bit | 无 |
| `IsRunObjectScript` | bit | 无 |
| `UIStyle` | nvarchar(400) | 无 |
| `BackgroundPicture` | nvarchar(100) | 无 |
| `AutoRefreshSec` | int | 无 |
| `AccessCode` | nvarchar(40) | 无 |
| `MessageBoxLine` | int | 无 |
| `ObjectScript` | nvarchar(max) | 无（**C# 源码**） |
| `ScriptImportDll` | nvarchar(1000) | 无 |
| `CreateDate` | datetime | `getdate()`（NOT NULL） |
| `SOPGroupId` | nvarchar(24) | 无 |

## 4. 标准 SaveData 过程（库内自带）

| 过程 | 用途 | 备注 |
|---|---|---|
| `dbo.MESTxnObjectSaveData` | 建/改对象体 | **不写 `ObjectScript` 和 `UIStyle`**，这两列要单独 UPDATE |
| `dbo.MESTxnObjectParameterSaveData` | 建/改参数（字段、网格） | 固定接口参数 + 31 个业务参数，写全列 |
| `dbo.MESTxnObjectMethodSaveData` | 建/改方法（按钮、隐藏方法） | 固定接口参数 + 33 个业务参数，写全列 |
| `dbo.MESTxnObjectDeleteData` / `MESTxnObjectParameterDeleteData` / `MESTxnObjectMethodDeleteData` | 删 | |
| `dbo.MESTxnObjectDataText` | 导出元数据脚本（对象+参数+方法） | 迁移/备份用 |
| `dbo.MESTxnObjectScriptDoMethod` | 导出元数据+过程到 `C:\OrBitExport\*.sql` | **不是编译器** |
| `dbo.MESTxnObjectType_ViewList` | `MESTxnObjectType` 取值列表 | 读 `SysParameter` 的 `[MES Events]` |
| `dbo.AutoGeneratePlugInDoMethod` / `dbo.SysPluginSaveData` | 建插件 | **写的是 `SysPlugin` 表，基板库无此表，不能直接用** |

### 固定接口参数（三支 SaveData 通用，前 13 个）

```sql
@I_ReturnMessage    NVARCHAR(MAX) = '' OUTPUT,   -- 返回信息
@I_IsNewRow         BIT = 0 OUTPUT,              -- 是否新行
@I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT,-- 冲突字段
@I_LanguageId       CHAR(1) = '1',
@I_PlugInCommand    VARCHAR(5) = '',
@I_OrBitUserId      CHAR(12) = '',
@I_OrBitUserName    NVARCHAR(100) = '',
@I_ResourceId       CHAR(12) = '',
@I_ResourceName     NVARCHAR(100) = '',
@I_PKId             CHAR(12) = '',               -- 主键，新增前用 SysGetObjectPKId 取
@I_SourcePKId       CHAR(12) = '',               -- 拷贝源
@I_ParentPKId       CHAR(12) = '',               -- 父对象 id（参数/方法必填 = MESTxnObjectId）
@I_Parameter        NVARCHAR(100) = ''
```

`MESTxnObjectParameterSaveData` 业务参数（31 个，名字即列名，类型照列）：

```
@TxnParameterName NVARCHAR(100)='', @DataType CHAR(1)='', @ParameterSequence CHAR(2)='',
@IsValueListUsage BIT=0, @IsPicture BIT=0, @IsGrid BIT=0, @ControlLine INT=0,
@ValueList NVARCHAR(100)='', @IsReadOnly BIT=0, @IsHidden BIT=0, @HiddenCondition NVARCHAR(100)='',
@IsShowTime BIT=0, @IsSaveValueToLocal BIT=0, @IsMustInput BIT=0, @IsMustBeUpper BIT=0,
@IsValidation BIT=0, @IsSplitLine BIT=0, @MustValueMoreThan FLOAT=0, @MustValueLessThan FLOAT=0,
@MustLengthMoreThan INT=0, @MustLengthLessThan INT=0, @MustIncludedChar NVARCHAR(50)='',
@LinkToValueListParameter NVARCHAR(100)='', @RegularExpression NVARCHAR(MAX)='', @IsOpenFile BIT=0,
@AccessCode NVARCHAR(20)='', @DefaultValue NVARCHAR(50)='', @DefaultChart NVARCHAR(10)='',
@Text1..@Text8 NVARCHAR(100)=''
```

`MESTxnObjectMethodSaveData` 业务参数（33 个）：

```
@MESTxnObjectMethodName NVARCHAR(50)='', @MethodSequence CHAR(2)='', @SQLDoTxn NVARCHAR(100)='',
@IsBeforeRunningConfirm BIT=0, @IsResetWhenDone BIT=0, @PromptMessage NVARCHAR(100)='',
@IsHidden BIT=0, @IsAutoRunWhenTabActive BIT=0, @IsPlaySound BIT=0, @TxnParameter NVARCHAR(1000)='',
@RefreshGridParameter NVARCHAR(100)='', @AccessCode NVARCHAR(20)='', @LabelCopies INT=1,
@LabelFileSP NVARCHAR(50)='', @LabelFileName NVARCHAR(100)='', @LabelFtpFile CHAR(12)='',
@LabelName NVARCHAR(100)='', @LabelLeftMargin INT=0, @LabelTopMargin INT=0,
@IsWriteToPort BIT=0, @PortNumber NVARCHAR(20)='', @IsPreview BIT=0, @IsShowDataSetWindow BIT=0,
@ButtonPicture NVARCHAR(20)='', @Text1..@Text8 NVARCHAR(100)=''
```

`MESTxnObjectMethodSaveData` 会对 `SQLDoTxn` 调 `MetadataSaveRuleCheckDataSource` 校验接口参数齐不齐，不齐返回 `SQLDoTxn Parameter incorrect` —— **过程还没建好就先建方法会失败**，顺序：先过程 → 再方法。

## 5. 摸现状用 SELECT

```sql
-- 参数全列
SELECT * FROM dbo.MESTxnObjectParameter WITH(NOLOCK)
WHERE MESTxnObjectId = @ObjId ORDER BY ParameterSequence, TxnParameterName;

-- 方法全列
SELECT * FROM dbo.MESTxnObjectMethod WITH(NOLOCK)
WHERE MESTxnObjectId = @ObjId ORDER BY MethodSequence, MESTxnObjectMethodName;

-- 插件 ↔ 对象 ↔ 参数 三方对账
SELECT a.PluginCommand, a.PluginName, a.PluginFileName, a.PluginParameter,
       b.ParameterValue AS ObjectName, c.MESTxnObjectId, c.MESTxnObjectType
FROM   dbo.SysPlugIn a WITH(NOLOCK)
LEFT JOIN dbo.SysParameter b WITH(NOLOCK) ON b.ParameterName = a.PluginParameter
LEFT JOIN dbo.MESTxnObject c WITH(NOLOCK) ON c.MESTxnObjectName = b.ParameterValue
WHERE  a.PluginParameter = N'[MESTXN:{对象名}][N]';
```

`SELECT *` 只在 `MESTxnObjectParameter` / `MESTxnObjectMethod` 这类配置小表上用（行数都是几十行），业务大表禁止 `SELECT *`。
