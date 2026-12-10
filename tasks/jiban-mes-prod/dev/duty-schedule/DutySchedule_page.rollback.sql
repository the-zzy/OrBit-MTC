-- =============================================
-- 需求：值班/早班排班维护页（基板正式库 jiban-mes-prod）
-- 回退脚本：只删本次新增的行
-- 用法：整段执行；两张物理表的数据不动（表本身由 MTable 脚本负责）
-- =============================================

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @ObjectName NVARCHAR(200) = N'DutySchedule';
DECLARE @oid CHAR(12) = N'';

SELECT @oid = RTRIM(MESTxnObjectId) FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = @ObjectName;

IF @oid <> N''
BEGIN
    DELETE FROM dbo.MESTxnObjectMethod
    WHERE MESTxnObjectId = @oid
      AND MESTxnObjectMethodName IN (N'LoadSaturdayDuty', N'LoadEarlyShift', N'SaveSchedule', N'PushSchedule',
                                      N'SaveScheduleData', N'PushScheduleData',
                                      N'AddScheduleRow', N'DeleteScheduleRow');

    DELETE FROM dbo.MESTxnObjectParameter
    WHERE MESTxnObjectId = @oid
      AND TxnParameterName IN (N'DutyMonth', N'SaturdayDutyGrid', N'EarlyShiftGrid', N'SaturdayPayload', N'EarlyPayload');

    DELETE FROM dbo.MESTxnObject WHERE MESTxnObjectId = @oid;
    PRINT N'>> 事务对象及参数/方法已删除';
END;

/* 插件多语言行（TextModule = PluginId）*/
DECLARE @PluginId NVARCHAR(12) = N'';
SELECT @PluginId = RTRIM(PluginId) FROM dbo.SysPlugIn WITH(NOLOCK)
WHERE RTRIM(PluginCommand) = N'SDTY';

IF @PluginId <> N''
    DELETE FROM dbo.SysText
    WHERE TextOwner = N'[Public Text]' AND TextModule = @PluginId;

/* 插件行 */
DELETE FROM dbo.SysPlugIn WHERE RTRIM(PluginCommand) = N'SDTY';
PRINT N'>> 插件 SDTY 已删除';

/* 参数映射行 */
DELETE FROM dbo.SysParameter WHERE ParameterName = N'[MESTXN:DutySchedule][N]';
PRINT N'>> SysParameter 映射行已删除';

/* 文案 */
DELETE FROM dbo.SysText
WHERE TextOwner = N'[Public Text]'
  AND TextModule IN (N'DutySchedule', N'DutyMonth', N'SaturdayDutyGrid', N'EarlyShiftGrid',
                     N'SaturdayPayload', N'EarlyPayload', N'LoadSaturdayDuty', N'LoadEarlyShift',
                     N'SaveSchedule', N'PushSchedule', N'SaveScheduleData', N'PushScheduleData',
                     N'AddScheduleRow', N'DeleteScheduleRow',
                     N'DutyDate', N'ShiftDate', N'ShiftName', N'EmployeeNo', N'EmployeeName', N'Remark');
PRINT N'>> 文案已删除';

GO
