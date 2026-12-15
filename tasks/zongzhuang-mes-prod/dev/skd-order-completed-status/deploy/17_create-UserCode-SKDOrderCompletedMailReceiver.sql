-- =====================================================================
-- 总装 SKD：新增用户编码组「SKD成品订单完成邮件收件人」
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 对象：dbo.UserCode（新增父节点 + 初始收件人子项）
--
-- 说明：
--   父节点「SKD成品订单完成邮件收件人」，子项的 UserCodeName 填收件邮箱，
--   客户可在用户编码维护界面直接增删子项来维护收件人。
--   初始子项：zhuozhenyu@szmtc.com.cn（卓镇宇）
-- 回滚：rollback/17_create-UserCode-SKDOrderCompletedMailReceiver.rollback.sql
-- =====================================================================
SET NOCOUNT ON;

DECLARE @ParentId CHAR(12) = N'';
DECLARE @ChildId CHAR(12) = N'';
DECLARE @Rc INT = 0;

SELECT TOP 1 @ParentId = UserCodeId
FROM dbo.UserCode WITH (NOLOCK)
WHERE RTRIM(ISNULL(ParentUserCodeId, N'')) = N''
  AND RTRIM(ISNULL(UserCodeName, N'')) = N'SKD成品订单完成邮件收件人'
ORDER BY UserCodeId;

IF ISNULL(LTRIM(RTRIM(@ParentId)), N'') = N''
BEGIN
    SET @ParentId = N'';
    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'UserCode', @PKID = @ParentId OUTPUT;

    IF @Rc <> 0 OR ISNULL(LTRIM(RTRIM(@ParentId)), N'') = N''
    BEGIN
        RAISERROR(N'取号失败：父节点 UserCodeId 未生成', 16, 1);
        RETURN;
    END;

    INSERT INTO dbo.UserCode
        (UserCodeId, UserCodeName, UserCodeDescription, Protected, ParentUserCodeId, CreateDate, Divisionid, CreateUserId)
    VALUES
        (@ParentId, N'SKD成品订单完成邮件收件人',
         N'子项的用户编码名称填收件邮箱，说明填姓名/备注。SKD成品订单完成邮件按该组邮箱发送。',
         0, '            ', GETDATE(), '', '');
END;

IF NOT EXISTS (SELECT 1
               FROM dbo.UserCode WITH (NOLOCK)
               WHERE ParentUserCodeId = @ParentId
                 AND RTRIM(ISNULL(UserCodeName, N'')) = N'zhuozhenyu@szmtc.com.cn')
BEGIN
    SET @ChildId = N'';
    EXEC @Rc = dbo.SysGetObjectPKId @ObjectId = '', @ObjectName = N'UserCode', @PKID = @ChildId OUTPUT;

    IF @Rc <> 0 OR ISNULL(LTRIM(RTRIM(@ChildId)), N'') = N''
    BEGIN
        RAISERROR(N'取号失败：子项 UserCodeId 未生成', 16, 1);
        RETURN;
    END;

    INSERT INTO dbo.UserCode
        (UserCodeId, UserCodeName, UserCodeDescription, Protected, ParentUserCodeId, CreateDate, Divisionid, CreateUserId)
    VALUES
        (@ChildId, N'zhuozhenyu@szmtc.com.cn', N'卓镇宇', 0, @ParentId, GETDATE(), '', '');
END;

SELECT @ParentId AS ParentUserCodeId,
       (SELECT COUNT(*) FROM dbo.UserCode WITH (NOLOCK) WHERE ParentUserCodeId = @ParentId) AS RecipientCount;
