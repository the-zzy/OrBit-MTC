
-- =============================================
-- Author:		<Orbit andraw>
-- Create date: <2016.08.12>
-- Description:	为OrderFieldSetting创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrderFieldSettingTVMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
		
	declare @OrderName nvarchar(50)=''
	declare @PalletCounter int=0

	select @OrderName=OrderName from OrderFieldSetting where OrderFieldSettingId=@I_PKId
	select @PalletCounter=COUNT(PalletInfoId) from PalletInfo where  OrderName=@OrderName  and IsCancel=0

	SELECT    
		OFS.OrderFieldSettingId,  
		OFS.OrderName,
		OFS.SOName,
		OFS.MOId,
		[dbo].[RemoveZero](MO.MOName) as MOName,
		OFS.ProductId,
		ProductRoot.ProductName,
		Convert(int,OFS.Quantity ) as Quantity ,
		OFS.ModelSettingId,
		MDS.ModelName,		
        OFS.HwVersion,
        OFS.SwVersion,
        OFS.FactoryModel, 
		OFS.CustomerModel,
		OFS.Trademark,
		OFS.EquipmentModel AS Coreband,
		OFS.Customer, 
		OFS.Destination,
		OFS.BatchNumber,
		OFS.PackContinuous,
		OFS.PalletContinuous,
        OFS.IsLock,
		OFS.IsHdden,
		OFS.IsClose,
		OFS.RepeatPrintControl,
		OFS.BoxLotQty,
		OFS.FGWeightMax,
		OFS.FGWeightMin,
		OFS.BoxCounter,
		OFS.TagIdName,
		OFS.EMCC,
		OFS.device_idName,
		OFS.HTCPONE AS HTCPONE,
		OFS.HTCPTWO AS HTCPTWO,
		OFS.DDR AS DDR,
		OFS.ROKUPID AS ROKUP,
		OFS.COUNTRY,
		--OFS.PalletCounter,
		@PalletCounter as PalletCounter,
		OFS.IsTrial AS IsTrial,
		SU.UserName+' '+SU.UserDescription as CreateUserName,
        OFS.ModifyDate,
		OFS.CreateDate,
		OFS.GZBUnBind,
        WorkflowRoot.WorkflowName AS WorkflowName,
		OFS.IsLOGOTEST,
		OFS.IsAUTOTEST,
		OFS.IsHIGHVOL,
		OFS.IsWHITEBALANCE,
		OFS.IsFACTORYRESET,
		case OFS.NewProductStatus WHEN '0' THEN '正常大货' WHEN '1' THEN '新品首次量产转产'
		WHEN '2' THEN '新品首次试产转产' END AS NewProductStatus
		
	FROM        OrderFieldSetting OFS
	INNER JOIN ModelSetting MDS ON OFS.ModelSettingId=MDS.ModelSettingId
	LEFT JOIN SNRule on SNRuleId=OFS.BoxSNRuleId
	LEFT JOIN Label on Label.LabelId=OFS.BoxSNLabelId
	LEFT JOIN SysUser SU ON OFS.CreateUserId=SU.UserId
	LEFT JOIN MO ON MO.MOId=OFS.MOId
	left join Product on Product.ProductId=OFS.ProductId
	left join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
	left join Workflow on Workflow.WorkflowId=OFS.WorkflowId
	left join WorkflowRoot on WorkflowRoot.WorkflowRootId=Workflow.WorkflowRootId
	where OFS.OrderFieldSettingId=@I_PKId
	
	return 0

END










