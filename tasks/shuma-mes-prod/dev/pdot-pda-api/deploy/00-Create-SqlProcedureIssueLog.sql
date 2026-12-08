-- PDOT 网关异常日志表（数码正式库 shuma-mes-prod）
-- 两个网关过程 APIBP_PDOTInitQuery / APIBP_PDOTOperate 的 CATCH 分支依赖此表；
-- 数码正式库原先没有该表，缺表时异常分支会二次报错，故先建表再部署过程。
-- 结构与总装测试库 dbo.SqlProcedureIssueLog 一致（11 列，SqlProcedureIssueLogId 为 IDENTITY 主键）。
-- 可重复执行：表已存在则跳过。
SET NOCOUNT ON;
GO

IF OBJECT_ID('dbo.SqlProcedureIssueLog', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.SqlProcedureIssueLog
    (
        SqlProcedureIssueLogId BIGINT IDENTITY(1,1) NOT NULL,
        ProcName              NVARCHAR(128) NOT NULL CONSTRAINT DF_SqlProcedureIssueLog_ProcName   DEFAULT (''),
        IssueType             NVARCHAR(40)  NOT NULL CONSTRAINT DF_SqlProcedureIssueLog_IssueType  DEFAULT (''),
        StepCode              NVARCHAR(100) NULL     CONSTRAINT DF_SqlProcedureIssueLog_StepCode   DEFAULT (''),
        Message               NVARCHAR(MAX) NOT NULL CONSTRAINT DF_SqlProcedureIssueLog_Message    DEFAULT (''),
        ErrNumber             INT          NULL,
        ErrLine               INT          NULL,
        ErrMessage            NVARCHAR(MAX) NULL     CONSTRAINT DF_SqlProcedureIssueLog_ErrMessage DEFAULT (''),
        ParamBrief            NVARCHAR(MAX) NULL     CONSTRAINT DF_SqlProcedureIssueLog_ParamBrief DEFAULT (''),
        OrBitUserId           CHAR(12)     NULL     CONSTRAINT DF_SqlProcedureIssueLog_OrBitUserId DEFAULT (''),
        CreateDate            DATETIME     NOT NULL CONSTRAINT DF_SqlProcedureIssueLog_CreateDate  DEFAULT (GETDATE()),
        CONSTRAINT PK_SqlProcedureIssueLog PRIMARY KEY CLUSTERED (SqlProcedureIssueLogId)
    );
END
GO
