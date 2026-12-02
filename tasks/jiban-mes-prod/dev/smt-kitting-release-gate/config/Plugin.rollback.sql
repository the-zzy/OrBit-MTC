-- =============================================
-- Description:	SMT 套料核对（新）—— 回滚「新插件 SMTK + 撤销核对页面」
-- Remark:		只回滚本次新增的对象：
--                 1) 移动事务对象 SMTKittingCancel（含方法、参数）
--                 2) 页签组 '[MOBILETXN:SMT套料核对]' 的两行
--                 3) 普通插件 SMTK
--                 4) 核对页签放回旧组 '[MOBILETXN:上料缺漏查询PDA]'
--              过程 PDA_SMTKittingCancel **保留不删**（留着不影响功能，重装即可复用）。
--              OrDroid 插件是脚本调 CreateOrDriodPluginDoMethod 生成的，这里一并删掉。
-- =============================================

DECLARE @MboId CHAR(12) = '';
DECLARE @LegacyId CHAR(12) = '';

SELECT TOP 1 @MboId = MobileObjectId FROM dbo.MobileObject WHERE MobileObjectName = 'SMTKittingCancel';

IF ISNULL(@MboId, '') <> ''
BEGIN
    DELETE FROM dbo.MobileObjectParameter WHERE MobileObjectId = @MboId;
    DELETE FROM dbo.MobileObjectMethod    WHERE MobileObjectId = @MboId;
    DELETE FROM dbo.MobileObject          WHERE MobileObjectId = @MboId;
    PRINT N'>> 已删除移动事务对象 SMTKittingCancel';
END;

DELETE FROM dbo.SysParameter WHERE ParameterName = '[MOBILETXN:SMT套料核对]';

-- OrDroid 插件（脚本生成的，脚本也能删）：页面映射 → 翻译行 → 插件行
DELETE FROM dbo.OrDroid_MobileObject
WHERE   OrDroidPluginId IN (SELECT OrDroidPluginId FROM dbo.OrDroidPlugin WHERE RTRIM(OrDroidPluginCommand) = 'SMTK');

DELETE FROM dbo.SysText
WHERE   TextOwner = N'[Public Text]'
AND     TextModule IN (SELECT OrDroidPluginId FROM dbo.OrDroidPlugin WHERE RTRIM(OrDroidPluginCommand) = 'SMTK');

DELETE FROM dbo.OrDroidPlugin WHERE RTRIM(OrDroidPluginCommand) = 'SMTK';

DELETE FROM dbo.SysPlugIn
WHERE   RTRIM(PluginCommand) = 'SMTK'
AND     PluginName = N'（新）SMT套料核对';

-- 核对页签放回旧组（原来在旧组里的顺序号是 8）
IF NOT EXISTS (SELECT 1 FROM dbo.SysParameter
               WHERE ParameterName = '[MOBILETXN:上料缺漏查询PDA]'
               AND   ParameterValue = 'SMTKittingAudit')
BEGIN
    SET @LegacyId = '';
    EXEC dbo.SysGetObjectPKId '', 'SysParameter', @LegacyId OUTPUT;
    INSERT INTO dbo.SysParameter
        (ParameterId, ParameterName, ParameterValue, ParameterValueEx, ParameterDescription, Protected, CreateDate, ModifyDate)
    VALUES
        (@LegacyId, '[MOBILETXN:上料缺漏查询PDA]', 'SMTKittingAudit', '8', N'（新）SMT套料检查', 0, GETDATE(), GETDATE());
END;

SELECT '插件' AS Kind, PluginId AS Id, RTRIM(PluginCommand) AS Cmd, PluginName AS Name FROM dbo.SysPlugIn WHERE RTRIM(PluginCommand) = 'SMTK';
SELECT '页签' AS Kind, ParameterId AS Id, ParameterName AS Grp, ParameterValue AS Obj, ParameterValueEx AS Seq FROM dbo.SysParameter WHERE ParameterValue IN ('SMTKittingAudit', 'SMTKittingCancel');
SELECT '移动对象' AS Kind, MobileObjectId AS Id, MobileObjectName AS Name FROM dbo.MobileObject WHERE MobileObjectName IN ('SMTKittingAudit', 'SMTKittingCancel');
GO
