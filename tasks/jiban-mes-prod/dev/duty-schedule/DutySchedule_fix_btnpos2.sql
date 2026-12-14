-- =============================================
-- 需求：值班/早班排班维护页（基板正式库 jiban-mes-prod）
-- 修复二：把【保存】【推送】移进面板可视区
--   2026-12-14 现场截图：页面上只看得见【读取周六值班】【读取每月早班】，
--   库里 UIStyle 的 LocationX 是 1200 / 1310 / 1420 / 1530，
--   后两个落在面板可视宽度之外（屏幕右侧看不到），所以点不到。
--   排布：读取周六值班 900 / 读取每月早班 1010 / 保存 1120 / 推送 1230
--   （间距 110，与按钮宽 100 同比例，实测互不重叠）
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
SET    UIStyle = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|900][LocationY|22][SizeHeight|28][SizeWidth|100][ForeColor|ControlText]'
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'LoadSaturdayDuty';

UPDATE dbo.MESTxnObjectMethod
SET    UIStyle = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|1010][LocationY|22][SizeHeight|28][SizeWidth|100][ForeColor|ControlText]'
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'LoadEarlyShift';

UPDATE dbo.MESTxnObjectMethod
SET    UIStyle = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|1120][LocationY|22][SizeHeight|28][SizeWidth|100][ForeColor|ControlText]'
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'SaveSchedule';

UPDATE dbo.MESTxnObjectMethod
SET    UIStyle = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|1230][LocationY|22][SizeHeight|28][SizeWidth|100][ForeColor|ControlText]'
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'PushSchedule';

PRINT N'>> 四个按钮位置已移到可视区：900 / 1010 / 1120 / 1230';

SELECT RTRIM(MESTxnObjectMethodName) AS MethodName,
       RTRIM(ISNULL(UIStyle, N'')) AS UIStyle
FROM   dbo.MESTxnObjectMethod WITH(NOLOCK)
WHERE  MESTxnObjectId = @oid
  AND  MESTxnObjectMethodName IN (N'LoadSaturdayDuty', N'LoadEarlyShift', N'SaveSchedule', N'PushSchedule')
ORDER BY MethodSequence;
GO
