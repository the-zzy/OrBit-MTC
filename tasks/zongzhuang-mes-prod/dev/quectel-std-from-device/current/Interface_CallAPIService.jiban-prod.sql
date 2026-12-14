
/*

DECLARE @I_ReturnMessage NVARCHAR(MAX) = '';
DECLARE @I_ReturnJson NVARCHAR(MAX) = '';
DECLARE @I_Return_value INT = 0;
EXEC @I_Return_value = dbo.Interface_CallAPIService
    @I_ReturnMessage = @I_ReturnMessage OUTPUT ,
	@SystemType = 1,
    @Url = N'http://172.16.8.220:8021/api/system/qywx/send_msg' , -- nvarchar(max)
    @Auth = N'token' , -- nvarchar(50)
    @Json = N'{ "workcode":"1001942", "content":"测试", "agentid":"0" }' , -- nvarchar(max)
    @ReqMethod = N'POST' , -- nvarchar(50)
    @ReturnJson = @I_ReturnJson OUTPUT;
SELECT  @I_Return_value, @I_ReturnMessage, @I_ReturnJson;

*/
-- =============================================
-- Author:		<Wang RT>
-- Create Date: <2023-01-14>
-- Description:	调用API接口
-- =============================================
CREATE PROCEDURE Interface_CallAPIService
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,
    @SystemType INT = -1 ,				--0测试机，1正式机，2开发机
    @Url NVARCHAR(200) = '' ,			--调用地址
    @Auth NVARCHAR(10) = '' ,			--认证方式token、appkey
    @Headers NVARCHAR(500) = '' ,		--请求头headers
    @DataSourceId NVARCHAR(10) = '' ,	--数据源ID
    @ReqMethod NVARCHAR(10) = '' ,		--调用方式POST、GET、...
    @Json NVARCHAR(MAX) = '' ,			--调用的Json
    @ReturnJson NVARCHAR(MAX) = '' OUTPUT --返回的json
AS
BEGIN
	
    DECLARE @token NVARCHAR(MAX) = '';	--调用的token
    DECLARE @appkey NVARCHAR(MAX) = '';	--统一使用admin01账号对应appkey
    DECLARE @UrlPre NVARCHAR(MAX) = '';
    DECLARE @TransactionId NVARCHAR(30) = '';
    DECLARE @StartTime DATETIME = GETDATE();
    DECLARE @EndTime DATETIME = NULL;
	
    IF @SystemType NOT IN ( 0, 1, 2 )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:字段[SystemType]请填入[0测试机，1正式机，2开发机]！';
        RETURN -1;
    END;

    IF @SystemType = 0
    BEGIN
        SET @UrlPre = 'https://172.16.8.126:8020';
        SET @appkey = '63773952f99f6978deaa7d02';
    END;

    IF @SystemType = 1
    BEGIN
        SET @UrlPre = 'http://172.16.8.220:8021';
        SET @appkey = '63773952f99f6978deaa7d02';
    END;

    IF @SystemType = 2
    BEGIN
        SET @UrlPre = 'http://172.16.8.105:8020';
        SET @appkey = '63773952f99f6978deaa7d02';
    END;

    IF ISNULL(@ReqMethod, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:调用方式为必填项！';
        RETURN -1;
    END;

    IF ISNULL(@Auth, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:认证方式为必填项！';
        RETURN -1;
    END;

    IF ISNULL(@Json,'') <> '' AND ISJSON(@Json) = 0
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:传入的非Json格式！';
        RETURN -1;
    END;

    IF CHARINDEX('https://szapi.szmtc.com.cn', @Url) > 0
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:请使用内网地址调用！';
        RETURN -1;
    END;

    IF CHARINDEX(LEFT(@UrlPre, 20), @Url) = 0 AND @Url NOT IN ( 'http://172.16.8.68/oa/google/getToken', 'http://172.16.8.68/oa/google/upload' )
    BEGIN
	PRINT  LEFT(@UrlPre, 20)
	PRINT  @url
        SET @I_ReturnMessage = 'ServerMessage:Url地址与系统不符，请检查！';
        RETURN -1;
    END;

    IF @Auth = 'appkey'
    BEGIN
        SET @Headers = IIF(@Headers <> '', @Headers + ';', @Headers) + 'appkey=' + @appkey;
    END;

    IF @Auth = 'token'
    BEGIN
        IF EXISTS ( SELECT  1
                    FROM    dbo.SysParameter
                    WHERE   ParameterName = '[API_Token]' AND ParameterValue = '兆驰接口平台Token' AND ModifyDate > DATEADD(MINUTE,
                                                                                                        -90, GETDATE()) )
        BEGIN
            SELECT  @token = ParameterValueEx
            FROM    dbo.SysParameter
            WHERE   ParameterName = '[API_Token]' AND ParameterValue = '兆驰接口平台Token';
        END;
        ELSE
        BEGIN
            SET @UrlPre = @UrlPre + '/api/rest/core/auth/login';

            SET @ReturnJson = '';
            EXEC @ReturnJson = dbo.MESCallHelperHttp_ExecRequest
                @url = @UrlPre , -- nvarchar(500)
                @reqData = N'{"userName":"admin01","password":"Admin_01"}' , -- nvarchar(max)
                @headers = N'' , -- nvarchar(max)
                @reqMethod = N'POST';-- nvarchar(50)

            IF ISJSON(@ReturnJson) = 1
            BEGIN
                SELECT  @token = Value
                FROM    OPENJSON(@ReturnJson)
                WHERE   [Key] = 'identitytoken';

                IF ISNULL(@token,'') <> ''
				BEGIN
					UPDATE  dbo.SysParameter
					SET     ParameterValueEx = @token, ModifyDate = GETDATE()
					WHERE   ParameterName = '[API_Token]' AND ParameterValue = '兆驰接口平台Token';
				END;
            END;
        END;

        IF ISNULL(@token, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:获取Token失败，请检查！';
            RETURN -1;
        END;

        SET @Headers = IIF(@Headers <> '', @Headers + ';', @Headers) + 'identitytoken=' + @token;
    END;

    IF @DataSourceId <> ''
    BEGIN
        SET @Headers = IIF(@Headers <> '', @Headers + ';', @Headers) + 'datasourceid=' + @DataSourceId;
    END;

	--PRINT @Json

    SET @ReturnJson = '';
    EXEC @ReturnJson = dbo.MESCallHelperHttp_ExecRequest
        @url = @url , -- nvarchar(max)
        @reqData = @Json , -- nvarchar(max)
        @headers = @headers , -- nvarchar(max)
        @reqMethod = @reqMethod; -- nvarchar(50)

    IF ISJSON(@ReturnJson) = 1
    BEGIN
        SELECT  @TransactionId = Value
        FROM    OPENJSON(@ReturnJson)
        WHERE   [Key] = 'transactionId';
    END;

    SET @EndTime = GETDATE();

    IF EXISTS ( SELECT  ars.role_desc
                FROM    sys.dm_hadr_availability_replica_states ars
                WHERE   ars.is_local = 1 AND ars.role_desc = 'PRIMARY' )
    BEGIN
        INSERT  INTO dbo.Interface_CallAPIServiceLog ( SystemType, Auth, ReqMethod, DataSourceId, Url, Headers, Json,
                                                       ReturnJson, TransactionId, ExecutionTime, CreateDate )
        VALUES  ( @SystemType, @Auth, @ReqMethod, @DataSourceId, LEFT(@Url, 200), LEFT(@Headers, 200), @Json,
                  @ReturnJson, @TransactionId, DATEDIFF(MILLISECOND, @StartTime, @EndTime), GETDATE() );
    END;

    RETURN 0;

END;


