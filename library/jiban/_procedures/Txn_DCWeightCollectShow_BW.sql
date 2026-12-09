
-- =============================================
-- Author:		<Wang RT>
-- Create date: <2020.7.10>
-- Description:	成品重量采集显示
-- =============================================
CREATE PROCEDURE [dbo].[Txn_DCWeightCollectShow_BW]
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
    @I_Parameter NVARCHAR(100) = '' ,      --插件参数

--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @Operator NVARCHAR(50) = '' ,
    @ProductName NVARCHAR(50) = '' ,
    @WeighNumber INT = 0,
	@SWeight DECIMAL(18,4) = 0,
	@VendorName NVARCHAR(50) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @FGWeightMin DECIMAL(18, 4) = 0;
    DECLARE @FGWeightMax DECIMAL(18, 4) = 0;

	--操作员不能为空
    IF ISNULL(@Operator, '') = ''
    BEGIN
		SELECT '' AS ListValue
        SET @I_ReturnMessage = 'ServerMessage:请输入操作员工号!';
        SET @I_ExceptionFieldName = 'Operator';
        RETURN -1;
    END;

	--WeighNumber 不能为空
    IF ISNULL(@WeighNumber, 0) = 0
    BEGIN
		SELECT '' AS ListValue
        SET @I_ReturnMessage = 'ServerMessage:请输入称重数量!';
        SET @I_ExceptionFieldName = 'WeighNumber';
        RETURN -1;
    END;

	IF ISNULL(@SWeight,0) = 0
	BEGIN
        IF EXISTS ( SELECT TOP 1
                            1
                    FROM    dbo.SuppliedMaterialsWeight a
                    LEFT JOIN dbo.Product b ON b.ProductId = a.ProductId
                    WHERE   VendorName = @VendorName AND b.prdname = @ProductName )
        BEGIN
            SELECT TOP 1
                    @SWeight = StandardWeight
            FROM    dbo.SuppliedMaterialsWeight a
            LEFT JOIN dbo.Product b ON b.ProductId = a.ProductId
            WHERE   VendorName = @VendorName AND b.prdname = @ProductName
            ORDER BY a.CreateDate DESC;
        END;

	END
	--WeighNumber 不能为空
    IF ISNULL(@SWeight, 0) = 0
    BEGIN
		SELECT '' AS ListValue
        SET @I_ReturnMessage = 'ServerMessage:请输入标准重量!';
        SET @I_ExceptionFieldName = 'SWeight';
        RETURN -1;
    END;

	--检查操作员是否存在
    IF NOT EXISTS ( SELECT  PersonInfoId
                    FROM    PersonInfo
                    WHERE   PersonNumber = @Operator AND IsActivity = 1 )
    BEGIN
		SELECT '' AS ListValue
        SET @I_ReturnMessage = 'ServerMessage:操作员工号 [' + @Operator + '] 有误!';
        SELECT  '' AS Operator;
        SET @I_ExceptionFieldName = 'Operator';
        RETURN -1;
    END;

	IF ISNULL(@WeighNumber,0)<5 OR ISNULL(@WeighNumber,0)>10
	BEGIN
		SELECT '' AS ListValue, '' AS WeighNumber
        SET @I_ReturnMessage = 'ServerMessage:称重数量必须在5-10之间!';
        SET @I_ExceptionFieldName = 'WeighNumber';
        RETURN -1;
	END
    
	IF NOT EXISTS ( SELECT TOP 1 1 FROM dbo.Product WHERE prdname = @ProductName )
	BEGIN
		SELECT '' AS ListValue, '' AS ProductName
        SET @I_ReturnMessage = 'ServerMessage:物料编号不存在!';
        SET @I_ExceptionFieldName = 'ProductName';
        RETURN -1;
	END

	IF @ProductName LIKE '405Q%'
		SELECT @FGWeightMax = @SWeight * 1.1, @FGWeightMin = @SWeight * 0.95
	ELSE 
		SELECT @FGWeightMax = @SWeight * 1.1, @FGWeightMin = @SWeight * 0.97
	
	SELECT '' AS ListValue
	SELECT @FGWeightMax AS FGWeightMax, @FGWeightMin AS FGWeightMin, 0 AS FGQTY, 0 AS AvgWeight, '' AS StrWeight, @SWeight AS SWeight
    SET @I_ReturnMessage = '请开始称重！';    
	RETURN 0;

END;



















