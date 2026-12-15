-- =====================================================================
-- 回滚：删除新建的 dbo.Auto_SKDOrderCompletedSendMail
-- =====================================================================
IF OBJECT_ID(N'dbo.Auto_SKDOrderCompletedSendMail', N'P') IS NOT NULL
    DROP PROCEDURE dbo.Auto_SKDOrderCompletedSendMail;
