-- =============================================
-- 需求：值班/早班排班维护页（基板正式库 jiban-mes-prod）
-- 修复四：六个按钮重新排布，并把【新增行】【删除当前行】显示出来
--   排布：读取周六值班 780 / 读取每月早班 890 / 新增行 1000 /
--         删除当前行 1110 / 保存 1220 / 推送 1330
--   幂等：可重跑
-- =============================================

SET NOCOUNT ON;

DECLARE @oid CHAR(12) = N'';
SELECT @oid = RTRIM(MESTxnObjectId) FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = N'DutySchedule';

IF @oid = N''
BEGIN
    RAISERROR(N'找不到事务对象 DutySchedule，未执行', 16, 1);
    RETURN;
END;

DECLARE @base NVARCHAR(400) = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationY|22][SizeHeight|28][SizeWidth|100][ForeColor|ControlText]';

UPDATE dbo.MESTxnObjectMethod
SET    UIStyle = REPLACE(@base, N'[LocationY|22]', N'[LocationX|780][LocationY|22]')
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'LoadSaturdayDuty';

UPDATE dbo.MESTxnObjectMethod
SET    UIStyle = REPLACE(@base, N'[LocationY|22]', N'[LocationX|890][LocationY|22]')
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'LoadEarlyShift';

UPDATE dbo.MESTxnObjectMethod
SET    IsHidden = 0,
       UIStyle = REPLACE(@base, N'[LocationY|22]', N'[LocationX|1000][LocationY|22]')
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'AddScheduleRow';

UPDATE dbo.MESTxnObjectMethod
SET    IsHidden = 0,
       UIStyle = REPLACE(@base, N'[LocationY|22]', N'[LocationX|1110][LocationY|22]')
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'DeleteScheduleRow';

UPDATE dbo.MESTxnObjectMethod
SET    UIStyle = REPLACE(@base, N'[LocationY|22]', N'[LocationX|1220][LocationY|22]')
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'SaveSchedule';

UPDATE dbo.MESTxnObjectMethod
SET    UIStyle = REPLACE(@base, N'[LocationY|22]', N'[LocationX|1330][LocationY|22]')
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'PushSchedule';

PRINT N'>> 六个按钮已排布：780 / 890 / 1000 / 1110 / 1220 / 1330';

SELECT RTRIM(MESTxnObjectMethodName) AS MethodName,
       IsHidden,
       RTRIM(ISNULL(UIStyle, N'')) AS UIStyle
FROM   dbo.MESTxnObjectMethod WITH(NOLOCK)
WHERE  MESTxnObjectId = @oid
  AND  MESTxnObjectMethodName IN (N'LoadSaturdayDuty', N'LoadEarlyShift', N'AddScheduleRow',
                                  N'DeleteScheduleRow', N'SaveSchedule', N'PushSchedule')
ORDER BY MethodSequence;
GO
