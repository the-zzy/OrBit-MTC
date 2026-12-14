
-- =============================================
-- Author:		<HUALEI02>
-- Create date: <06 18 2020  3:23PM>
-- Description:	为ProductEntrySTD创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductEntrySTDMainView]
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
				  ProductEntrySTDId,
				  ProductEntryName,
				  ProductEntryDescription,
				  PESTD.VendorId,
				  VendorName, 
				  PESTD. VendorDeliveryId,
				  VendorDeliveryName,
				  PESTD.FactoryId,
				  FactoryName,
				  ProveNumber,
				  ProveYear
			FROM        ProductEntrySTD	   PESTD
			inner join  dbo.Vendor on PESTD.VendorId = dbo.Vendor.VendorId
			inner join dbo.VendorDelivery on PESTD.VendorDeliveryId = VendorDelivery.VendorDeliveryId
			inner join dbo.Factory on PESTD.FactoryId = Factory.FactoryId
			where ProductEntrySTDId=@I_PKId
			return 0

END

