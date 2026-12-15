-- =====================================================================
-- 总装 SKD：删除用户编码组「SKD成品订单完成邮件收件人」下的测试收件人
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 对象：dbo.UserCode（数据删除）
--
-- 说明：只删除 zhuozhenyu@szmtc.com.cn 子项，保留父节点供客户维护自己的收件人。
-- 回滚：rollback/19_delete-test-receiver-UserCode.rollback.sql
-- =====================================================================
SET NOCOUNT ON;

DECLARE @ParentId CHAR(12) = N'';

SELECT TOP 1 @ParentId = UserCodeId
FROM dbo.UserCode
WHERE RTRIM(ISNULL(ParentUserCodeId, N'')) = N''
  AND RTRIM(ISNULL(UserCodeName, N'')) = N'SKD成品订单完成邮件收件人';

IF ISNULL(@ParentId, N'') <> N''
BEGIN
    DELETE FROM dbo.UserCode
    WHERE ParentUserCodeId = @ParentId
      AND RTRIM(ISNULL(UserCodeName, N'')) = N'zhuozhenyu@szmtc.com.cn';

    SELECT @@ROWCOUNT AS DeletedRows;
END;
