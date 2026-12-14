
-- =============================================
-- Author:		<HUALEI01>
-- Create date: <03 11 2021  9:38AM>
-- Description:	为ProductPanelChange创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductPanelChangeMainView]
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
			     ProductPanelChangeID,
				 MO.MOID,
				 MO.MOName,
				 MainProductID,
				 P.prdname AS MainProductName,
				 MainPanel,
				 ChangeProductID,
				 PT.prdname AS ChangeProductName ,
				 ChangePanel,
				  ppc.MachineModel ,
				 CreateUser,
				 PPC.Createdate
			FROM        ProductPanelChange PPC
			INNER JOIN MO (NOLOCK) ON PPC.MOID = MO.MOId
			INNER JOIN Product 	P (NOLOCK) ON PPC.MainProductID = P.ProductId
			INNER JOIN Product  PT (NOLOCK) ON PPC.ChangeProductID = PT.ProductId
			where ProductPanelChangeId=@I_PKId
			return 0

END