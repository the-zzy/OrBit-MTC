
-- =============================================
-- Author:		<Orbit andraw>
-- Create date: <2016.08.12>
-- Description:	为OrderFieldSetting创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrderFieldSettingAVMainView]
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
		OFS.OrderFieldSettingId,  
		OFS.OrderName,
		OFS.SOName,
		OFS.MOId,
		[dbo].[RemoveZero](MO.MOName) as MOName,
		Convert(int,OFS.Quantity ) as Quantity ,
		OFS.ModelSettingId,
		MDS.ModelName,
	    OFS.FactoryModel, 
		OFS.CustomerModel,
		OFS.Customer, 		
        OFS.HwVersion,
        OFS.SwVersion,

		OFS.Destination,
		OFS.BatchNumber,
	    OFS.OQAIsJudge,

		OFS.RepeatPrintControl,
		OFS.ContractNumber,
		OFS.MaterialCode,
		OFS.PName,
		OFS.EquipmentModel,
		OFS.PackContinuous,
		OFS.PalletContinuous,
		OFS.BoxLotQty,

		OFS.IsFGWeight,
		OFS.FGWeightMax,
		OFS.FGWeightMin,
		OFS.IsBoxWeight,
		OFS.BoxWeightMax,
		OFS.BoxWeightMin,

		OFS.BoxCounter,
		OFS.PalletCounter,
		OFS.IsHdden,
		IsClose,
		SU.UserDescription as CreateUserName,
		OFS.CreateDate CreateDate,
		SM.UserDescription as ModifyUserName,
	    OFS.ModifyDate,
		OFS.WorkflowId,
		WorkflowRoot.WorkflowName
	FROM        OrderFieldSetting OFS
	INNER JOIN ModelSetting MDS ON OFS.ModelSettingId=MDS.ModelSettingId
	LEFT JOIN SNRule on SNRuleId=OFS.BoxSNRuleId
	LEFT JOIN Label on Label.LabelId=OFS.BoxSNLabelId
	LEFT JOIN SysUser SU ON OFS.CreateUserId=SU.UserId
     LEFT JOIN SysUser SM ON OFS.ModifyUserId=SM.UserId
	LEFT JOIN MO ON MO.MOId=OFS.MOId
	left join Product on Product.ProductId=OFS.ProductId
	left join Workflow on Workflow.WorkflowId=Product.WorkflowId
	left join WorkflowRoot on WorkflowRoot.WorkflowRootId=Workflow.WorkflowRootId
	where OFS.OrderFieldSettingId=@I_PKId
	
	return 0

END