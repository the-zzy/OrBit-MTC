-- =============================================
-- Description:	SMT 套料检查（新）—— 界面挂载配置（模板）
-- Remark:		占位符（双花括号包 XXX_ID）由 var/gen_config.py 按目标库实时计算后替换，
--              正式库与测试库的 ID 计数器不同，必须生成后再执行
--              两处挂载：
--                A. PDA 端：移动事务对象，挂在 OrDroid_MobileObject 的 OD0100000005 组末位
--                B. PC  端：普通插件，挂在 SysMenu 的 01.SMT 组末位
--              幂等：按名称/关键字查已存在对象复用，不重复插入
-- =============================================

DECLARE @MboId CHAR(12) = '';
DECLARE @MethodScan CHAR(12) = '';
DECLARE @MethodOk CHAR(12) = '';
DECLARE @MethodList CHAR(12) = '';
DECLARE @MountId CHAR(12) = '';
DECLARE @ParamId CHAR(12) = '';

------------------------------------------------------------
-- A. 移动事务对象（PDA 端）
------------------------------------------------------------
SELECT TOP 1 @MboId = MobileObjectId FROM dbo.MobileObject WHERE MobileObjectName = 'SMTKittingAudit';
IF ISNULL(@MboId, '') = ''
BEGIN
    SET @MboId = 'MBO100000195';
    INSERT INTO dbo.MobileObject
        (MobileObjectId, MobileObjectName, MobileObjectDesc, IsActivity, ColumnCount, FieldWidth, FieldSpace, MsgCount, AccessCode, CreateDate)
    VALUES
        (@MboId, 'SMTKittingAudit', N'（新）SMT套料检查', 1, 3, 76, 1, 5, '', GETDATE());
END;

-- 方法：01 扫描比对 / 02 点 OK / 03 异常清单
SELECT TOP 1 @MethodScan = MobileObjectMethodId FROM dbo.MobileObjectMethod WHERE MobileObjectId = @MboId AND MobileObjectMethodName = 'KittingScan';
IF ISNULL(@MethodScan, '') = ''
BEGIN
    SET @MethodScan = 'MBOM000001QC';
    INSERT INTO dbo.MobileObjectMethod
        (MobileObjectMethodId, MobileObjectId, MobileObjectMethodName, MethodSequence, SQLDoTxn, TxnParameter, IsHidden, IsPlaySound, RefreshGridParameter, AccessCode, CreateDate)
    VALUES
        (@MethodScan, @MboId, 'KittingScan', '01', 'PDA_SMTKittingAudit',
         N'MOName,MOId,ProductId,ProductName,Side,MachineNumber,MachineModel,Operator,SMTMountId,SMTMountName,AbnormalCount,SLotNOList',
         1, 0, '', '0', GETDATE());
END;

SELECT TOP 1 @MethodOk = MobileObjectMethodId FROM dbo.MobileObjectMethod WHERE MobileObjectId = @MboId AND MobileObjectMethodName = 'KittingOK';
IF ISNULL(@MethodOk, '') = ''
BEGIN
    SET @MethodOk = 'MBOM000001QD';
    INSERT INTO dbo.MobileObjectMethod
        (MobileObjectMethodId, MobileObjectId, MobileObjectMethodName, MethodSequence, SQLDoTxn, TxnParameter, IsHidden, IsPlaySound, RefreshGridParameter, AccessCode, CreateDate)
    VALUES
        (@MethodOk, @MboId, 'KittingOK', '02', 'PDA_SMTKittingAudit',
         N'MOName,MOId,ProductId,ProductName,Side,MachineNumber,MachineModel,Operator,SMTMountId,SMTMountName,AbnormalCount,SLotNOList',
         1, 0, '', '0', GETDATE());
END;

SELECT TOP 1 @MethodList = MobileObjectMethodId FROM dbo.MobileObjectMethod WHERE MobileObjectId = @MboId AND MobileObjectMethodName = 'AbnormalList';
IF ISNULL(@MethodList, '') = ''
BEGIN
    SET @MethodList = 'MBOM000001QE';
    INSERT INTO dbo.MobileObjectMethod
        (MobileObjectMethodId, MobileObjectId, MobileObjectMethodName, MethodSequence, SQLDoTxn, TxnParameter, IsHidden, IsPlaySound, RefreshGridParameter, AccessCode, CreateDate)
    VALUES
        (@MethodList, @MboId, 'AbnormalList', '03', 'PDA_SMTKittingAbnormalListDoMethod',
         N'MOId,MachineNumber,Side',
         1, 0, 'SLotNOList', '0', GETDATE());
END;

-- 参数（按新过程实际入参，不照抄旧对象 22 个）
IF NOT EXISTS (SELECT 1 FROM dbo.MobileObjectParameter WHERE MobileObjectId = @MboId AND MobileObjectParameterName = 'MOName')
BEGIN
    DECLARE @Pid CHAR(12);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, @MboId, 'MOName', 'C', '01', 0, NULL, '', '', 0, 0, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, @MboId, 'MOId', 'C', '02', 0, NULL, '', '', 0, 1, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, @MboId, 'ProductId', 'C', '03', 0, NULL, '', '', 0, 1, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, @MboId, 'ProductName', 'C', '04', 0, NULL, '', '', 0, 1, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, @MboId, 'Side', 'C', '05', 1, NULL, 'SMTMountSide_ViewList', '', 0, 0, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, @MboId, 'MachineNumber', 'C', '06', 0, NULL, '', '', 0, 0, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, @MboId, 'MachineModel', 'C', '07', 0, NULL, '', '', 0, 1, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, @MboId, 'Operator', 'C', '08', 0, NULL, '', '', 0, 0, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, @MboId, 'SMTMountId', 'C', '09', 0, NULL, '', '', 0, 1, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, @MboId, 'SMTMountName', 'C', '10', 0, NULL, '', '', 0, 1, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, @MboId, 'AbnormalCount', 'I', '11', 0, NULL, '', '', 0, 1, '', 0, 0, 0, 0, 0, 0, '', GETDATE(), 0);

    SET @Pid = LEFT(CONVERT(VARCHAR(36), NEWID()), 8) + '-' + SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 10, 3);
    INSERT INTO dbo.MobileObjectParameter
        (MobileObjectParameterId, MobileObjectId, MobileObjectParameterName, DataType, ParameterSequence, IsValueListUsage, ControlLine, ValueList, LinkToValueListParameter, IsReadOnly, IsHidden, HiddenCondition, IsPicture, IsSplitLine, IsGrid, IsShowTime, IsSaveValueToLocal, IsMustInput, AccessCode, CreateDate, DecimalPlace)
    VALUES (@Pid, @MboId, 'SLotNOList', 'C', '12', 0, NULL, '', '', 0, 1, '', 0, 0, 1, 0, 0, 0, '', GETDATE(), 0);
END;

-- 挂到 SMT 上料组（SMTP）末位
IF NOT EXISTS (SELECT 1 FROM dbo.OrDroid_MobileObject WHERE MobileObjectId = @MboId)
BEGIN
    SET @MountId = 'OMO10000007F';
    INSERT INTO dbo.OrDroid_MobileObject (OrDroid_MobileObjectId, OrDroidPluginId, MobileObjectId, MobileObjectSequence)
    VALUES (@MountId, 'OD0100000005', @MboId, '25');
END;

------------------------------------------------------------
-- B. PC 端挂载：SysParameter 的 [MOBILETXN:xxx] 参数
--    参数值 = 移动事务名(MobileObjectName)
--    附加参数值 = 顺序号（**按字符串排序**，空串排最前，"7" 排末位）
--    参数值描述 = 页签显示文字
------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter
               WHERE ParameterName = '[MOBILETXN:上料缺漏查询PDA]'
               AND   ParameterValue = 'SMTKittingAudit')
BEGIN
    SET @ParamId = 'SPR100000406';
    INSERT INTO dbo.SysParameter
        (ParameterId, ParameterName, ParameterValue, ParameterValueEx, ParameterDescription, Protected, CreateDate, ModifyDate)
    VALUES
        (@ParamId, '[MOBILETXN:上料缺漏查询PDA]', 'SMTKittingAudit', '8', N'（新）SMT套料检查', 0, GETDATE(), GETDATE());
END;
------------------------------------------------------------
-- 核对
------------------------------------------------------------
SELECT '移动对象' AS Kind, MobileObjectId AS Id, MobileObjectName AS Name, MobileObjectDesc AS [Desc] FROM dbo.MobileObject WHERE MobileObjectName = 'SMTKittingAudit';
SELECT '方法' AS Kind, MobileObjectMethodId AS Id, MobileObjectMethodName AS Name, SQLDoTxn AS [Proc], RefreshGridParameter AS Grid FROM dbo.MobileObjectMethod WHERE MobileObjectId = @MboId ORDER BY MethodSequence;
SELECT '挂载(PDA)' AS Kind, OrDroid_MobileObjectId AS Id, OrDroidPluginId AS Plugin, MobileObjectId AS Obj, MobileObjectSequence AS Seq FROM dbo.OrDroid_MobileObject WHERE MobileObjectId = @MboId;
SELECT '挂载(PC)' AS Kind, ParameterId AS Id, ParameterName AS Grp, ParameterValue AS Obj, ParameterValueEx AS Seq, ParameterDescription AS [Desc] FROM dbo.SysParameter WHERE ParameterName = '[MOBILETXN:上料缺漏查询PDA]' ORDER BY ParameterValueEx;
GO
