-- 回滚：删除用户编码组「SKD成品订单完成邮件收件人」及其子项
SET NOCOUNT ON;

DECLARE @ParentId CHAR(12) = N'';

SELECT TOP 1 @ParentId = UserCodeId
FROM dbo.UserCode
WHERE RTRIM(ISNULL(ParentUserCodeId, N'')) = N''
  AND RTRIM(ISNULL(UserCodeName, N'')) = N'SKD成品订单完成邮件收件人';

IF ISNULL(@ParentId, N'') <> N''
BEGIN
    DELETE FROM dbo.UserCode WHERE ParentUserCodeId = @ParentId;
    DELETE FROM dbo.UserCode WHERE UserCodeId = @ParentId;
    SELECT @@ROWCOUNT AS DeletedRows;
END;
