-- =============================================
-- Description:	SMT 套料检查（新）—— 界面挂载配置
-- Remark:		两处挂载：
--                A. PDA 端：移动事务对象 MBO10000018X，挂在 OrDroid_MobileObject 的 OD0100000005 组末位（25）
--                B. PC  端：普通插件 SPI100000349，挂在 SysMenu 的 01.SMT 组末位（27）
--              可重复执行：已存在的对象按名称取用，不重复插入
-- 环境：基板 MES
-- =============================================

DECLARE @ObjectId CHAR(12) = '';
DECLARE @MethodId1 CHAR(12) = '';
DECLARE @MethodId2 CHAR(12) = '';
DECLARE @MethodId3 CHAR(12) = '';
DECLARE @MountId CHAR(12) = '';
DECLARE @PluginId CHAR(12) = '';
DECLARE @MenuId CHAR(12) = '';
DECLARE @MetadataId CHAR(12) = '';
DECLARE @GroupId1 CHAR(12) = '';
DECLARE @GroupId2 CHAR(12) = '';

------------------------------------------------------------
-- A. 移动事务对象（PDA 端）
------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.MobileObject WHERE MobileObjectId = 'MBO10000018X')
BEGIN
    INSERT INTO dbo.MobileObject
        (MobileObjectId, MobileObjectName, MobileObjectDesc, IsActivity, ColumnCount, FieldWidth, FieldSpace, MsgCount, AccessCode, CreateDate)
    VALUES
        ('MBO10000018X', 'SMTKittingAudit', N'（新）SMT套料检查', 1, 3, 76, 1, 5, '', GETDATE());
END;

-- 方法：01 扫描比对 / 02 点 OK / 03 异常清单
IF NOT EXISTS (SELECT 1 FROM dbo.MobileObjectMethod WHERE MobileObjectMethodId = 'MBOM000001PU')
    INSERT INTO dbo.MobileObjectMethod
        (MobileObjectMethodId, MobileObjectId, MobileObjectMethodName, MethodSequence, SQLDoTxn, TxnParameter, IsHidden, IsPlaySound, RefreshGridParameter, AccessCode, CreateDate)
    VALUES
        ('MBOM000001PU', 'MBO10000018X', 'KittingScan', '01', 'PDA_SMTKittingAudit',
         N'MOName,MOId,ProductId,ProductName,Side,MachineNumber,MachineModel,Operator,SMTMountId,SMTMountName,AbnormalCount,SLotNOList',
         1, 0, '', '0', GETDATE());

IF NOT EXISTS (SELECT 1 FROM dbo.MobileObjectMethod WHERE MobileObjectMethodId = 'MBOM000001PV')
    INSERT INTO dbo.MobileObjectMethod
        (MobileObjectMethodId, MobileObjectId, MobileObjectMethodName, MethodSequence, SQLDoTxn, TxnParameter, IsHidden, IsPlaySound, RefreshGridParameter, AccessCode, CreateDate)
    VALUES
        ('MBOM000001PV', 'MBO10000018X', 'KittingOK', '02', 'PDA_SMTKittingAudit',
         N'MOName,MOId,ProductId,ProductName,Side,MachineNumber,MachineModel,Operator,SMTMountId,SMTMountName,AbnormalCount,SLotNOList',
         1, 0, '', '0', GETDATE());

IF NOT EXISTS (SELECT 1 FROM dbo.MobileObjectMethod WHERE MobileObjectMethodId = 'MBOM000001PW')
    INSERT INTO dbo.MobileObjectMethod
        (MobileObjectMethodId, MobileObjectId, MobileObjectMethodName, MethodSequence, SQLDoTxn, TxnParameter, IsHidden, IsPlaySound, RefreshGridParameter, AccessCode, CreateDate)
    VALUES
        ('MBOM000001PW', 'MBO10000018X', 'AbnormalList', '03', 'PDA_SMTKittingAbnormalListDoMethod',
         N'MOId,MachineNumber,Side',
         1, 0, 'SLotNOList', '0', GETDATE());

-- 参数（按新过程实际入参，不照抄旧对象 22 个）
IF NOT EXISTS (SELECT 1 FROM dbo.MobileObjectParameter WHERE MobileObjectId = 'MBO10000018X' AND MobileObjectParameterName = 'MOName')
BEGIN
    DECLARE @Pid CHAR(12);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, 'MBO10000018X', 'MOName', 'C', '01', 0, NULL, '', '', 0, 0, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, 'MBO10000018X', 'MOId', 'C', '02', 0, NULL, '', '', 0, 1, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, 'MBO10000018X', 'ProductId', 'C', '03', 0, NULL, '', '', 0, 1, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, 'MBO10000018X', 'ProductName', 'C', '04', 0, NULL, '', '', 0, 1, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, 'MBO10000018X', 'Side', 'C', '05', 1, NULL, 'SMTMountSide_ViewList', '', 0, 0, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, 'MBO10000018X', 'MachineNumber', 'C', '06', 0, NULL, '', '', 0, 0, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, 'MBO10000018X', 'MachineModel', 'C', '07', 0, NULL, '', '', 0, 1, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, 'MBO10000018X', 'Operator', 'C', '08', 0, NULL, '', '', 0, 0, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, 'MBO10000018X', 'SMTMountId', 'C', '09', 0, NULL, '', '', 0, 1, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, 'MBO10000018X', 'SMTMountName', 'C', '10', 0, NULL, '', '', 0, 1, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, 'MBO10000018X', 'AbnormalCount', 'I', '11', 0, NULL, '', '', 0, 1, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, 'MBO10000018X', 'SLotNOList', 'C', '12', 0, NULL, '', '', 0, 1, '', 0, 0, 1, 0, 0, 0, '', GETDATE(), 0);
END;

-- 挂到 SMT 上料组（SMTP）末位
IF NOT EXISTS (SELECT 1 FROM dbo.OrDroid_MobileObject WHERE MobileObjectId = 'MBO10000018X')
BEGIN
    INSERT INTO dbo.OrDroid_MobileObject (OrDroid_MobileObjectId, OrDroidPluginId, MobileObjectId, MobileObjectSequence)
    VALUES ('OMO10000007D', 'OD0100000005', 'MBO10000018X', '25');
END;
GO

------------------------------------------------------------
-- B. PC 端普通插件（挂在 ABNOR 的 01.SMT 组末位）
------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.SysMetadata WHERE MetadataId = 'MTD1000002EY')
BEGIN
    DECLARE @ObjectSid CHAR(12) = '';
    SELECT TOP 1 @ObjectSid = ObjectId FROM dbo.SysObject WHERE ObjectName = 'SMTKittingRelease';

    INSERT INTO dbo.SysMetadata
        (MetadataId, MetadataName, MetadataDescription, MetadataMajorVersion, MetadataMinorVersion, IsActivity,
         IsFullReadOnly, IsTreeViewStyle, IsMultiPageSupport, ObjectId, TreeView, SubTreeView, MainView, MainSave, MainDelete,
         FilterField, Sequence, IsEnterKeySupport, IsShowModifyHistory, IsMergeSameCell, TreeViewMargedField,
         ParentMetadataId, Protected, TreeWidth, TreeColumnCount, TreeViewColorControl, CreateDate, IsHidden)
    VALUES
        ('MTD1000002EY', 'SMTKittingAudit', N'SMT套料检查(新)', '10.00', '0', 1,
         0, 0, 0, @ObjectSid, '', '', '', '', '',
         '', '1', 0, 0, 0, '',
         '', 0, 0, 0, 0, GETDATE(), 0);

    -- 字段组 01：条件（工单号 / 机台号 / 面别）
    INSERT INTO dbo.SysMetadataFieldGroup
        (MetadataFieldGroupId, MetadataId, FieldGroupSequence, IsActivity, FieldGroupName, FieldGroupHeight, ColumnCount, FieldWidth, FieldSpace, IsCollapsed, Protected, IsHidden, AccessCode, CreateDate)
    VALUES ('MFG1000002X6', 'MTD1000002EY', '01', 1, N'SMTKittingAudit Default Group', 0, 2, 100, 4, 0, 0, 0, '', GETDATE());

    -- 字段组 02：按钮
    INSERT INTO dbo.SysMetadataFieldGroup
        (MetadataFieldGroupId, MetadataId, FieldGroupSequence, IsActivity, FieldGroupName, FieldGroupHeight, ColumnCount, FieldWidth, FieldSpace, IsCollapsed, Protected, IsHidden, AccessCode, CreateDate)
    VALUES ('MFG1000002X7', 'MTD1000002EY', '02', 1, N'SMTKittingAudit Button Group', 0, 2, 100, 4, 1, 0, 0, '', GETDATE());

    -- 条件字段
    INSERT INTO dbo.SysMetadataQuery
        (MetadataQueryId, MetadataFieldGroupId, FieldName, DataType, FieldSequence, LinkToValueListField, IsValueListUsage, ControlLine, ValueList, IsReadOnly, IsHidden, IsShowTime, IsOpenFile, CreateDate)
    VALUES ('SMQ1000001YU', 'MFG1000002X6', 'MOName', 'C', '01', '', 0, NULL, '', 0, 0, 0, 0, GETDATE());

    INSERT INTO dbo.SysMetadataQuery
        (MetadataQueryId, MetadataFieldGroupId, FieldName, DataType, FieldSequence, LinkToValueListField, IsValueListUsage, ControlLine, ValueList, IsReadOnly, IsHidden, IsShowTime, IsOpenFile, CreateDate)
    VALUES ('SMQ1000001YV', 'MFG1000002X6', 'MachineNumber', 'C', '02', '', 0, NULL, '', 0, 0, 0, 0, GETDATE());

    INSERT INTO dbo.SysMetadataQuery
        (MetadataQueryId, MetadataFieldGroupId, FieldName, DataType, FieldSequence, LinkToValueListField, IsValueListUsage, ControlLine, ValueList, IsReadOnly, IsHidden, IsShowTime, IsOpenFile, CreateDate)
    VALUES ('SMQ1000001YW', 'MFG1000002X6', 'Side', 'C', '03', '', 1, NULL, 'SMTMountSide_ViewList', 0, 0, 0, 0, GETDATE());

    -- 按钮
    INSERT INTO dbo.SysMetadataMethod
        (MetadataMethodId, MetadataFieldGroupId, MethodSequence, MethodName, SQLDoMethod, IsBeforeRunningConfirm,
         PromptMessage, IsAcceptMainViewAsParameter, IsRefreshTreeView, DefaultChart, MainViewParameter, AccessCode,
         DialogParameter, Protected, IsAutoRunQuery, QueryMargedField, QuerySummaryField, QueryColorControl,
         IsShowRowIndex, IsRunSubQuery, SubQuerySQLMethod, SubQueryParameter, SubQueryColorControl, IsPrintMethod,
         IsPreview, LabelLeftMargin, LabelTopMargin, LabelFileSP, LabelFileName, IsWriteToPort, IsShowDataSetWindow,
         PortNumber, CreateDate, IsRunWithSub, UDialogParameter)
    VALUES ('SMM100000371', 'MFG1000002X7', '01', N'扫描比对', 'PDA_SMTKittingAudit', 0,
            N'确认扫描当前机台?', 1, 1, '', N'Command=SCAN', '',
            '', 0, 0, '', '', '',
            0, 0, '', '', '', 0,
            0, 0, 0, '', '', 0, 0,
            0, GETDATE(), 0, '');

    INSERT INTO dbo.SysMetadataMethod
        (MetadataMethodId, MetadataFieldGroupId, MethodSequence, MethodName, SQLDoMethod, IsBeforeRunningConfirm,
         PromptMessage, IsAcceptMainViewAsParameter, IsRefreshTreeView, DefaultChart, MainViewParameter, AccessCode,
         DialogParameter, Protected, IsAutoRunQuery, QueryMargedField, QuerySummaryField, QueryColorControl,
         IsShowRowIndex, IsRunSubQuery, SubQuerySQLMethod, SubQueryParameter, SubQueryColorControl, IsPrintMethod,
         IsPreview, LabelLeftMargin, LabelTopMargin, LabelFileSP, LabelFileName, IsWriteToPort, IsShowDataSetWindow,
         PortNumber, CreateDate, IsRunWithSub, UDialogParameter)
    VALUES ('SMM100000372', 'MFG1000002X7', '02', N'点OK放行', 'PDA_SMTKittingAudit', 0,
            N'异常已清零，确认点 OK 放行?', 1, 1, '', N'Command=OK', '',
            '', 0, 0, '', '', '',
            0, 0, '', '', '', 0,
            0, 0, 0, '', '', 0, 0,
            0, GETDATE(), 0, '');

    INSERT INTO dbo.SysMetadataMethod
        (MetadataMethodId, MetadataFieldGroupId, MethodSequence, MethodName, SQLDoMethod, IsBeforeRunningConfirm,
         PromptMessage, IsAcceptMainViewAsParameter, IsRefreshTreeView, DefaultChart, MainViewParameter, AccessCode,
         DialogParameter, Protected, IsAutoRunQuery, QueryMargedField, QuerySummaryField, QueryColorControl,
         IsShowRowIndex, IsRunSubQuery, SubQuerySQLMethod, SubQueryParameter, SubQueryColorControl, IsPrintMethod,
         IsPreview, LabelLeftMargin, LabelTopMargin, LabelFileSP, LabelFileName, IsWriteToPort, IsShowDataSetWindow,
         PortNumber, CreateDate, IsRunWithSub, UDialogParameter)
    VALUES ('SMM100000373', 'MFG1000002X7', '03', N'异常清单', 'PDA_SMTKittingAbnormalListDoMethod', 0,
            N'查看当前异常清单?', 1, 1, '', N'', '',
            '', 0, 0, '', '', '',
            0, 0, '', '', '', 0,
            0, 0, 0, '', '', 0, 0,
            0, GETDATE(), 0, '');
END;

-- 插件 + 菜单
IF NOT EXISTS (SELECT 1 FROM dbo.SysPlugIn WHERE PluginId = 'SPI100000349')
BEGIN
    INSERT INTO dbo.SysPlugIn
        (PluginId, PluginCommand, PluginName, PluginDescription, PluginType, PluginFileName, PluginImageURL, SOPId,
         PluginParameter, MetadataId, IsActivity, Protected, IsHidden, WorkflowId, IsUseWorkflow, CreateDate, IsFullScreen)
    VALUES
        ('SPI100000349', 'SKTA', N'SMT套料检查(新)', 'SMTKittingAudit', '1', 'Plugin Standard.dll', '', '',
         '', 'MTD1000002EY', 1, 0, 0, '', 0, GETDATE(), 0);
END;

IF NOT EXISTS (SELECT 1 FROM dbo.SysMenu WHERE MenuId = 'SMU1000005F2')
BEGIN
    -- AccessList 是 varbinary 的权限位图，先留 NULL（不限制可见性），上线前按品质权限码补
    INSERT INTO dbo.SysMenu (MenuId, MenuGroupId, PlugInId, MenuSequence, AccessList, CreateDate, Modifydate, ModifyUser)
    VALUES ('SMU1000005F2', 'SMG1000000W2', 'SPI100000349', '27', NULL, GETDATE(), GETDATE(), 'Agent');
END;
GO

------------------------------------------------------------
-- 核对
------------------------------------------------------------
SELECT '移动对象' AS Kind, MobileObjectId AS Id, MobileObjectName AS Name, MobileObjectDesc AS [Desc] FROM dbo.MobileObject WHERE MobileObjectId = 'MBO10000018X';
SELECT '方法' AS Kind, MobileObjectMethodId AS Id, MobileObjectMethodName AS Name, SQLDoTxn AS [Proc], RefreshGridParameter AS Grid FROM dbo.MobileObjectMethod WHERE MobileObjectId = 'MBO10000018X' ORDER BY MethodSequence;
SELECT '挂载' AS Kind, OrDroid_MobileObjectId AS Id, OrDroidPluginId AS Plugin, MobileObjectId AS Obj, MobileObjectSequence AS Seq FROM dbo.OrDroid_MobileObject WHERE MobileObjectId = 'MBO10000018X';
SELECT '插件' AS Kind, PluginId AS Id, PluginCommand AS Cmd, PluginName AS Name, PluginType AS Type FROM dbo.SysPlugIn WHERE PluginId = 'SPI100000349';
SELECT '菜单' AS Kind, MenuId AS Id, MenuGroupId AS Grp, PlugInId AS Plugin, MenuSequence AS Seq FROM dbo.SysMenu WHERE MenuId = 'SMU1000005F2';
SELECT '按钮' AS Kind, MetadataMethodId AS Id, MethodName AS Name, SQLDoMethod AS [Proc], MainViewParameter AS Param FROM dbo.SysMetadataMethod WHERE MetadataFieldGroupId IN ('MFG1000002X6','MFG1000002X7') ORDER BY MethodSequence;
GO
