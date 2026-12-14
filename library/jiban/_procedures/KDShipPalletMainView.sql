
-- =============================================
-- Author:		<yf1002>
-- Create date: <12  4 2018 11:25AM>
-- Description:	为KDShipPallet创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[KDShipPalletMainView]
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
                a.KDPalletInfoId,a.PalletSN,b.lgort,b.shelvesid,c.Flat,SUM(b.BoxQty) AS lotqty
			FROM        dbo.KDPalletInfo a
			    INNER JOIN dbo.KDShipPallet b ON b.PalletSn = a.PalletSN 
				left JOIN dbo.Shelves c ON c.ShelvesId = b.ShelvesId

			where a.KDPalletInfoId=@I_PKId AND a.IsCancel = 0 AND b.IsCancel = 0 
			GROUP BY a.KDPalletInfoId,a.PalletSN,b.lgort,b.shelvesid,c.Flat
			return 0

END



