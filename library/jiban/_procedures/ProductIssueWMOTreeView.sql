-- =============================================
-- Author:		<hualei01>
-- Create date: <08 13 2020  2:06PM>
-- Description:	为ProductIssueMO创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductIssueWMOTreeView]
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

	DECLARE @ProductIssueMO TABLE(ProductIssueMOId VARCHAR(12),Poid VARCHAR(12),Poanme VARCHAR(30),
	     Productid VARCHAR(12),ERPDate VARCHAR(20),CreateDate VARCHAR(20))

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	BEGIN
       INSERT INTO @ProductIssueMO
               ( ProductIssueMOId, Poid, Poanme,Productid, ERPDate,CreateDate )     
			SELECT
				ProductIssueMO.ProductIssueMOId,
				ProductIssueMO.POId,
				POName ,poitem.ProductId,
				--prdname AS ProductName ,
				--dbo.Product.ProductDescription ,
				CONVERT(NVARCHAR(50),dbo.POItem.ERPDate,120) AS  ERPDate,
				CONVERT(NVARCHAR(50),dbo.POItem.CreateDate,120) AS CreateDate
			FROM ProductIssueMO(nolock)
			inner join PO(nolock) on  PO.POId = ProductIssueMO.POId
			INNER JOIN dbo.POItem ON POItem.POId = PO.POId			--INNER JOIN dbo.Product ON Product.ProductId = POItem.ProductId
			where ProductIssueMOId=@I_PKId 
	   SELECT ProductIssueMOId, Poid, Poanme,b.prdname Productname,b.ProductDescription, a.ERPDate,a.CreateDate FROM @ProductIssueMO a
	      INNER JOIN  dbo.Product b ON b.ProductId = a.ProductId 
			return 0
	END
    
	IF @I_ParentPKId <>''
	BEGIN
		INSERT INTO @ProductIssueMO
               ( ProductIssueMOId, Poid, Poanme,Productid, ERPDate,CreateDate )     
			SELECT
				ProductIssueMO.ProductIssueMOId,
				ProductIssueMO.POId,
				POName ,poitem.ProductId,
				CONVERT(NVARCHAR(50),dbo.POItem.ERPDate,120) AS  ERPDate,
				CONVERT(NVARCHAR(50),dbo.POItem.CreateDate,120) AS CreateDate
			FROM ProductIssueMO(nolock)
			inner join PO(nolock) on  PO.POId = ProductIssueMO.POId
			INNER JOIN dbo.POItem ON POItem.POId = PO.POId			
			where ProductIssueid = @I_ParentPKId 
	   SELECT ProductIssueMOId, Poid, Poanme,b.prdname Productname,b.ProductDescription, a.ERPDate,a.CreateDate FROM @ProductIssueMO a
	      INNER JOIN  dbo.Product b ON b.ProductId = a.ProductId 
    
		RETURN 0
	end

	--向前台返回所有的数据时执行
	INSERT INTO @ProductIssueMO
               ( ProductIssueMOId, Poid, Poanme,Productid, ERPDate,CreateDate )     
			SELECT
				ProductIssueMO.ProductIssueMOId,
				ProductIssueMO.POId,
				POName ,poitem.ProductId,
				--prdname AS ProductName ,
				--dbo.Product.ProductDescription ,
				CONVERT(NVARCHAR(50),dbo.POItem.ERPDate,120) AS  ERPDate,
				CONVERT(NVARCHAR(50),dbo.POItem.CreateDate,120) AS CreateDate
			FROM ProductIssueMO(nolock)
			inner join PO(nolock) on  PO.POId = ProductIssueMO.POId
			INNER JOIN dbo.POItem ON POItem.POId = PO.POId			--INNER JOIN dbo.Product ON Product.ProductId = POItem.ProductId
		   WHERE  dbo.ProductIssueMO.CreateDate >=GETDATE() - 90
	   SELECT ProductIssueMOId, Poid, Poanme,b.prdname Productname,b.ProductDescription, a.ERPDate,a.CreateDate FROM @ProductIssueMO a
	      INNER JOIN  dbo.Product b ON b.ProductId = a.ProductId 
	return 0

END






