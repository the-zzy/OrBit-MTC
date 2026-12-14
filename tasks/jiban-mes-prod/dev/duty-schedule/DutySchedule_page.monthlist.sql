-- =============================================
-- 需求：值班/早班排班维护页（基板正式库 jiban-mes-prod）
-- 增量：月份参数 DutyMonth 挂动态值列表（上个月 / 这个月 / 下个月，按 GETDATE() 算）
-- 依赖：先执行 proc/DutyMonth_ViewList.sql
-- 幂等：可重跑
-- =============================================

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

IF OBJECT_ID(N'dbo.DutyMonth_ViewList', N'P') IS NULL
BEGIN
    RAISERROR(N'库内没有过程 DutyMonth_ViewList，请先执行 proc/DutyMonth_ViewList.sql', 16, 1);
    RETURN;
END;

DECLARE @oid CHAR(12) = N'';
SELECT @oid = RTRIM(MESTxnObjectId) FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = N'DutySchedule';

IF @oid = N''
BEGIN
    RAISERROR(N'找不到事务对象 DutySchedule，未执行', 16, 1);
    RETURN;
END;

UPDATE dbo.MESTxnObjectParameter
SET    DataType = N'C',
       IsValueListUsage = 1,
       ValueList = N'DutyMonth_ViewList',
       LinkToValueListParameter = N''
WHERE  MESTxnObjectId = @oid AND TxnParameterName = N'DutyMonth';

PRINT N'>> 参数 DutyMonth 已挂值列表 DutyMonth_ViewList（上个月 / 这个月 / 下个月）';

-- 提示文案：值列表已给出格式，不用再写「格式 2026-12」
EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'DutyMonth', @Text1 = N'Duty Month', @Text2 = N'月份',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

GO
