
-- =============================================
-- Author:		<Andraw>
-- Create date: <12  1 2016  2:54PM>
-- Description:	为CustomerInspectionItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[CustomerInspectionItemMainView]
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
        TA.CustomerInspectionId,
		TA.CustomerInspectionId,
		--TA.PalletSN,
        --TA.CurrentQty,
		ISNULL(TB.DPPalletQty,0) as DPPalletQty,
		ISNULL(TA.CurrentQty,0)*ISNULL(TB.DPPalletQty,0) as DPLotQty,
		TC.SelectPalletQty as SelectPalletQty
	FROM        CustomerInspectionItem TA
	left join (select ISNULL(COUNT(PalletSN),0) as DPPalletQty,CustomerInspectionId from CustomerInspectionItem where JudgementResult='0' and IsCancel=0
		group by CustomerInspectionId) TB on TA.CustomerInspectionId=TB.CustomerInspectionId
	left join (select ISNULL(COUNT(PalletSN),0) as SelectPalletQty,CustomerInspectionId from CustomerInspectionItem 
		where JudgementResult='0' and IsCancel=0 and IsSelect=1
		group by CustomerInspectionId) TC on TA.CustomerInspectionId=TC.CustomerInspectionId
	where CustomerInspectionItemId=@I_PKId

	return 0

END