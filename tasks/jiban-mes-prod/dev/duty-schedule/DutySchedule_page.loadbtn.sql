-- =============================================
-- 需求：值班/早班排班维护页（基板正式库 jiban-mes-prod）
-- 增量：两个查询方法改成可见按钮 + 页签激活自动执行
-- 原因：2026-12-11 现场反馈「网格依旧空白、无法编辑」。月份下拉已生效（页面配置在读），
--       说明客户端没把 Load 的结果集刷进网格，之前全靠脚本 RunMethod 撑着。
--       改成可见按钮（客户端原生按钮 → 跑过程 → 按 RefreshGridParameter 刷网格），
--       并开 IsAutoRunWhenTabActive，脚本编不过也不影响出数据。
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

-- 查询周六值班（可见按钮，页签激活时自动跑）
UPDATE dbo.MESTxnObjectMethod
SET    IsHidden = 0,
       IsAutoRunWhenTabActive = 1,
       ButtonPicture = N'',
       RefreshGridParameter = N'SaturdayDutyGrid',
       SQLDoTxn = N'Txn_SaturdayDutyLoad',
       TxnParameter = N'DutyMonth',
       UIStyle = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|1200][LocationY|22][SizeHeight|28][SizeWidth|100][ForeColor|ControlText]'
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'LoadSaturdayDuty';

-- 查询每月早班（可见按钮，页签激活时自动跑）
UPDATE dbo.MESTxnObjectMethod
SET    IsHidden = 0,
       IsAutoRunWhenTabActive = 1,
       ButtonPicture = N'',
       RefreshGridParameter = N'EarlyShiftGrid',
       SQLDoTxn = N'Txn_EarlyShiftLoad',
       TxnParameter = N'DutyMonth',
       UIStyle = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationX|1310][LocationY|22][SizeHeight|28][SizeWidth|100][ForeColor|ControlText]'
WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'LoadEarlyShift';

PRINT N'>> 查询周六值班 / 查询每月早班 已改为可见按钮，并开启页签激活自动执行';

-- 按钮文字
EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'LoadSaturdayDuty', @Text1 = N'Load Saturday Duty', @Text2 = N'查周六值班',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

EXEC dbo.SysTextSaveModuleValue
    @TextModule = N'LoadEarlyShift', @Text1 = N'Load Early Shift', @Text2 = N'查每月早班',
    @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';

GO
