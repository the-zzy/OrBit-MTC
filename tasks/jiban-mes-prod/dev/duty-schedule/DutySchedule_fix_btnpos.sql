-- =============================================
-- 需求：值班/早班排班维护页（基板正式库 jiban-mes-prod）
-- 修复：四个按钮位置重叠（截图里【保存】【推送】被两个「读取」按钮盖住）
-- 排布：读取周六值班 1200 / 读取每月早班 1310 / 保存 1420 / 推送 1530
-- 幂等：可重跑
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

UPDATE dbo.MESTxnObjectMethod
SET    UIStyle = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|1200][LocationY|22][SizeHeight|28][SizeWidth|100][ForeColor|ControlText]'
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'LoadSaturdayDuty';

UPDATE dbo.MESTxnObjectMethod
SET    UIStyle = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|1310][LocationY|22][SizeHeight|28][SizeWidth|100][ForeColor|ControlText]'
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'LoadEarlyShift';

UPDATE dbo.MESTxnObjectMethod
SET    UIStyle = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|1420][LocationY|22][SizeHeight|28][SizeWidth|100][ForeColor|ControlText]'
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'SaveSchedule';

UPDATE dbo.MESTxnObjectMethod
SET    UIStyle = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|1530][LocationY|22][SizeHeight|28][SizeWidth|100][ForeColor|ControlText]'
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'PushSchedule';

PRINT N'>> 四个按钮位置已分开：1200 / 1310 / 1420 / 1530';

SELECT RTRIM(MESTxnObjectMethodName) AS MethodName,
       RTRIM(ISNULL(UIStyle, N'')) AS UIStyle
FROM   dbo.MESTxnObjectMethod WITH(NOLOCK)
WHERE  MESTxnObjectId = @oid
  AND  MESTxnObjectMethodName IN (N'LoadSaturdayDuty', N'LoadEarlyShift', N'SaveSchedule', N'PushSchedule')
ORDER BY MethodSequence;
GO
