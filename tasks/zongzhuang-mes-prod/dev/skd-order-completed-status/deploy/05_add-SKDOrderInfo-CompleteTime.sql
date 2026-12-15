-- =====================================================================
-- 总装 SKD11：SKDOrderInfo 新增「订单完成时间」CompleteTime
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 对象：dbo.SKDOrderInfo
--
-- 用途：记录订单状态置为「已完成(7)」的时间，供统计和邮件推送判断。
-- 幂等：列已存在则跳过。
-- 回滚：rollback/05_add-SKDOrderInfo-CompleteTime.rollback.sql
-- =====================================================================
IF COL_LENGTH(N'dbo.SKDOrderInfo', N'CompleteTime') IS NULL
BEGIN
    ALTER TABLE dbo.SKDOrderInfo ADD CompleteTime DATETIME NULL;
END;
