

-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取Product主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[ProductMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED


	
	SELECT   
		Product.ProductId,
	       ProductRoot.ProductName,
		ProductRoot.ProductRootId, 
		Product.ProductRevision, 
		ProductRoot.ProductFamilyId, 
		ProductFamily.ProductFamilyName+' '+ProductFamily.ProductFamilyShortName as ProductFamilyName,
		Product.EngDesc, Product.ProductDescription, 
		Product.IsDefaultProduct,Product.IsActivity,   
		Product.ProductTypeId, ProductType.ProductTypeName + ' ' + ProductType.ProductTypeDescription AS ProductType, 
		Product.UsageUOMId, UOM.UOMName AS UsageUOM, 
		Product.PurchaseUOMId, UOM_1.UOMName AS PurchaseUOM,Product.ModifyDate,
		WorkflowRoot.WorkflowName + ' ' + Workflow.WorkflowRevision AS WorkflowName, scewlf.WorkflowName AS SecWorkflowName, 
		Product.IsLock,
		Product.DefinitionModel,
		Product.CustomerId, isnull(Customer.CustomerName,'') + ' ' + isnull(Customer.CustomerAbbr,'') AS CustomerName, 
		Product.MachineModel,
		Product.StandardCost, Product.CurrentCost, Product.Weight, 
		Product.NetWeight, Product.DataStatus, 
		 Workflow.WorkflowId,    --BOM.BOMDescription, BOM.BOMId,
		Product.CustomerPN, --BOMRoot.BOMName + ' ' + BOM.BOMRevision AS BOMName, 
		Product.ProductBarcodeId, ProductBarcode.ProductBarcode, 
		Product.IsExceedPicking, 
		Product.SafeStorageTime, Product.CheckLevelCode, Product.AQLQualityStandard,
		SideCount as SideCountId,
		CASE SideCount when 'S' then '单面' when 'D' then '双面' end SideCount,
		MakeupNumber,
		dbo.Product.BSidePoint,
		'' AS ModifyPassword,
		Product.ProductSNRuleId,PSNRule.SNRuleName as ProductSNRuleName,
		Product.ProductSNLabelId,PLabel.LabelName as ProductSNLabelName,
		Product.BoxSNRuleId,BSNRule.SNRuleName as BoxSNRuleName,
		Product.BoxSNLabelId,BLabel.LabelName as BoxSNLabelName, 
		SinglePack,BoxLotQty,PalletBoxQty,AgeTestTime,MACQty,RepairQty ,
		Product.ProductFIFO as ProductFIFOId,
		CASE Product.ProductFIFO when '0' then '不管控' when '1' then '建议' when '2' then '强制' end as ProductFIFO,
		IsFGWeight,
		Convert(decimal(18,2),FGWeightMax) as FGWeightMax,
		Convert(decimal(18,2),FGWeightMin) as FGWeightMin,
		IsBoxWeight,
		Convert(decimal(18,2),BoxWeightMax) as BoxWeightMax,
		Convert(decimal(18,2),BoxWeightMin) as BoxWeightMin,
		dbo.ProductRoot.XiaoMiTagId AS XiaoMiTagId,
		dbo.ProductRoot.Device_Id AS Device_Id,
		dbo.ProductRoot.EMCC AS EMCC,
		ProductRoot.HTCPONE AS HTCPONE,
		ProductRoot.HTCPTWO AS HTCPTWO,
		ProductRoot.DDR AS DDR,
		ProductRoot.Country AS Country,
		ProductRoot.ROKUPId AS ROKUP
	FROM      ProductRoot WITH(NOLOCK)
	LEFT JOIN Product WITH(NOLOCK) ON ProductRoot.ProductRootId = Product.ProductRootId 
	LEFT OUTER JOIN ProductBarcode WITH(NOLOCK) ON Product.ProductBarcodeId = ProductBarcode.ProductBarcodeId 
	LEFT OUTER JOIN ProductFamily  WITH(NOLOCK) ON ProductRoot.ProductFamilyId = ProductFamily.ProductFamilyId 
	LEFT OUTER JOIN UOM WITH(NOLOCK) ON Product.UsageUOMId = UOM.UOMId 
	LEFT OUTER JOIN UOM  AS UOM_1 WITH(NOLOCK) ON Product.PurchaseUOMId = UOM_1.UOMId 
	LEFT OUTER JOIN Customer WITH(NOLOCK)ON Product.CustomerId = Customer.CustomerId 
	LEFT OUTER JOIN ProductType  WITH(NOLOCK) ON Product.ProductTypeId = ProductType.ProductTypeId 
	--LEFT OUTER JOIN BOM WITH(NOLOCK) ON Product.BOMId = BOM.BOMId 
	LEFT OUTER JOIN Workflow WITH(NOLOCK) ON Product.WorkflowId = Workflow.WorkflowId 
	LEFT OUTER JOIN WorkflowRoot WITH(NOLOCK) ON Workflow.WorkflowRootId = WorkflowRoot.WorkflowRootId 
	LEFT OUTER JOIN WorkflowRoot scewlf WITH(NOLOCK) ON scewlf.DefaultWorkflowId = Product.SecWorkflowid 
	--LEFT OUTER JOIN BOMRoot ON BOM.BOMRootId = BOMRoot.BOMRootId
	LEFT OUTER JOIN	SNRule as PSNRule ON PSNRule.SNRuleId=Product.productSNRuleId 
	LEFT OUTER JOIN	SNRule as BSNRule ON BSNRule.SNRuleId=Product.BoxSNRuleId 
	LEFT OUTER JOIN	Label as PLabel ON PLabel.LabelId=Product.ProductSNLabelId  
	LEFT OUTER JOIN	Label as BLabel ON BLabel.LabelId=Product.BoxSNLabelId
	WHERE  (Product.ProductId = @I_PKId)

	return 0
END







--SELECT DISTINCT CheckLevelCode  FROM dbo.Product 







