-- =============================================
-- Description:	SMT 套料核对（新）—— 新插件 + 撤销核对页面
-- Remark:		1) 新建普通插件 SMTK（PluginType=5 / PluginMESMobile.dll），
--                 PluginParameter = '[MOBILETXN:SMT套料核对]'（PC 端页签组名）。
--              2) 页签组 '[MOBILETXN:SMT套料核对]' 里的第二个页签 = 撤销核对页面
--                 （移动事务对象 SMTKittingCancel + 方法 KittingCancel）。
--                 第一个页签（核对 SMTKittingAudit）由 MobileObject.insert.sql.tpl 插入。
--              3) OrDroid 插件由脚本**直接调平台过程** `CreateOrDriodPluginDoMethod` 生成
--                 （客户端「Create OrDriod Plugin」按钮背后的同一个过程），
--                 过程会按页签组顺序把两个页面都挂进新的 OrDroid 插件。
--              幂等：命令 / 页签行 / 移动对象 / 方法 / 参数 都按名字复用，不重复插入。
-- =============================================

DECLARE @PlugId CHAR(12) = '';
DECLARE @MboId CHAR(12) = '';
DECLARE @MethodId CHAR(12) = '';
DECLARE @ParamId CHAR(12) = '';
DECLARE @StxId CHAR(12) = '';
DECLARE @StxLabel NVARCHAR(400) = '';
DECLARE @Pid CHAR(12) = '';

------------------------------------------------------------
-- A. 普通插件 SMTK
--    ⚠️ 命令被别的插件占了就不动它（宁可不装，也不能把别人的插件改成套料核对）
------------------------------------------------------------
IF EXISTS (SELECT 1 FROM dbo.SysPlugIn WHERE RTRIM(PluginCommand) = 'SMTK')
BEGIN
    SELECT TOP 1 @PlugId = PluginId FROM dbo.SysPlugIn WHERE RTRIM(PluginCommand) = 'SMTK';
    IF EXISTS (SELECT 1 FROM dbo.SysPlugIn WHERE PluginId = @PlugId AND PluginName <> N'（新）SMT套料核对')
        PRINT N'>> 插件命令 SMTK 已被别的插件占用（' + @PlugId + N'），跳过插件创建';
    ELSE
        UPDATE dbo.SysPlugIn
        SET     PluginName = N'（新）SMT套料核对',
                PluginDescription = N'SMT套料核对与撤销',
                PluginType = '5',
                PluginFileName = 'PluginMESMobile.dll',
                PluginParameter = '[MOBILETXN:SMT套料核对]',
                IsActivity = 1,
                IsHidden = 0
        WHERE   PluginId = @PlugId;
END
ELSE
BEGIN
    SET @PlugId = 'SPI10000034A';
    INSERT INTO dbo.SysPlugIn
        (PluginId, PluginCommand, PluginName, PluginDescription, PluginType, PluginFileName, PluginImageURL,
         SOPId, PluginParameter, MetadataId, IsActivity, Protected, IsHidden, WorkflowId, IsUseWorkflow, IsFullScreen, CreateDate)
    VALUES
        (@PlugId, 'SMTK', N'（新）SMT套料核对', N'SMT套料核对与撤销', '5', 'PluginMESMobile.dll', '',
         '            ', '[MOBILETXN:SMT套料核对]', '            ', 1, 0, 0, '            ', 0, 0, GETDATE());
END;

------------------------------------------------------------
-- B. PC 端页签组第 2 个页签：撤销核对
--    参数值 = 移动事务名，附加参数值 = 顺序号（**按字符串排序**）
------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter
               WHERE ParameterName = '[MOBILETXN:SMT套料核对]'
               AND   ParameterValue = 'SMTKittingCancel')
BEGIN
    SET @ParamId = 'SPR100000401';
    INSERT INTO dbo.SysParameter
        (ParameterId, ParameterName, ParameterValue, ParameterValueEx, ParameterDescription, Protected, CreateDate, ModifyDate)
    VALUES
        (@ParamId, '[MOBILETXN:SMT套料核对]', 'SMTKittingCancel', '2', N'（新）SMT套料核对撤销', 0, GETDATE(), GETDATE());
END;

------------------------------------------------------------
-- C. 移动事务对象：SMTKittingCancel（撤销核对）
--    版面照旧「（新）SMT套料检查」：三列 / 字段宽 76 / 间距 1
------------------------------------------------------------
SELECT TOP 1 @MboId = MobileObjectId FROM dbo.MobileObject WHERE MobileObjectName = 'SMTKittingCancel';
IF ISNULL(@MboId, '') = ''
BEGIN
    SET @MboId = 'MBO100000191';
    INSERT INTO dbo.MobileObject
        (MobileObjectId, MobileObjectName, MobileObjectDesc, IsActivity, ColumnCount, FieldWidth, FieldSpace, MsgCount, AccessCode, CreateDate)
    VALUES
        (@MboId, 'SMTKittingCancel', N'（新）SMT套料核对撤销', 1, 3, 76, 1, 3, '', GETDATE());
END
ELSE
    UPDATE dbo.MobileObject
    SET     ColumnCount = 3,
            FieldWidth = 76,
            FieldSpace = 1,
            MsgCount = 3,
            MobileObjectDesc = N'（新）SMT套料核对撤销',
            IsActivity = 1
    WHERE   MobileObjectId = @MboId;

------------------------------------------------------------
-- D. 方法：KittingCancel（撤销核对）
--    没有网格 → RefreshGridParameter 留空
------------------------------------------------------------
SELECT TOP 1 @MethodId = MobileObjectMethodId
FROM    dbo.MobileObjectMethod
WHERE   MobileObjectId = @MboId AND MobileObjectMethodName = 'KittingCancel';

IF ISNULL(@MethodId, '') = ''
BEGIN
    SET @MethodId = 'MBOM000001Q4';
    INSERT INTO dbo.MobileObjectMethod
        (MobileObjectMethodId, MobileObjectId, MobileObjectMethodName, MethodSequence, SQLDoTxn, TxnParameter,
         IsHidden, IsPlaySound, RefreshGridParameter, AccessCode, CreateDate)
    VALUES
        (@MethodId, @MboId, 'KittingCancel', '01', 'PDA_SMTKittingCancel',
         N'MOName,Side,MachineNumber,Operator,CancelReason',
         0, 0, '', '', GETDATE());
END
ELSE
    UPDATE dbo.MobileObjectMethod
    SET     SQLDoTxn = 'PDA_SMTKittingCancel',
            TxnParameter = N'MOName,Side,MachineNumber,Operator,CancelReason',
            IsHidden = 0,
            RefreshGridParameter = '',
            MethodSequence = '01'
    WHERE   MobileObjectMethodId = @MethodId;

------------------------------------------------------------
-- E. 页面参数
--    版面：工单号 | 操作员 | 面别 → 机器编号（整行）→ 撤销原因（整行）→ 撤销结果（只读）
------------------------------------------------------------
DECLARE @PName NVARCHAR(100);
DECLARE @PSeq CHAR(2);
DECLARE @PType CHAR(1);
DECLARE @PIsHidden BIT;
DECLARE @PIsSelect BIT;
DECLARE @PValueList NVARCHAR(200);
DECLARE @PIsMust BIT;
DECLARE @PIsGrid BIT;
DECLARE @PCtrl INT;
DECLARE @PReadOnly BIT;

DECLARE @PDef TABLE
(
    Seq    INT NOT NULL,
    Name   NVARCHAR(100) NOT NULL,
    Typ    CHAR(1) NOT NULL,
    Hidden BIT NOT NULL,
    Sel    BIT NOT NULL,
    VList  NVARCHAR(200) NOT NULL,
    Must   BIT NOT NULL,
    Grid   BIT NOT NULL,
    Ctrl   INT NULL,
    RO     BIT NOT NULL
);

INSERT INTO @PDef (Seq, Name, Typ, Hidden, Sel, VList, Must, Grid, Ctrl, RO) VALUES
    (1, 'MOName',        'C', 0, 0, '',                      0, 0, NULL, 0),
    (2, 'Operator',      'C', 0, 0, '',                      0, 0, NULL, 0),
    (3, 'Side',          'C', 0, 1, 'SMTMountSide_ViewList', 0, 0, NULL, 0),
    (4, 'MachineNumber', 'C', 0, 0, '',                      0, 0, 1    , 0),
    (5, 'CancelReason',  'C', 0, 0, '',                      0, 0, 1    , 0),
    (6, 'CancelResult',  'C', 0, 0, '',                      0, 0, NULL, 1);

WHILE EXISTS (SELECT 1 FROM @PDef)
BEGIN
    SET @PName = NULL;
    SELECT TOP 1
            @PName      = Name,
            @PSeq       = RIGHT('0' + CAST(Seq AS VARCHAR(2)), 2),
            @PType      = Typ,
            @PIsHidden  = Hidden,
            @PIsSelect  = Sel,
            @PValueList = VList,
            @PIsMust    = Must,
            @PIsGrid    = Grid,
            @PCtrl      = Ctrl,
            @PReadOnly  = RO
    FROM    @PDef
    ORDER BY Seq;

    DELETE FROM @PDef WHERE Name = @PName;

    SET @Pid = '';
    SELECT TOP 1 @Pid = MobileObjectParameterId
    FROM   dbo.MobileObjectParameter
    WHERE  MobileObjectId = @MboId AND MobileObjectParameterName = @PName;

    IF ISNULL(@Pid, '') = ''
    BEGIN
        SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
        INSERT INTO dbo.MobileObjectParameter
            (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
        VALUES (@Pid, @MboId, @PName, @PType, @PSeq, @PIsSelect, @PCtrl, @PValueList, '', @PReadOnly, @PIsHidden, '', 0, 0, @PIsGrid, 0, 0, @PIsMust, '', GETDATE(), 0);
    END
    ELSE
        UPDATE dbo.MobileObjectParameter
        SET    ParameterSequence = @PSeq,
               IsValueListUsage = @PIsSelect,
               ValueList        = @PValueList,
               IsHidden         = @PIsHidden,
               IsMustInput      = @PIsMust,
               IsGrid           = @PIsGrid,
               IsReadOnly       = @PReadOnly,
               ControlLine      = @PCtrl
        WHERE  MobileObjectParameterId = @Pid;
END;

------------------------------------------------------------
-- F. 中文文案（SysText.Text2）：页面标题 / 按钮文字 / 字段标题全靠它，缺了就显示英文
--    2026-11-26 现场手工重建过一次（只填 Text1、Text2 全空）→ 已有的行也要保证 Text2 不空
------------------------------------------------------------
-- F0. 插件名的多语言翻译（客户端「插件多语言翻译」区读这一行；缺了那一区整片空白）
--     TextModule 必须是插件中文名（SysPlugIn.PluginName 原样），不是插件命令 SMTK。
--     用标准过程 SysTextSaveModuleValue，主键由过程内部生成，不用手写 STX_ID。
EXEC dbo.SysTextSaveModuleValue
     @TextModule = N'（新）SMT套料核对',
     @Text1     = N'New SMT Kitting Check',
     @Text2     = N'（新）SMT套料核对',
     @Text3     = N'（新）SMT套料核對';

SET @StxId = ''; SET @StxLabel = N'（新）SMT套料核对撤销';
SELECT TOP 1 @StxId = SysTextId FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = 'SMTKittingCancel';
IF ISNULL(@StxId, '') = ''
BEGIN
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, CreateDate)
    VALUES ('STX10000D9E4', N'[Public Text]', 'SMTKittingCancel', '', 'SMTKittingCancel', @StxLabel, GETDATE());
END
ELSE
    UPDATE dbo.SysText SET Text2 = @StxLabel WHERE SysTextId = @StxId;

SET @StxId = ''; SET @StxLabel = N'撤销核对';
SELECT TOP 1 @StxId = SysTextId FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = 'KittingCancel';
IF ISNULL(@StxId, '') = ''
BEGIN
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, CreateDate)
    VALUES ('STX10000D9E5', N'[Public Text]', 'KittingCancel', '', 'KittingCancel', @StxLabel, GETDATE());
END
ELSE
    UPDATE dbo.SysText SET Text2 = @StxLabel WHERE SysTextId = @StxId;

SET @StxId = ''; SET @StxLabel = N'撤销原因';
SELECT TOP 1 @StxId = SysTextId FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = 'CancelReason';
IF ISNULL(@StxId, '') = ''
BEGIN
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, CreateDate)
    VALUES ('STX10000D9E6', N'[Public Text]', 'CancelReason', '', 'CancelReason', @StxLabel, GETDATE());
END
ELSE
    UPDATE dbo.SysText SET Text2 = @StxLabel WHERE SysTextId = @StxId;

SET @StxId = ''; SET @StxLabel = N'撤销结果';
SELECT TOP 1 @StxId = SysTextId FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = 'CancelResult';
IF ISNULL(@StxId, '') = ''
BEGIN
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, CreateDate)
    VALUES ('STX10000D9E7', N'[Public Text]', 'CancelResult', '', 'CancelResult', @StxLabel, GETDATE());
END
ELSE
    UPDATE dbo.SysText SET Text2 = @StxLabel WHERE SysTextId = @StxId;

-- 公共字段标题：库里已有 [Public Text] 行，只有 Text2 为空时才补，不覆盖别人的写法
IF EXISTS (SELECT 1 FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = 'MOName' AND ISNULL(Text2, '') = '')
    UPDATE dbo.SysText SET Text2 = N'工单号' WHERE TextOwner = N'[Public Text]' AND TextModule = 'MOName';
IF EXISTS (SELECT 1 FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = 'Operator' AND ISNULL(Text2, '') = '')
    UPDATE dbo.SysText SET Text2 = N'操作员' WHERE TextOwner = N'[Public Text]' AND TextModule = 'Operator';
IF EXISTS (SELECT 1 FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = 'MachineNumber' AND ISNULL(Text2, '') = '')
    UPDATE dbo.SysText SET Text2 = N'机器编号' WHERE TextOwner = N'[Public Text]' AND TextModule = 'MachineNumber';
IF EXISTS (SELECT 1 FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = 'Side' AND ISNULL(Text2, '') = '')
    UPDATE dbo.SysText SET Text2 = N'A/B面' WHERE TextOwner = N'[Public Text]' AND TextModule = 'Side';

------------------------------------------------------------
-- H. OrDroid 插件：**直接调平台过程生成**，跟客户端「Create OrDriod Plugin」按钮同一条路径
--    过程 CreateOrDriodPluginDoMethod 一次做完：
--      1) 只接受 PluginType='5'（移动事务）的插件
--      2) 同一命令已有 OrDroid 插件 → 拒绝重复生成
--      3) 插 OrDroidPlugin（命令原样抄 SysPlugIn.PluginCommand，不另取号）
--      4) 按页签组 '[MOBILETXN:SMT套料核对]' 的顺序插 OrDroid_MobileObject 页面映射
--      5) 插一条 SysText（TextOwner='[Public Text]'，TextModule=OrDroidPluginId）
--    @I_PKid 传插件自己的 PluginId —— 不能传别人的插件（命令撞车时会跳过插件创建）
-- ------------------------------------------------------------
IF EXISTS (SELECT 1 FROM dbo.SysPlugIn WHERE PluginId = @PlugId AND PluginName = N'（新）SMT套料核对')
   AND NOT EXISTS (SELECT 1 FROM dbo.OrDroidPlugin WHERE RTRIM(OrDroidPluginCommand) = 'SMTK')
BEGIN
    DECLARE @OrDroidMsg NVARCHAR(MAX) = N'';
    DECLARE @OrDroidFld NVARCHAR(100) = N'';

    EXEC dbo.CreateOrDriodPluginDoMethod
            @I_Sender = N'PLUG',
            @I_ReturnMessage = @OrDroidMsg OUTPUT,
            @I_ExceptionFieldName = @OrDroidFld OUTPUT,
            @I_LanguageId = '1',
            @I_PlugInCommand = 'SMTK',
            @I_OrBitUserId = '',
            @I_OrBitUserName = N'Agent',
            @I_ResourceId = '',
            @I_ResourceName = N'',
            @I_PKid = @PlugId,
            @I_ParentPKId = '',
            @I_Parameter = N'[MOBILETXN:SMT套料核对]';

    PRINT N'>> OrDroid 插件生成：' + @OrDroidMsg;
END;

------------------------------------------------------------
-- G. 核对结果
------------------------------------------------------------
SELECT '插件' AS Kind, PluginId AS Id, RTRIM(PluginCommand) AS Cmd, PluginName AS Name, PluginType AS Type, PluginParameter AS Param FROM dbo.SysPlugIn WHERE RTRIM(PluginCommand) = 'SMTK';
SELECT '页签组' AS Kind, ParameterId AS Id, ParameterName AS Grp, ParameterValue AS Obj, ParameterValueEx AS Seq, ParameterDescription AS [Desc] FROM dbo.SysParameter WHERE ParameterName = '[MOBILETXN:SMT套料核对]' ORDER BY ParameterValueEx;
SELECT '移动对象' AS Kind, MobileObjectId AS Id, MobileObjectName AS Name, MobileObjectDesc AS [Desc] FROM dbo.MobileObject WHERE MobileObjectName = 'SMTKittingCancel';
SELECT '方法' AS Kind, MobileObjectMethodId AS Id, MobileObjectMethodName AS Name, SQLDoTxn AS [Proc] FROM dbo.MobileObjectMethod WHERE MobileObjectId = @MboId;
SELECT '参数' AS Kind, MobileObjectParameterName AS Name, ParameterSequence AS Seq, ControlLine AS Ctrl, IsReadOnly AS RO, IsHidden AS Hidden FROM dbo.MobileObjectParameter WHERE MobileObjectId = @MboId ORDER BY ParameterSequence;
SELECT 'OrDroid插件' AS Kind, OrDroidPluginId AS Id, RTRIM(OrDroidPluginCommand) AS Cmd, OrDroidPluginName AS Name FROM dbo.OrDroidPlugin WHERE RTRIM(OrDroidPluginCommand) = 'SMTK';
SELECT 'OrDroid挂载' AS Kind, O.OrDroid_MobileObjectId AS Id, O.OrDroidPluginId AS Plugin, O.MobileObjectId AS Obj, O.MobileObjectSequence AS Seq FROM dbo.OrDroid_MobileObject O JOIN dbo.OrDroidPlugin P ON P.OrDroidPluginId = O.OrDroidPluginId WHERE RTRIM(P.OrDroidPluginCommand) = 'SMTK' ORDER BY O.MobileObjectSequence;
GO
