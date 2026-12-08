-- PDOT 网关回滚（数码正式库 shuma-mes-prod）
-- 回滚后恢复到「无 APIBP_PDOT* 过程、无本次新建日志表」的基线状态。
DROP PROCEDURE IF EXISTS dbo.APIBP_PDOTOperate;
GO
DROP PROCEDURE IF EXISTS dbo.APIBP_PDOTInitQuery;
GO
-- 本次发布新建的异常日志表；数码正式库原先没有此表，回滚时一并删除。
-- 若表内已有业务日志，先备份再删。
DROP TABLE IF EXISTS dbo.SqlProcedureIssueLog;
GO
