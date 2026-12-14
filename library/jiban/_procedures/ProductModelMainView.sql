
-- =============================================
-- Author:		<benson>
-- Create date: <06 22 2016 10:11AM>
-- Description:	为ProductModel创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductModelMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT     
		ProductModel.ProductModelId,
        ProductModel.ModelName as ProductModelName,
        ProductModel.ModelDescription,
        ProductModel.WorkflowId, 
		WorkflowRoot.WorkflowName as WorkflowName,
		ProductModel.CustomerId,
		Customer.CustomerName+' '+Customer.CustomerAbbr as CustomerName,
		ProductModel.SideCount as SideCountId,
		CASE ProductModel.SideCount when 'S' then '单面' when 'D' then '双面' end SideCount,
		ProductModel.MakeupNumber,
		ProductModel.ProductSNRuleId,
		PSNRule.SNRuleName as ProductSNRuleName,
		ProductModel.ProductSNLabelId,
		PLabel.LabelName as ProductSNLabelName,
		ProductModel.BoxSNRuleId,
		BSNRule.SNRuleName as BoxSNRuleName,
		ProductModel.BoxSNLabelId,
		BLabel.LabelName as BoxSNLabelName, 
		ProductModel.SinglePack,
		ProductModel.BoxLotQty,
		ProductModel.PalletBoxQty,
		ProductModel.AgeTestTime,
		ProductModel.MACQty,
		ProductModel.RepairQty ,
		ProductModel.IsFGWeight,
		ProductModel.FGWeightMax ,
		ProductModel.FGWeightMin,
		ProductModel.ProductFIFO as ProductFIFOId,
		CASE ProductModel.ProductFIFO when '0' then '不管控' when '1' then '建议' when '2' then '强制' end as ProductFIFO,
		SysUser1.UserName as CreateUserName,
		SysUser2.UserName as ModifyUserName,
        ProductModel.ModifyDate,
        ProductModel.CreateDate
	FROM        ProductModel
	LEFT OUTER JOIN Customer ON ProductModel.CustomerId = Customer.CustomerId 
	LEFT OUTER JOIN Workflow ON ProductModel.WorkflowId = Workflow.WorkflowId 
	LEFT OUTER JOIN WorkflowRoot ON Workflow.WorkflowRootId = WorkflowRoot.WorkflowRootId 
	LEFT OUTER JOIN	SNRule as PSNRule ON PSNRule.SNRuleId=ProductModel.productSNRuleId 
	LEFT OUTER JOIN	SNRule as BSNRule ON BSNRule.SNRuleId=ProductModel.BoxSNRuleId 
	LEFT OUTER JOIN	Label as PLabel ON PLabel.LabelId=ProductModel.ProductSNLabelId  
	LEFT OUTER JOIN	Label as BLabel ON BLabel.LabelId=ProductModel.BoxSNLabelId
	LEFT OUTER JOIN SysUser SysUser1 on SysUser1.UserId=ProductModel.CreateUserId
	LEFT OUTER JOIN SysUser SysUser2 on SysUser2.UserId=ProductModel.ModifyUserId
	where ProductModelId=@I_PKId
	return 0

END