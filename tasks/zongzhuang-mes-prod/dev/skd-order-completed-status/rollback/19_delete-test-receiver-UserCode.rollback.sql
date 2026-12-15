-- 回滚：恢复测试收件人 zhuozhenyu@szmtc.com.cn 到用户编码组「SKD成品订单完成邮件收件人」下
SET NOCOUNT ON;

DECLARE @ParentId CHAR(12) = N'';
DECLARE @ChildId CHAR(12) = N'';
DECLARE @Rc INT = 0;

SELECT TOP 1 @ParentId = UserCodeId
FROM dbo.UserCode
WHERE RTRIM(ISNULL(ParentUserCodeId, N'')) = N''
  AND RTRIM(ISNULL(UserCodeName, N'')) = N'SKD成品订单完成邮件收件人';

IF ISNULL(@ParentId, N'') <> N''
   AND NOT EXISTS (SELECT 1 FROM dbo.UserCode
                   WHERE ParentUserCodeId = @ParentId
                     AND RTRIM(ISNULL(UserCodeName, N'')) = N'zhuozhenyu@szmtc.com.cn')
BEGIN
    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'UserCode', @PKID = @ChildId OUTPUT;

    IF @Rc = 0 AND ISNULL(LTRIM(RTRIM(@ChildId)), N'') <> N''
        INSERT INTO dbo.UserCode
            (UserCodeId, UserCodeName, UserCodeDescription, Protected, ParentUserCodeId, CreateDate, Divisionid, CreateUserId)
        VALUES
            (@ChildId, N'zhuozhenyu@szmtc.com.cn', N'卓镇宇', 0, @ParentId, GETDATE(), '', '');
END;
