
-- =============================================
-- Author:		<hualei01>
-- Create date: <07 15 2020  2:28PM>
-- Description:	为ProductIssueMOItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductIssueMOItemMainView]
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
                OperatorId,
                IsOK,
                ProveYear,
                ItemRequiredQty,
                BillNumber,
                ProductIssueId,
                UpLoadDate,
                WareHouseId,
                UOMId,
                MOId,
                ItemIssuedQty,
                ProductIssueMOId,
                Operator,
                ProductIssueItemId,
                ProveNumber,
                ProductIssueMOItem.ProductId,
				dbo.ProductRoot.ProductName  AS ProductName,
				Workcenter.WorkcenterName AS WarehouseName ,
                MaterialIssuanceId,
                IsCompete
			FROM        ProductIssueMOItem
			INNER JOIN dbo.Product ON Product.ProductId = ProductIssueMOItem.ProductId
			INNER JOIN dbo.ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId
			LEFT JOIN dbo.Workcenter ON dbo.Workcenter.WorkcenterId = ProductIssueMOItem.WareHouseId
			where ProductIssueMOItemId=@I_PKId
			return 0

END

