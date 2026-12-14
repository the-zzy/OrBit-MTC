-- =============================================
-- Author:		<HUALEI02>
-- Create date: <05 27 2020  9:54AM>
-- Description:	为StockListItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StockListItem_MOItemTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN

	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	DECLARE @StockListName NVARCHAR(50) =''
	DECLARE @StockListId CHAR(12) = ''

	DECLARE @MO_Table TABLE(
		MOId CHAR(12) ,
		MOName NVARCHAR(50) ,
		ProductName NVARCHAR(50)
	)

	DECLARE @Show_Table TABLE(		
		MOItemId CHAR(12) ,
		LineSequence varchar(20),
		ProductTypeName NVARCHAR(50) ,
		MProductId CHAR(12) ,
		MProductName NVARCHAR(50) ,
		ProductDescription NVARCHAR(500) ,
		ItemQtyRequired FLOAT ,
		ItemQtyIssued FLOAT ,
		UOMName CHAR(10) ,
		WHPerson NVARCHAR(50) ,
		MOName NVARCHAR(50) ,
		ProductName NVARCHAR(50) 
	)

	SET @StockListId = @I_ParentPKId

	-- 获取备料单所有工单
	INSERT INTO @MO_Table
	(
		MOId ,
		MOName ,
		ProductName
	)
	SELECT
		TA.MOId ,
		MO.MOName ,
		dbo.ProductRoot.ProductName
	FROM (
		SELECT
			DISTINCT MOId
		FROM dbo.StockList_MO
		WHERE StockListId = @StockListId
	) AS TA
	INNER JOIN dbo.MO ON MO.MOId = TA.MOId
	INNER JOIN dbo.Product ON dbo.Product.ProductId = MO.ProductId
	INNER JOIN dbo.ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId

	INSERT INTO @Show_Table
	(	
		MOItemId,
		LineSequence,
		ProductTypeName,
		MProductId ,
		MProductName,
		ProductDescription,
		ItemQtyRequired,
		ItemQtyIssued,
		UOMName,
		WHPerson,
		MOName,
		ProductName
	)
	SELECT
		MOItemId ,
		LineSequence,
		ProductTypeSTD.ProductTypeName ,
		Product.ProductId ,
		ProductRoot.ProductName AS MProductName,
		dbo.Product.ProductDescription ,
		CONVERT(FLOAT,dbo.MOItem.ItemQtyRequired) AS ItemQtyRequired ,
		CONVERT(FLOAT,dbo.MOItem.ItemQtyIssued) AS ItemQtyIssued ,
		dbo.UOM.UOMName ,
		Product.WHPerson ,
		TA.MOName ,
		TA.ProductName
	FROM @MO_Table AS TA
	INNER JOIN dbo.MOItem ON MOItem.MOId = TA.MOId
	INNER JOIN dbo.Product ON Product.ProductId = MOItem.ProductId
	INNER JOIN dbo.ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId
	INNER JOIN dbo.ProductTypeSTD ON ProductTypeSTD.ProductTypeSTDID = Product.ProductTypeSTDID
	LEFT JOIN dbo.UOM ON dbo.UOM.UOMId = dbo.Product.UsageUOMId
	WHERE ISNULL(dbo.MOItem.DeleteFlag,'') = ''
 
 
	 SELECT DISTINCT
		MOItemId,
		LineSequence,
		ProductTypeName,
		MProductId ,
		MProductName AS MaterialName,
		ProductDescription AS MaterialDescription,
		ItemQtyRequired,
		ItemQtyIssued,
		UOMName,
		WHPerson,
		MOName,
		ProductName	
	 FROM @Show_Table 

	 
	 ORDER BY MOName

	
	return 0
END




