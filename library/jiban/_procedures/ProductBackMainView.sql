-- =============================================
-- Author:		<Alick>
-- Create date: <2020-06-05>
-- Description:	为ProductBack创建主视图
-- =============================================
CREATE PROCEDURE [dbo].[ProductBackMainView]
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
		PB.ProductBackId ,
		ProductBackName ,
		ProductBackDescription ,
		ProductBackType ,
		PB.BackWorkcenterId  ,
		Workcenter.WorkcenterDescription AS BackWorkcenterName,
		M.MaterialIssuanceID,
		MaterialIssuanceNO
	from ProductBack PB
	LEFT  join Workcenter on Workcenter.WorkcenterId = PB.BackWorkcenterId
	LEFT JOIN MaterialIssuance M(NOLOCK)ON PB.MaterialIssuanceId = M.MaterialIssuanceID
	LEFT JOIN (
		SELECT BillStates.BillStates ,BillStates.BillStatesDescription 
		FROM dbo.Bill
		LEFT JOIN dbo.BillStates ON BillStates.BillId = Bill.BillId
		WHERE dbo.Bill.BillName = 'ProductBack'
	) AS TA ON TA.BillStates = PB.ProductBackStatus
	LEFT join (select BillTypeName from BillType where BillId = 'BILL0000000H') BT  on BT.BillTypeName = PB.ProductBackType
	where ProductBackId = @I_PKId

	return 0

END



