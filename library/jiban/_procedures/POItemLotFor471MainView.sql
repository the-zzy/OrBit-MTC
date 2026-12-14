
-- =============================================
-- Author:		<1001942>
-- Create date: <07  2 2021  8:35PM>
-- Description:	为VendorMatMoveItemLot创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
create PROCEDURE [dbo].[POItemLotFor471MainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED


			SELECT     
                VendorMatMoveItemId,
                BoxSN,
                LotSN,
                LotQty,
                Operator
			FROM        VendorMatMoveItemLot
			where VendorMatMoveItemLotId=@I_PKId
			return 0

END