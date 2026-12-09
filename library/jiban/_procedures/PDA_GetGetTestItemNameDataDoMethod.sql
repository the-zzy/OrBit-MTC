-- =============================================
-- Author:		<谭旭培>
-- Create date: <2024.05.27>
-- Description:	<获取掺沙实验信息>
-- Rev:1.00 
-- =============================================
CREATE PROCEDURE dbo.PDA_GetGetTestItemNameDataDoMethod
    @I_Sender NVARCHAR(200) = '' , --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKid CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(MAX) = '' ,  		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @Operator VARCHAR(20) = '',
	@WorkcenterId CHAR(12) = '',
	@MOId CHAR(12) = '',
	@MOName VARCHAR(50) = '',
	@LotSN VARCHAR(50) = ''

AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	DECLARE @WorkcenterName NVARCHAR(50) = ''
   
    --人员校验
    IF NOT EXISTS ( SELECT 1 FROM dbo.PersonInfo WHERE PersonNumber = @Operator )
    BEGIN
    	SET @I_ReturnMessage = 'ServerMessage:工号无效，请检查！';
        SET @I_ExceptionFieldName = 'Operator';
        RETURN -1;
    END;

	IF ISNULL(@WorkcenterId,'') = ''
	BEGIN
	    SET @I_ReturnMessage = 'ServerMessage:线体选择有误，请检查！';
        SET @I_ExceptionFieldName = 'WorkcenterName';
        RETURN -1;
	END

	IF ISNULL(@MOId,'') = '' AND @WorkcenterId NOT IN ('WKC100000093','WKC1000000AD','WKC1000000AE')
	BEGIN
	    SET @I_ReturnMessage = 'ServerMessage:工单选择有误，请检查！';
        SET @I_ExceptionFieldName = 'MOName';
        RETURN -1;
	END

	IF NOT EXISTS(SELECT 1 FROM dbo.CanShaTest WHERE WorkcenterId = @WorkcenterId AND MOId = ISNULL(@MOId,'') AND LotSN = @LotSN AND TestResult = '')
	BEGIN
	    SET @I_ReturnMessage = 'ServerMessage:未查询到SN的掺沙实验记录，或者已经填写结果，请检查！'+@LotSN
        SET @I_ExceptionFieldName = 'LotSN';
        RETURN -1;

	END


	SELECT
		CanShaTestId,
		TestItemName,
		WeiHao
	FROM dbo.CanShaTest
	WHERE LotSN = @LotSN 
	AND MOId = ISNULL(@MOId,'') 
	AND WorkcenterId = @WorkcenterId 
	AND TestResult = ''

	SET @I_ReturnMessage = 'ServerMessage:请选择对应的测试项目！'
    SET @I_ExceptionFieldName = 'TestItemName';
    RETURN 0;
  
END;
