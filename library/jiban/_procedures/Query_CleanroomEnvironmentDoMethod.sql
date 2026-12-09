-- =============================================
-- Author:		<Wang RT>
-- Create date: <2024-01-01>
-- Description:	工单发料撤销扫描
-- =============================================
CREATE PROCEDURE [dbo].[Query_CleanroomEnvironmentDoMethod]
    @I_Sender NVARCHAR(200) = '' , --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = '' , 		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @StartDate DATETIME = NULL ,
    @EndDate DATETIME = NULL
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    IF ISNULL(@StartDate, '') = '' OR ISNULL(@EndDate, '') = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:起始时间与截止时间不能为空！';
        RETURN -1;
    END;

    IF @I_Sender = 'Cleanroom Environment Record Query'
    BEGIN
        SELECT  Temp AS '温度(℃)', Humi AS '湿度(%RH)', Dew AS '露点温度(℃)', Pressure AS '压差(Pa)', P03um AS '≥0.3μm颗粒物浓度',
                P05um AS '≥0.5μm颗粒物浓度', P10um AS '≥1.0μm颗粒物浓度', P25um AS '≥2.5μm颗粒物浓度', P50um AS '≥5.0μm颗粒物浓度',
                P100um AS '≥10μm颗粒物浓度', CreateTime
        FROM    dbo.CleanerMonitor
        WHERE   CreateTime >= @StartDate AND CreateTime < @EndDate + 1;

		RETURN 0;
    END;

    RETURN 0;

END;

