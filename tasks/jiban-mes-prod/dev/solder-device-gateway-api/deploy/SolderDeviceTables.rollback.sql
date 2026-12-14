-- =============================================
-- 回滚：删除本次发布新建的锡膏设备网关配套表
-- 生成时间：2026-12-11
-- ⚠️ 删除动作没有库 MCP 执行入口，本脚本交由管理员在正式库自行执行
-- ⚠️ 执行前先备份留痕数据：
--    SELECT * INTO SolderDeviceApiLog_bak_2026 FROM dbo.SolderDeviceApiLog;
--    SELECT * INTO SolderDeviceErrorCode_bak_2026 FROM dbo.SolderDeviceErrorCode;
-- =============================================

-- 先删依赖序列，再删表
DROP SEQUENCE IF EXISTS dbo.SolderDeviceApiLog_PK;
GO

DROP TABLE IF EXISTS dbo.SolderDeviceApiLog;
GO

DROP TABLE IF EXISTS dbo.SolderDeviceErrorCode;
GO

-- 回滚后如需恢复原过程定义，另见：
--   API_UploadSolderData.rollback.sql     （正式库现网定义，2026-12-11 取自正式库）
--   API_GetSolderData.prod.rollback.sql   （正式库现网定义，2026-12-11 取自正式库）
