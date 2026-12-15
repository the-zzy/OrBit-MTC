-- 回滚 DutySchedule_page.editmode.sql：恢复按钮配置到改造前（btnpos3 状态）
SET NOCOUNT ON;

DECLARE @oid CHAR(12) = N'';
SELECT @oid = RTRIM(MESTxnObjectId) FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = N'DutySchedule';

IF @oid <> N''
BEGIN
    DECLARE @base NVARCHAR(400) = N'[ImageSizeWidth|16][ImageSizeHeight|16][Font|微软雅黑, 9pt][LocationY|22][SizeHeight|28][SizeWidth|100][ForeColor|ControlText]';

    UPDATE dbo.MESTxnObjectMethod
    SET    IsHidden = 0,
           UIStyle = REPLACE(@base, N'[LocationY|22]', N'[LocationX|780][LocationY|22]')
    WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'LoadSaturdayDuty';

    UPDATE dbo.MESTxnObjectMethod
    SET    IsHidden = 0,
           UIStyle = REPLACE(@base, N'[LocationY|22]', N'[LocationX|890][LocationY|22]')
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
    SET    IsHidden = 0,
           UIStyle = REPLACE(@base, N'[LocationY|22]', N'[LocationX|1220][LocationY|22]')
    WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'SaveSchedule';

    UPDATE dbo.MESTxnObjectMethod
    SET    IsHidden = 0,
           UIStyle = REPLACE(@base, N'[LocationY|22]', N'[LocationX|1330][LocationY|22]')
    WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'PushSchedule';

    -- 删掉本次新增的 EditSchedule 方法行（按名称定位到本次创建的 1 行）
    DELETE FROM dbo.MESTxnObjectMethod
    WHERE  MESTxnObjectId = @oid AND MESTxnObjectMethodName = N'EditSchedule';
END;
GO
