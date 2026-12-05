-- =============================================
-- Description:	SMT 套料核对 —— 移进 ABNOR（2026-12-04 客户口径）
-- Remark:		1) ABNOR 组里移走「SMT制程查询」「基板装车检查」——这两项在别处都有入口
--                （SMT制程查询：独立插件 ISRQ 的组、[MOBILETXN:巡检单]；
--                  基板装车检查：[MOBILETXN:首件检验]、[MOBILETXN:基板过板接收]、[MOBILETXN:光照度点检]）
--				2) 把「（新）SMT套料检查」「（新）SMT套料核对撤销」挂进 ABNOR 组
--				3) 撤掉 PC 端独立插件 SMTK 及其菜单行（功能已并入 ABNOR）
--				PDA 端 OrDroid 插件 OD0100000039、OrDroid_MobileObject 页面映射、
--				移动事务对象 SMTKittingAudit / SMTKittingCancel **全部保留不动**。
--				占位符 SPR100000402 / SPR100000403 由 config/gen_config.py 按目标库实时计算。
--				幂等：可重复跑。
-- =============================================

DECLARE @AbnorGroup NVARCHAR(100) = N'[MOBILETXN:上料缺漏查询PDA]';

------------------------------------------------------------
-- 1. ABNOR 组里移走两项
------------------------------------------------------------
DELETE FROM dbo.SysParameter
WHERE  ParameterName = @AbnorGroup
AND    ParameterValue IN ('InspectionSMTRecordQuery', 'DipOQACheckQty');

------------------------------------------------------------
-- 2. 把核对 + 撤销挂进 ABNOR 组（序号接在现有最大之后）
------------------------------------------------------------
DECLARE @MaxSeq INT = 0;
SELECT @MaxSeq = ISNULL(MAX(TRY_CONVERT(INT, LTRIM(RTRIM(ParameterValueEx)))), 0)
FROM   dbo.SysParameter WITH (NOLOCK)
WHERE  ParameterName = @AbnorGroup;

IF EXISTS ( SELECT 1 FROM dbo.SysParameter WITH (NOLOCK)
            WHERE ParameterName = @AbnorGroup AND ParameterValue = 'SMTKittingAudit' )
BEGIN
    UPDATE dbo.SysParameter
    SET    ParameterValueEx = CAST(@MaxSeq + 1 AS VARCHAR(10))
    WHERE  ParameterName = @AbnorGroup AND ParameterValue = 'SMTKittingAudit';
END
ELSE
BEGIN
    INSERT INTO dbo.SysParameter
        (ParameterId, ParameterName, ParameterValue, ParameterValueEx, Protected, CreateDate)
    VALUES
        ('SPR100000402', @AbnorGroup, 'SMTKittingAudit', CAST(@MaxSeq + 1 AS VARCHAR(10)), 0, GETDATE());
END;

IF EXISTS ( SELECT 1 FROM dbo.SysParameter WITH (NOLOCK)
            WHERE ParameterName = @AbnorGroup AND ParameterValue = 'SMTKittingCancel' )
BEGIN
    UPDATE dbo.SysParameter
    SET    ParameterValueEx = CAST(@MaxSeq + 2 AS VARCHAR(10))
    WHERE  ParameterName = @AbnorGroup AND ParameterValue = 'SMTKittingCancel';
END
ELSE
BEGIN
    INSERT INTO dbo.SysParameter
        (ParameterId, ParameterName, ParameterValue, ParameterValueEx, Protected, CreateDate)
    VALUES
        ('SPR100000403', @AbnorGroup, 'SMTKittingCancel', CAST(@MaxSeq + 2 AS VARCHAR(10)), 0, GETDATE());
END;

------------------------------------------------------------
-- 3. 撤掉 PC 端独立插件 SMTK（PC 入口已并入 ABNOR）
--    PDA 的 OrDroid 插件是另一张表的独立行，不受影响。
------------------------------------------------------------
DECLARE @PlugId CHAR(12) = '';
SELECT TOP 1 @PlugId = p.PluginId
FROM dbo.SysPlugIn p WITH (NOLOCK)
WHERE RTRIM(p.PluginCommand) = 'SMTK';

IF ISNULL(@PlugId, '') <> ''
BEGIN
    DELETE FROM dbo.SysMenu WHERE RTRIM(PlugInId) = RTRIM(@PlugId);
    DELETE FROM dbo.SysPlugIn WHERE PluginId = @PlugId;
END;

-- 独立插件的页签组一并清掉（组里两行已挪进 ABNOR 组）
DELETE FROM dbo.SysParameter WHERE ParameterName = N'[MOBILETXN:SMT套料核对]';

------------------------------------------------------------
-- 4. 自查
------------------------------------------------------------
SELECT ParameterName, ParameterValue, ParameterValueEx
FROM   dbo.SysParameter WITH (NOLOCK)
WHERE  ParameterName IN (N'[MOBILETXN:上料缺漏查询PDA]', N'[MOBILETXN:SMT套料核对]')
ORDER BY ParameterName, TRY_CONVERT(INT, LTRIM(RTRIM(ParameterValueEx)));

SELECT RTRIM(p.PluginCommand) AS Cmd, p.PluginName, p.PluginType
FROM   dbo.SysPlugIn p WITH (NOLOCK)
WHERE  RTRIM(p.PluginCommand) IN ('SMTK', 'ABNOR');

SELECT o.OrDroidPluginId, o.MobileObjectSequence, m.MobileObjectName
FROM   dbo.OrDroid_MobileObject o WITH (NOLOCK)
JOIN   dbo.MobileObject m ON RTRIM(m.MobileObjectId) = RTRIM(o.MobileObjectId)
WHERE  RTRIM(o.OrDroidPluginId) = 'OD0100000039'
ORDER BY o.MobileObjectSequence;
GO
