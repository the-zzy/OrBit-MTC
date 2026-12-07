# SQL 模板

> 技能入口：[`../SKILL.md`](../SKILL.md)
> 全部模板按 **幂等可重跑** 写：先查在不在，在则 UPDATE 对齐，不在才 INSERT。
> 目标库以当前这套 MES 库为准；正式库页面件与测试库**不同源**，页面件不要在测试库试跑。

## 0. 通用头

```sql
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @ObjId CHAR(12);

SELECT @ObjId = MESTxnObjectId
FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = N'{对象名}';

IF ISNULL(@ObjId, '') = ''
BEGIN
    RAISERROR(N'找不到事务对象 {对象名}，未执行', 16, 1);
    RETURN;
END;
```

## 1. 前置校验（页面件脚本开头）

页面依赖的过程必须先在库里：

```sql
IF OBJECT_ID(N'dbo.{过程名}', N'P') IS NULL
BEGIN
    RAISERROR(N'库内没有过程 {过程名}，请先执行 {过程名}.sql', 16, 1);
    RETURN;
END;
```

## 2. 加一个网格参数（写全列，33 列）

```sql
DECLARE @pid CHAR(12);
EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectParameter', @PKID = @pid OUTPUT;

IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectParameter
               WHERE MESTxnObjectId = @ObjId AND TxnParameterName = N'{网格名}')
BEGIN
    INSERT INTO dbo.MESTxnObjectParameter (
        MESTxnObjectParameterId, MESTxnObjectId, TxnParameterName, DataType, ParameterSequence,
        IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden,
        HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsOpenFile, IsSaveValueToLocal,
        IsMustInput, IsMustBeUpper, IsValidation, MustValueMoreThan, MustValueLessThan,
        MustLengthMoreThan, MustLengthLessThan, MustIncludedChar, RegularExpression, AccessCode,
        UIStyleLabel, UIStyleControl, DefaultValue, DefaultChart, CreateDate
    ) VALUES (
        @pid, @ObjId, N'{网格名}', N'C', N'{序号}',
        0, 10, N'', N'', 0, 0,
        N'', 0, 0, 1, 0, 0, 0,
        0, 0, 0, 0, 0,
        0, 0, N'', N'', N'',
        N'{标题样式}', N'{控件样式}', N'', N'', GETDATE()
    );
    PRINT N'>> 新增网格参数 {网格名}';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectParameter
    SET    DataType = N'C', IsGrid = 1, IsHidden = 0, IsReadOnly = 0,
           ControlLine = 10, ValueList = N'', LinkToValueListParameter = N'',
           HiddenCondition = N'', IsPicture = 0, IsSplitLine = 0, IsShowTime = 0,
           IsOpenFile = 0, IsSaveValueToLocal = 0, IsMustInput = 0, IsMustBeUpper = 0,
           IsValidation = 0, MustValueMoreThan = 0, MustValueLessThan = 0,
           MustLengthMoreThan = 0, MustLengthLessThan = 0, MustIncludedChar = N'',
           RegularExpression = N'', AccessCode = N'', DefaultValue = N'', DefaultChart = N'',
           UIStyleLabel = N'{标题样式}', UIStyleControl = N'{控件样式}'
    WHERE  MESTxnObjectId = @ObjId AND TxnParameterName = N'{网格名}';
    PRINT N'>> 网格参数 {网格名} 已存在，定义已对齐';
END;
```

`ControlLine` 一律取**同对象既有网格的值**（本例 10）；普通控件用 `0`。

## 3. 加一个隐藏方法（写全列，27 列）

```sql
DECLARE @mid CHAR(12);
EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObjectMethod', @PKID = @mid OUTPUT;

IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObjectMethod
               WHERE MESTxnObjectId = @ObjId AND MESTxnObjectMethodName = N'{方法名}')
BEGIN
    INSERT INTO dbo.MESTxnObjectMethod (
        MESTxnObjectMethodId, MESTxnObjectId, MESTxnObjectMethodName, MethodSequence,
        SQLDoTxn, TxnParameter, IsHidden, RefreshGridParameter,
        IsBeforeRunningConfirm, IsResetWhenDone, IsAutoRunWhenTabActive, IsPlaySound,
        PromptMessage, AccessCode, LabelCopies, LabelLeftMargin, LabelTopMargin,
        LabelFileSP, LabelFileName, IsWriteToPort, PortNumber, UIStyle,
        IsPreview, IsShowDataSetWindow, ButtonPicture, CreateDate, UDialogParameter
    ) VALUES (
        @mid, @ObjId, N'{方法名}', N'{序号}',
        N'{过程名}', N'{传参}', 1, N'{刷新网格}',
        0, 0, 0, 0,
        N'', N'', 1, 0, 0,
        N'', N'', 0, N'LPT1:', N'',
        0, 0, N'', GETDATE(), N''
    );
    PRINT N'>> 新增方法 {方法名}';
END
ELSE
BEGIN
    UPDATE dbo.MESTxnObjectMethod
    SET    SQLDoTxn = N'{过程名}', TxnParameter = N'{传参}', IsHidden = 1,
           RefreshGridParameter = N'{刷新网格}', IsBeforeRunningConfirm = 0,
           IsResetWhenDone = 0, IsAutoRunWhenTabActive = 0, IsPlaySound = 0,
           PromptMessage = N'', AccessCode = N'', LabelFileSP = N'', LabelFileName = N'',
           IsPreview = 0, IsShowDataSetWindow = 0, ButtonPicture = N''
    WHERE  MESTxnObjectId = @ObjId AND MESTxnObjectMethodName = N'{方法名}';
    PRINT N'>> 方法 {方法名} 已存在，定义已对齐';
END;
```

可见按钮把 `IsHidden` 改 `0`，并给 `ButtonPicture`（图标文件名，例 `Select.ico`）和 `UIStyle`（位置尺寸）。

## 4. 新建整个静态事务对象

### 4.1 插件（`SysParameter` + `SysPlugIn`）

`SysPlugIn.PluginCommand` 全库唯一（基板正式库 1397 行 1397 个不同值），char(5)，大写；库里既有命令多为 4 位短码。

```sql
DECLARE @ParameterName NVARCHAR(200) = N'[MESTXN:{对象名}][N]';
DECLARE @ObjectName    NVARCHAR(200) = N'{对象名}';
DECLARE @PluginDesc    NVARCHAR(200) = N'{中文名}';
DECLARE @NewCommand    NVARCHAR(5)   = N'{命令}';   -- 必须全库未占用
DECLARE @ParameterId   NVARCHAR(12);
DECLARE @PluginId      NVARCHAR(12);

-- Step1 参数映射
SELECT @ParameterId = ParameterId FROM dbo.SysParameter WITH(NOLOCK)
WHERE ParameterName = @ParameterName;

IF @ParameterId IS NULL
BEGIN
    EXEC dbo.SysGetObjectPKId @ObjectName = N'SysParameter', @PKID = @ParameterId OUTPUT;
    INSERT INTO dbo.SysParameter (ParameterId, ParameterName, ParameterDescription,
                                  ParameterValue, ParameterValueEx, Protected)
    VALUES (@ParameterId, @ParameterName, @PluginDesc, @ObjectName, N'', 0);
    PRINT N'[Step1] SysParameter 已创建';
END;

-- Step2 插件行
IF EXISTS (SELECT 1 FROM dbo.SysPlugIn WITH(NOLOCK) WHERE PluginCommand = @NewCommand)
BEGIN
    RAISERROR(N'插件命令 %s 已被占用，换一个未占用的命令', 16, 1, @NewCommand);
    RETURN;
END;

EXEC dbo.SysGetObjectPKId @ObjectName = N'SysPlugIn', @PKID = @PluginId OUTPUT;

INSERT INTO dbo.SysPlugIn (
    PluginId, PluginCommand, PluginName, PluginDescription, PluginType, PluginFileName,
    PluginImageURL, SOPId, PluginParameter, MetadataId, IsActivity, Protected, IsHidden,
    WorkflowId, IsUseWorkflow, IsFullScreen, CreateDate
) VALUES (
    @PluginId, @NewCommand, @PluginDesc, N'', N'1', N'PluginMESStaticTxn.dll',
    N'', N'', @ParameterName, N'', 1, 0, 0,
    N'', 0, 0, GETDATE()
);
PRINT N'[Step2] 插件已新建：' + @NewCommand;
```

### 4.2 对象体

```sql
DECLARE @oid CHAR(12);
EXEC dbo.SysGetObjectPKId @ObjectName = N'MESTxnObject', @PKID = @oid OUTPUT;

INSERT INTO dbo.MESTxnObject (
    MESTxnObjectId, MESTxnObjectName, MESTxnObjectDesc, IsActivity, MESTxnObjectType,
    ColumnCount, FieldWidth, FieldSpace, IsThirdDllUsage, ThirdDllFileName,
    DTxnSubmitParameter, DTxnSubmitTxn, IsDefaultMESTxn, IsStaticRun, IsUserUI,
    IsRunObjectScript, UIStyle, BackgroundPicture, AutoRefreshSec, AccessCode,
    MessageBoxLine, ObjectScript, ScriptImportDll, SOPGroupId, CreateDate
) VALUES (
    @oid, N'{对象名}', N'{中文名}', 1, '50',
    4, 200, 20, 0, N'',
    N'', N'', 0, 1, 1,
    0, N'[BackColor|White]', N'', 0, N'',
    4, N'', N'', N'', GETDATE()
);

EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'{对象名}', @Text1 = N'{对象名}', @Text2 = N'{中文名}',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';
```

### 4.3 插件名的中英文（**必做**，漏了客户端翻译区整片空白）

客户端插件管理页底部「插件多语言翻译」区读的是 `SysText` 里
**`TextModule = SysPlugIn.PluginId`**（插件主键，`SPI100000xxx`）那一行。
不是 `PluginName`、不是 `PluginDescription`、不是对象名。
口径来自 `dbo.SysPluginMainView`（`LEFT OUTER JOIN SysText ON SysPlugIn.PluginId = SysText.TextModule`）。

```sql
-- ⚠️ 这一行不要用 SysTextSaveModuleValue：它内部取号序列落后于实际数据，会撞已有行主键
-- ⚠️ @PluginId 是 char(12)，比较和插入都先 RTRIM
IF NOT EXISTS (SELECT 1 FROM dbo.SysText WHERE TextModule = RTRIM(@PluginId))
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl,
                             Text1, Text2, Text3, Text4, Text5, Text6, Text7, Text8,
                             CreateDate, Protected)
    VALUES (SUBSTRING(CONVERT(char(36), NEWID()), 1, 12), N'[Public Text]', RTRIM(@PluginId), N'',
            N'{English Name}', N'{插件中文名}', N'{插件繁體}', N'', N'', N'', N'', N'', GETDATE(), 0);
```

`Text1` / `Text2` / `Text3` 三列都要填。发布后必查：

```sql
SELECT p.PluginCommand, p.PluginName, RTRIM(p.PluginId) AS PluginId,
       t.Text1, t.Text2, t.Text3
FROM dbo.SysPlugIn p LEFT OUTER JOIN dbo.SysText t ON p.PluginId = t.TextModule
WHERE RTRIM(p.PluginCommand) = N'{命令}';
```

任一列为空 = 没写全；整行不存在 = 没插。完整约定见 `dev-plugin` §3.1。

`ObjectScript`（C# 源码）和 `UIStyle` 是后补的，单独 UPDATE：

```sql
UPDATE dbo.MESTxnObject
SET    ObjectScript = N'{C# 源码}', UIStyle = N'[BackColor|White]'
WHERE  MESTxnObjectId = @oid;
```

## 5. 查 NULL（验收必跑）

参数表：

```sql
SELECT p.TxnParameterName,
       CASE WHEN p.MESTxnObjectId IS NULL OR p.TxnParameterName IS NULL OR p.DataType IS NULL
                 OR p.ParameterSequence IS NULL OR p.IsValueListUsage IS NULL OR p.ControlLine IS NULL
                 OR p.ValueList IS NULL OR p.LinkToValueListParameter IS NULL OR p.IsReadOnly IS NULL
                 OR p.IsHidden IS NULL OR p.HiddenCondition IS NULL OR p.IsGrid IS NULL
                 OR p.IsShowTime IS NULL OR p.IsSaveValueToLocal IS NULL OR p.IsMustInput IS NULL
                 OR p.IsMustBeUpper IS NULL OR p.IsValidation IS NULL OR p.MustValueMoreThan IS NULL
                 OR p.MustValueLessThan IS NULL OR p.MustLengthMoreThan IS NULL
                 OR p.MustLengthLessThan IS NULL OR p.MustIncludedChar IS NULL
                 OR p.RegularExpression IS NULL OR p.AccessCode IS NULL
                 OR p.DefaultValue IS NULL OR p.DefaultChart IS NULL
            THEN N'仍有NULL' ELSE N'ok' END AS 参数列
FROM   dbo.MESTxnObjectParameter p WITH(NOLOCK)
WHERE  p.MESTxnObjectId = @ObjId
  AND  p.TxnParameterName IN (N'{新参数名}', N'{参照的既有参数名}');
```

方法表：

```sql
SELECT m.MESTxnObjectMethodName,
       CASE WHEN m.SQLDoTxn IS NULL OR m.TxnParameter IS NULL OR m.IsHidden IS NULL
                 OR m.RefreshGridParameter IS NULL OR m.IsBeforeRunningConfirm IS NULL
                 OR m.IsResetWhenDone IS NULL OR m.IsAutoRunWhenTabActive IS NULL
                 OR m.IsPlaySound IS NULL OR m.PromptMessage IS NULL OR m.AccessCode IS NULL
                 OR m.LabelFileSP IS NULL OR m.LabelFileName IS NULL OR m.IsPreview IS NULL
                 OR m.IsShowDataSetWindow IS NULL OR m.ButtonPicture IS NULL
            THEN N'仍有NULL' ELSE N'ok' END AS 方法列
FROM   dbo.MESTxnObjectMethod m WITH(NOLOCK)
WHERE  m.MESTxnObjectId = @ObjId
  AND  m.MESTxnObjectMethodName IN (N'{新方法名}', N'{参照的既有方法名}');
```

## 6. 回退脚本

**只删自己新增的行**，先按名字定位再删：

```sql
DECLARE @ObjId CHAR(12);
SELECT @ObjId = MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = N'{对象名}';

DELETE FROM dbo.MESTxnObjectMethod
WHERE MESTxnObjectId = @ObjId AND MESTxnObjectMethodName IN (N'{方法名}');

DELETE FROM dbo.MESTxnObjectParameter
WHERE MESTxnObjectId = @ObjId AND TxnParameterName = N'{网格名}';

DELETE FROM dbo.SysText
WHERE TextOwner = N'[Public Text]' AND TextModule IN (N'{网格名}', N'{列名}');
```

新建整个对象时，回退还要：删 `SysPlugIn` 行 → 删 `SysParameter` 行 → 删 `MESTxnObject` 行（会级联参数/方法）→ `DROP` 过程。**`SysText` 只删自己新增的翻译**，既有翻译不动。

插件名翻译行（§4.3 插的那行，`TextModule = PluginId`）也在回退范围内：

```sql
DECLARE @PluginId CHAR(12);
SELECT @PluginId = PluginId FROM dbo.SysPlugIn WITH(NOLOCK)
WHERE RTRIM(PluginCommand) = N'{命令}';

DELETE FROM dbo.SysText
WHERE TextOwner = N'[Public Text]' AND TextModule = RTRIM(@PluginId);
```
