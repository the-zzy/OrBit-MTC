
-- =============================================
-- Author:		<HUALEI02>
-- Create date: <06  6 2020 10:26AM>
-- Description:	为MaterialIssuanceItemLot创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MaterialIssuanceItemLotMainView]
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
			    MaterialIssuanceItemLotID,
			    MaterialIssuanceItemID,
				molt.ProductId,
				ProductName,
				LotSN,
				Qty,
				cell.CellId,
				cellName,
				molt.CreateUserId,
				username
			FROM        MaterialIssuanceItemLot	 molt
			inner join product on  molt.productid  = product.productid
			inner join productroot on product.productid = productroot.DefaultProductId
			inner join SYSUSER on MOLT.	CreateUserId = SYSUSER.USERID
			inner join cell on molt.cellid = cell.cellid
			where MaterialIssuanceItemLotId=@I_PKId
			return 0

END

