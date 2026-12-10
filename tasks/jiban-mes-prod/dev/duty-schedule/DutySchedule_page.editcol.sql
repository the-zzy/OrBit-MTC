-- =============================================
-- 需求：值班/早班排班维护页（基板正式库 jiban-mes-prod）
-- 增量：隐藏 AddScheduleRow / DeleteScheduleRow 两个按钮（改由网格「编辑」列替代）
-- 原因：用户要求「添加编辑列，替代新增和删除」。两个网格末尾各加一列 EditAction
--       （Style = EditButton），点行内按钮弹窗改这一行，弹窗里可删除；
--       底部新增行点「编辑」按钮 = 新增。
--       脚本已不再处理这两个按钮名，方法行保留但隐藏（回滚时仍可删）。
-- 幂等：可重跑
-- =============================================

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @oid CHAR(12) = N'';
SELECT @oid = RTRIM(MESTxnObjectId) FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = N'DutySchedule';

IF @oid = N''
BEGIN
    RAISERROR(N'找不到事务对象 DutySchedule，未执行', 16, 1);
    RETURN;
END;

UPDATE dbo.MESTxnObjectMethod
SET    IsHidden = 1
WHERE  MESTxnObjectId = @oid
  AND  MESTxnObjectMethodName IN (N'AddScheduleRow', N'DeleteScheduleRow');

PRINT N'>> 按钮 AddScheduleRow / DeleteScheduleRow 已隐藏（由网格「编辑」列替代）';

GO
