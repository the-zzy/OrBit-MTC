
-- =============================================
-- Author:		<Andraw>
-- Create date: <03 28 2016  8:09PM>
-- Description:	为TurnoverTool创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[TurnoverToolMainView]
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
		TurnoverTool.TurnoverToolId,
		TurnoverTool.TurnoverToolNumber,
		TurnoverTool.Putqty,
		TurnoverTool.TurnoverToolStatus,
		TurnoverTool.TurnoverToolDescription,
		UserCode.UserCodeName as TurnoverToolType ,
		ProductRoot.ProductName+' '+Product.ProductRevision as ProductName,
		Division.DivisionName,
		Workcenter.WorkcenterName
	FROM        TurnoverTool 
	LEFT JOIN UserCode ON TurnoverTool.TurnoverToolTypeId=UserCode.UserCodeId 
	LEFT JOIN Product on Product.ProductId=TurnoverTool.ProductId
	LEFT JOIN ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId 
	LEFT JOIN Division on TurnoverTool.DivisionId= Division.DivisionId 
	LEFT JOIN Workcenter on TurnoverTool.WorkcenterId=  Workcenter.WorkcenterId 
	where TurnoverTool.TurnoverToolId=@I_PKId

	return 0

END