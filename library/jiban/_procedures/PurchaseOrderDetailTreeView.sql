
-- =============================================
-- Author:		<administrator>
-- Create date: <11 17 2015 10:15AM>
-- Description:	为PurchaseOrderDetail创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PurchaseOrderDetailTreeView]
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
	DECLARE @itemsumprice INT,@itemsumpriceStr NVARCHAR( 20)
	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	BEGIN
          SELECT @itemsumprice=UnitPrice *PurchaseQty FROM dbo.PurchaseOrderDetail WHERE PurchaseOrderDetailId =@I_PKId
		  SET @itemsumpriceStr=CONVERT(NVARCHAR(20),@itemsumprice)
SELECT   PurchaseOrderDetail.PurchaseOrderDetailId, PurchaseOrderDetail.PurchaseOrderId, 
                PurchaseOrderDetail.PurchaseProduct AS PurchaseProductId, ProductRoot.ProductName AS PurchaseProduct, 
                Product.ProductDescription AS PurchaseProductNM, Product.ProductDescription_1 AS PurchaseProductSPC, 
                Product.ProductDescription_2 AS Configure, PurchaseOrderDetail.PurchaseQty,  UOM.UOMName AS PurchaseUnit,  
               CONVERT(NVARCHAR(20), PurchaseOrderDetail.UnitPrice) AS UnitPrice, @itemsumpriceStr AS itemsumprice, PurchaseOrderDetail.Remarks,PUROFAssets.ApplySN AS purchaseRequisition
FROM      UOM RIGHT OUTER JOIN
                ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId INNER JOIN
                PurchaseOrderDetail ON Product.ProductId = PurchaseOrderDetail.PurchaseProduct ON 
                UOM.UOMId = Product.UsageUOMId LEFT OUTER JOIN
                PUROFAssets ON PurchaseOrderDetail.purchaseRequisitionId = PUROFAssets.PUROFAssetsId
			where PurchaseOrderDetailId=@I_PKId 
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.PurchaseOrderDetail INNER JOIN
			--			dbo.WorkflowStep ON dbo.PurchaseOrderDetail.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.PurchaseOrderDetail.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.PurchaseOrderDetail INNER JOIN
			--			  dbo.WorkflowStep ON dbo.PurchaseOrderDetail.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.PurchaseOrderDetail.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			 DECLARE @tmptable TABLE (PurchaseOrderDetailId CHAR (12),PurchaseOrderId CHAR(12),PurchaseProductId CHAR(12),
			 PurchaseProduct NVARCHAR(100),PurchaseProductNM NVARCHAR( 100),
			 PurchaseProductSPC NVARCHAR( 100),Configure NVARCHAR( 100),PurchaseQty INT,PurchaseUnit NVARCHAR( 10),
			 UnitPrice INT ,Remarks NVARCHAR( 100),purchaseRequisition NVARCHAR( 200),itemsumprice int)
			--向前台返回所有的数据时执行
			INSERT INTO @tmptable(PurchaseOrderDetailId,PurchaseOrderId,PurchaseProductId,
			PurchaseProduct,PurchaseProductNM,PurchaseProductSPC,Configure,PurchaseQty,PurchaseUnit,
			UnitPrice,Remarks,purchaseRequisition)	SELECT   PurchaseOrderDetail.PurchaseOrderDetailId, PurchaseOrderDetail.PurchaseOrderId, 
                PurchaseOrderDetail.PurchaseProduct AS PurchaseProductId, ProductRoot.ProductName AS PurchaseProduct, 
                Product.ProductDescription AS PurchaseProductNM, Product.ProductDescription_1 AS PurchaseProductSPC, 
                product.ProductDescription_2 AS Configure, PurchaseOrderDetail.PurchaseQty, UOM.UOMName asPurchaseUnit,
                PurchaseOrderDetail.UnitPrice, PurchaseOrderDetail.Remarks,PUROFAssets.ApplySN AS purchaseRequisition
FROM      UOM RIGHT OUTER JOIN
                ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId INNER JOIN
                PurchaseOrderDetail ON Product.ProductId = PurchaseOrderDetail.PurchaseProduct ON 
                UOM.UOMId = Product.UsageUOMId LEFT OUTER JOIN
                PUROFAssets ON PurchaseOrderDetail.purchaseRequisitionId = PUROFAssets.PUROFAssetsId
				 WHERE PurchaseOrderId=@I_ParentPKId
				UPDATE @tmptable SET  itemsumprice=PurchaseQty *UnitPrice 

				SELECT PurchaseOrderDetailId,PurchaseOrderId,PurchaseProductId,
			PurchaseProduct,PurchaseProductNM,PurchaseProductSPC,Configure,PurchaseQty,PurchaseUnit,
			CONVERT(NVARCHAR(20),UnitPrice) AS UnitPrice ,CONVERT(NVARCHAR(20),itemsumprice) AS itemsumprice ,Remarks,purchaseRequisition FROM @tmptable
			return 0
END