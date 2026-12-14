 
-- =============================================
-- Author:		<administrator>
-- Create date: <11  3 2014  1:58PM>
-- Description:	为GageCheckIn创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[GageCheckInMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

SELECT   GageCheckIn.GageCheckInId, GageCheckIn.GageCheckId, GageCheckIn.GageCode, ProductRoot.ProductName AS typecode, GageCheckIn.GageSerialNM,
               ProductFamily.ProductFamilyName AS GageType,   Product.ProductDescription AS GageName,Product.ProductDescription_1 AS GageModel,
			    UOM.UOMName AS unit, 
                GageCheckIn.LeaFaNum, GageCheckIn.Maker, GageCheckIn.ABCtype, GageCheckIn.AssetsType, 
                GageCheckIn.AssetsNum, GageCheckIn.BuyDate, GageCheckIn.Price, GageCheckIn.Remark, 
                Product.ProductId AS GageTypeId
FROM      ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId INNER JOIN
                ProductFamily ON ProductRoot.ProductFamilyId = ProductFamily.ProductFamilyId LEFT OUTER JOIN
                UOM ON Product.UsageUOMId = UOM.UOMId LEFT OUTER JOIN
                GageCheckIn ON Product.ProductId = GageCheckIn.GageTypeId
			
			
			where GageCheckInId=@I_PKId and IsDelete=0
			return 0

END





