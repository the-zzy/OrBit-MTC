-- =============================================
-- Description:	SMT 套料检查 —— QUMR「套料/物料核对记录查询」页签用的取数入口
-- Remark:		薄包装：把页签已有的条件名（DateFrom / DateTo / MOName）转成
--				PDA_SMTKittingLogQueryDoMethod 的参数（BeginDate / EndDate / MOName），
--				其余逻辑、必填校验、口径全部走原过程，不重复实现。
--				只读，不写库。
-- =============================================

IF OBJECT_ID(N'dbo.Query_SMTKittingAuditDoMethod', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.Query_SMTKittingAuditDoMethod AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[Query_SMTKittingAuditDoMethod]
    @I_Sender NVARCHAR(200) = '' ,
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT ,
    @I_LanguageId CHAR(1) = '1' ,
    @I_PlugInCommand VARCHAR(5) = '' ,
    @I_OrBitUserId CHAR(12) = '' ,
    @I_OrBitUserName NVARCHAR(100) = '' ,
    @I_ResourceId CHAR(12) = '' ,
    @I_ResourceName NVARCHAR(100) = '' ,
    @I_PKid CHAR(12) = '' ,
    @I_ParentPKId CHAR(12) = '' ,
    @I_Parameter NVARCHAR(100) = '' ,
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @DateFrom DATETIME = '' ,                     --开始日期（页签条件名），必填
    @DateTo DATETIME = '' ,                       --结束日期，留空 = 今天
    @MOName NVARCHAR(50) = ''                    --工单号，空 = 全部
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = '';
        SET @I_ExceptionFieldName = '';

        DECLARE @rc INT = 0;

        EXEC @rc = dbo.PDA_SMTKittingLogQueryDoMethod
             @I_Sender = @I_Sender,
             @I_ReturnMessage = @I_ReturnMessage OUTPUT,
             @I_ExceptionFieldName = @I_ExceptionFieldName OUTPUT,
             @I_LanguageId = @I_LanguageId,
             @I_PlugInCommand = @I_PlugInCommand,
             @I_OrBitUserId = @I_OrBitUserId,
             @I_OrBitUserName = @I_OrBitUserName,
             @I_ResourceId = @I_ResourceId,
             @I_ResourceName = @I_ResourceName,
             @I_PKid = @I_PKid,
             @I_ParentPKId = @I_ParentPKId,
             @I_Parameter = @I_Parameter,
             @BeginDate = @DateFrom,
             @EndDate = @DateTo,
             @MOName = @MOName;

        IF @rc <> 0
            RETURN -1;

        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog
        (
            ProcName,
            IssueType,
            StepCode,
            Message,
            ErrNumber,
            ErrLine,
            ErrMessage,
            OrBitUserId
        )
        VALUES
        (
            'Query_SMTKittingAuditDoMethod',
            N'SQL_EXCEPTION',
            N'CATCH',
            N'SMT套料检查管控记录查询异常',
            @ErrNum,
            @ErrLine,
            @ErrMsg,
            @I_OrBitUserId
        );

        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;
GO
