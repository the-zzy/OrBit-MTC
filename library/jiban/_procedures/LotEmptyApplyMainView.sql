
-- =============================================
-- Author:		<bill>
-- Create date: <03 30 2012  9:51AM>
-- Description:	为LotEmptyApply创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LotEmptyApplyMainView]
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
		LotEmptyApply.LotEmptyApplyId, 
		LotEmptyApply.LotEmptyApplyName, 
		LotEmptyApply.LotEmptyApplyDescription, 
		TTable.LotEmptyType, 
		LotEmptyApply.LotEmptyCount,
		LotEmptyApply.ProductId,
		ProductRoot.ProductName,
		LotEmptyApply.CreateUserId, 
		SysUser.UserName AS CreateUserName,
		LotEmptyApply.CreateDate
	FROM         LotEmptyApply 
	LEFT OUTER JOIN SysUser ON LotEmptyApply.CreateUserId = SysUser.UserId
	left outer join (SELECT CounterType as CounterTypeId, CounterType+' '+SNCounterName as LotEmptyType FROM SNCounter where OwnerId = 'MES') as TTable 
		on LotEmptyApply.LotEmptyType = TTable.CounterTypeId
	left join Product on Product.ProductId=LotEmptyApply.ProductId
	left join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId	
	where LotEmptyApply.LotEmptyApplyId=@I_PKId

	return 0

END