-- =====================================================================
-- 回滚：删除 dbo.SKDOrderInfo.CompleteTime 列（会丢弃已记录的时间）
-- =====================================================================
IF COL_LENGTH(N'dbo.SKDOrderInfo', N'CompleteTime') IS NOT NULL
BEGIN
    ALTER TABLE dbo.SKDOrderInfo DROP COLUMN CompleteTime;
END;
