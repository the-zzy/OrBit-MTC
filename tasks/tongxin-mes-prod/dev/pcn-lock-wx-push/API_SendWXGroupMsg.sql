-- =============================================
-- Description: 企业微信群机器人消息推送（文本 + @指定工号）
-- Remark: 2026-12-01 由「基板 jiban-mes-prod」迁移到「通信正式 tongxin-mes-prod」。
--        通信侧 AUPS（组装上线扫描）原先只有 API_SendWXGroupImage（图片表格、不能 @ 人），
--        本过程补齐「群消息 + @ 工号」能力。
--        依赖：dbo.Interface_CallAPIService（通信库已有，签名一致）。
--        调用示例：
--            EXEC dbo.API_SendWXGroupMsg
--                 @Key = '<群机器人Key>',
--                 @Msg = N'消息内容',
--                 @Workcode = '1003214',
--                 @Type = 'text',
--                 @ReturnMessage = @Msg OUTPUT;
-- =============================================

IF OBJECT_ID(N'dbo.API_SendWXGroupMsg', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.API_SendWXGroupMsg AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[API_SendWXGroupMsg]
    @Key VARCHAR(100) = '',          --群机器人Key
    @Msg NVARCHAR(MAX) = '',         --消息内容
    @Workcode VARCHAR(500) = '',     --需要@的用户工号,以逗号分开
    @Type VARCHAR(10) = '',          --消息格式，默认text
    @ReturnMessage NVARCHAR(100) = '' OUTPUT
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        DECLARE @I_ReturnMessage NVARCHAR(MAX);
        DECLARE @SystemType INT;
        DECLARE @Url NVARCHAR(MAX);
        DECLARE @Auth NVARCHAR(10);
        DECLARE @Json NVARCHAR(MAX);
        DECLARE @ReqMethod NVARCHAR(10);
        DECLARE @ReturnJson NVARCHAR(MAX);
        DECLARE @state BIT;

        --SET @SystemType = 0; --设置系统类型
        SET @SystemType = 1; --设置系统类型
        --SET @Url = 'http://172.16.8.220:8021/api/system/qms/save_inspection'; --设置调用地址
        SET @Url = 'http://172.16.8.220:8021/api/system/oa/qywx_bot/sendmsg'; --设置调用地址
        SET @Auth = 'token'; --设置认证方式
        SET @Json = ''; --设置调用的 Json
        SET @ReqMethod = 'POST'; --设置调用方式
        SET @Key = 'https://qyapi.weixin.qq.com/cgi-bin/webhook/send?key=' + @Key;

        SET @Json = (
            SELECT
                @Key AS webhook,
                @Msg AS content,
                @Workcode AS workcode,
                @Type AS type
            FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER
        )

        EXEC [dbo].[Interface_CallAPIService]
            @I_ReturnMessage = @I_ReturnMessage OUTPUT,
            @SystemType = @SystemType,
            @Url = @Url,
            @Auth = @Auth,
            @Headers = '',
            @Json = @Json,
            @DataSourceId = '',
            @ReqMethod = @ReqMethod,
            @ReturnJson = @ReturnJson OUTPUT

        SELECT @state = state, @ReturnMessage = msg
        FROM OPENJSON(@ReturnJson)
        WITH (
            state BIT '$.state',
            errcode INT '$.errcode',
            msg NVARCHAR(MAX) '$.msg',
            transactionId NVARCHAR(50) '$.transactionId'
        )

        IF ISNULL(@state, 0) = 0
        BEGIN
            RETURN -1;
        END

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
            N'API_SendWXGroupMsg',
            N'SQL_EXCEPTION',
            N'CATCH',
            N'企业微信群消息推送异常',
            @ErrNum,
            @ErrLine,
            @ErrMsg,
            NULL
        );

        SET @ReturnMessage = N'ServerMessage:' + @ErrMsg;
        RETURN -1;
    END CATCH
END;
GO
