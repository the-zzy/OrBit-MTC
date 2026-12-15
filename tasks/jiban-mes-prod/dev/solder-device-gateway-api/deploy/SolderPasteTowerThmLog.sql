-- =============================================
-- 锡膏塔温湿度记录表（2026-12-15）
-- 来源：API_UploadSolderData action = SolderPasteTowerThmMonitor
-- 报文示例：
--   {"action":"SolderPasteTowerThmMonitor","data":{"location":"TT01","sn":"","stage":"A1",
--    "station":"F138","systemId":"1","userId":"2","SoldeTemp":"23.9","SoldeHum":"50.5","ClodTemp":"3.2"},
--    "language":2,"requestTime":0,"userId":"2"}
-- 字段按设备原文拼写解析（SoldeTemp / SoldeHum / ClodTemp），同时兼容 SolderTemp / SolderHum / ColdTemp
-- 可重复执行
-- =============================================

IF OBJECT_ID(N'dbo.SolderPasteTowerThmLog', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.SolderPasteTowerThmLog
    (
        ThmLogId       CHAR(12)       NOT NULL,
        DeviceLocation NVARCHAR(50)   NULL,       -- data.location（如 TT01）
        DeviceStation  NVARCHAR(50)   NULL,       -- data.station（如 F138）
        DeviceStage    NVARCHAR(50)   NULL,       -- data.stage（如 A1）
        SystemId       NVARCHAR(50)   NULL,       -- data.systemId
        OperatorNo     NVARCHAR(50)   NULL,       -- 报文 userId
        SolderTemp     DECIMAL(18,2)  NULL,       -- data.SoldeTemp 常温温度
        SolderHum      DECIMAL(18,2)  NULL,       -- data.SoldeHum 常温湿度
        ColdTemp       DECIMAL(18,2)  NULL,       -- data.ClodTemp 冷藏温度
        EventTime      DATETIME       NULL,       -- 报文 requestTime；为 0 或空时取服务器时间
        CreateDate     DATETIME       NOT NULL CONSTRAINT DF_SolderPasteTowerThmLog_CreateDate DEFAULT GETDATE(),
        CONSTRAINT PK_SolderPasteTowerThmLog PRIMARY KEY CLUSTERED (ThmLogId)
    );

    CREATE INDEX IX_SolderPasteTowerThmLog_Location_EventTime
        ON dbo.SolderPasteTowerThmLog (DeviceLocation, EventTime);
END;
GO

IF OBJECT_ID(N'dbo.SolderPasteTowerThmLog_PK', N'SO') IS NULL
    CREATE SEQUENCE dbo.SolderPasteTowerThmLog_PK
        AS BIGINT START WITH 1 INCREMENT BY 1 MINVALUE 1 MAXVALUE 9223372036854775807 CACHE 10;
GO
