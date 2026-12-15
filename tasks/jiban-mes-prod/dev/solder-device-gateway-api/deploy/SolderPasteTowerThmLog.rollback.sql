-- 回滚：删除锡膏塔温湿度记录表与序列（2026-12-15）
IF OBJECT_ID(N'dbo.SolderPasteTowerThmLog', N'U') IS NOT NULL
    DROP TABLE dbo.SolderPasteTowerThmLog;
GO

IF OBJECT_ID(N'dbo.SolderPasteTowerThmLog_PK', N'SO') IS NOT NULL
    DROP SEQUENCE dbo.SolderPasteTowerThmLog_PK;
GO
