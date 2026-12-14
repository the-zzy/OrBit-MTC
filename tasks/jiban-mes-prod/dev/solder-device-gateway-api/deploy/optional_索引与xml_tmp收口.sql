-- =============================================
-- 可选优化脚本（2026-12-11）—— 不属于功能必需项，单独评估后再执行
-- =============================================

-- ------------------------------------------------------------
-- A. AccessoryStir 条码索引
--    现状：AccessoryStir 约 29.9 万行，只有 AccessoryStirId 聚簇主键，
--          「已经搅拌」判断按 AccessoryBarcodeScan 查会全表扫。
--    人工链路 Txn_AccessoryStirDoMethod 也是同样写法（历史包袱）。
-- ------------------------------------------------------------
IF NOT EXISTS ( SELECT 1 FROM sys.indexes
                WHERE object_id = OBJECT_ID(N'dbo.AccessoryStir')
                  AND name = N'IX_AccessoryStir_AccessoryBarcodeScan' )
    CREATE NONCLUSTERED INDEX IX_AccessoryStir_AccessoryBarcodeScan
        ON dbo.AccessoryStir (AccessoryBarcodeScan, IsCancel)
        INCLUDE (CreateDate, WorkcenterId, ProductId);
GO

-- ------------------------------------------------------------
-- B. xml_tmp 收口
--    现状：xml_tmp 约 324 万行 / 10 GB，只有 ID 聚簇主键，CreateDate 无索引。
--    两个 API 过程每次调用都往这里插一行 LOB 报文；按时间清理只能全表扫。
--
-- B1. 建 CreateDate 索引（清理脚本依赖它）
-- ------------------------------------------------------------
IF NOT EXISTS ( SELECT 1 FROM sys.indexes
                WHERE object_id = OBJECT_ID(N'dbo.xml_tmp')
                  AND name = N'IX_xml_tmp_CreateDate' )
    CREATE NONCLUSTERED INDEX IX_xml_tmp_CreateDate
        ON dbo.xml_tmp (CreateDate);
GO

-- ------------------------------------------------------------
-- B2. 清理脚本（由人工执行，先备份再跑；保留天数按现场要求调整）
--     DELETE 只清报文留档，不动任何业务表。
--     建议：先归档到备份表，再删；或直接删（xmlcol 为原始报文，业务数据已在
--     Accessory* 表和 SolderDeviceApiLog 表里）。
-- ------------------------------------------------------------
/*
DELETE FROM dbo.xml_tmp
WHERE CreateDate < DATEADD(DAY, -90, GETDATE());

-- 归档再删（更稳，代价是多一份存储）：
SELECT xmlcol, TriggerProcedure, CreateDate
INTO dbo.xml_tmp_Archive
FROM dbo.xml_tmp
WHERE CreateDate < DATEADD(DAY, -90, GETDATE());

DELETE FROM dbo.xml_tmp
WHERE CreateDate < DATEADD(DAY, -90, GETDATE());
*/
GO

-- ------------------------------------------------------------
-- B3. 备选方案：报文留痕迁到窄表后，两个 API 过程不再写 xml_tmp
--     本期未采用 —— monitor/10-拉取请求报文.sql 依赖 xml_tmp 取现场样本，
--     直接停写会打断监控链路。窄表 dbo.SolderDeviceApiLog 已同步留痕，
--     后续确认监控脚本改造后再切换。
-- ------------------------------------------------------------
