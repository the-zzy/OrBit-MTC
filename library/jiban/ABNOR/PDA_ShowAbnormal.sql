
-- =============================================
-- Author:		<FZP>
-- Create date: <2024.11.18>
-- Description:	查询异常履历
-- =============================================
CREATE PROCEDURE [dbo].[PDA_ShowAbnormal]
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
    @I_Parameter NVARCHAR(100) = '' ,		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
	@SOName NVARCHAR(50)='',
	@WorkcenterName NVARCHAR(50)=''

AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	
	DECLARE @ProductModel NVARCHAR(50)
	DECLARE @Description NVARCHAR(50)
	DECLARE @Strategy NVARCHAR(50)
	DECLARE @AbnormalDes NVARCHAR(50)

	IF @SOName IS NOT NULL AND @SOName <> ''
	BEGIN
     	--检查操作工单号是否存在
		IF NOT EXISTS ( SELECT  1
				FROM   dbo.SO
				WHERE   SOName =@SOName )
		BEGIN
		SET @I_ReturnMessage = 'ServerMessage: 订单号[' + @SOName + '] 无效，请检查!';
		RETURN -1;
		END;

		--检查订单号是否存在
		IF NOT EXISTS ( SELECT  1
				FROM   dbo.Abnormal
				WHERE   SOName LIKE '%' + @SOName + '%' )
		BEGIN
		SET @I_ReturnMessage = 'ServerMessage: 订单号[' + @SOName + '] 没有对应的异常履历，请检查!';
		RETURN -1;
		END;


	--按订单号获取异常履历相关数据
	SELECT 
	@AbnormalDes=CONCAT(
		SUBSTRING(CONVERT(VARCHAR(10), DateTime, 120), 6, 5), ' ',
		CASE 
			WHEN LEFT(ProductName, 5) = '534VC' 
				THEN SUBSTRING(ProductName, 6, LEN(ProductName) - 8)  -- Remove first 5 characters and last 3 characters
			ELSE 
				SUBSTRING(ProductName, 5, LEN(ProductName) - 7)   -- Remove first 4 characters and last 3 characters
		END, '机型 ',
		DefectNumber, '位 ',
		DefectComponent, ' ',
		AbnormalType
	),
	@Description=Description,
	@Strategy=Strategy 
	FROM 
	dbo.Abnormal
	WHERE 
	@SOName LIKE '%' + SOName + '%';

	SELECT '' AS SOName;
	IF @AbnormalDes IS NOT NULL AND @AbnormalDes <> ''
	BEGIN
    SET @I_ReturnMessage = 'ServerMessage:订单号：[' + @SOName + '],异常履历：[' + @AbnormalDes + '],不良描述：[' + @Description + ']' 
			+ CASE 
				WHEN @Strategy IS NOT NULL AND @Strategy <> '' THEN ', 改善策略：[' + @Strategy + ']' ELSE '' 
			  END + '.';
		RETURN 0;
	END
	ELSE 
	BEGIN  
		SET @I_ReturnMessage = 'ServerMessage:订单号：[' + @SOName + '] 生产的机型没有不良履历'
		RETURN 0;
	END
	END;

		--按线体查询
	DECLARE @TempProductName NVARCHAR(50);
	SELECT TOP 1 @TempProductName = a.ProductName
	FROM dbo.KanbanEfficiency a
	WHERE a.WorkcenterName = @WorkcenterName 

	SELECT 
	@AbnormalDes=CONCAT(
		SUBSTRING(CONVERT(VARCHAR(10), DateTime, 120), 6, 5), ' ',
		CASE 
			WHEN LEFT(ProductName, 5) = '534VC' 
				THEN SUBSTRING(ProductName, 6, LEN(ProductName) - 8)  
			ELSE 
				SUBSTRING(ProductName, 5, LEN(ProductName) - 7)  
		END, '机型 ',
		DefectNumber, '位 ',
		DefectComponent, ' ',
		AbnormalType
	),
	@Description=Description,
	@Strategy=Strategy 
	FROM 
	dbo.Abnormal
	WHERE 
	@TempProductName LIKE '%' + ProductName + '%';

	SELECT '' AS WorkcenterName;
	IF @AbnormalDes IS NOT NULL AND @AbnormalDes <> ''
	BEGIN
    SET @I_ReturnMessage = 'ServerMessage:线体：[' + @WorkcenterName + '],异常履历：[' + @AbnormalDes + '],不良描述：[' + @Description + ']' 
			+ CASE 
				WHEN @Strategy IS NOT NULL AND @Strategy <> '' THEN ', 改善策略：[' + @Strategy + ']' ELSE '' 
			  END + '.';
		RETURN 0;
	END
	ELSE 
	BEGIN  
		SET @I_ReturnMessage = 'ServerMessage:线体：[' + @WorkcenterName + '] 当前生产的机型没有不良履历'
		RETURN 0;
	END

END;

