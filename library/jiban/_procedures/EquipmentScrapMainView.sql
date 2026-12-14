
-- =============================================
-- Author:		<administrator>
-- Create date: <12 16 2015  8:32AM>
-- Description:	为EquipmentScrap创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EquipmentScrapMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

		SELECT   EquipmentScrap.EquipmentScrapId, EquipmentScrap.EquipmentId AS ScrapEquipmentNOId,
		 EquipmentScrap.EquipmentScrapSN, 
              ProductRoot.ProductName AS ScrapEquipmentNO, Product.ProductDescription AS ScrapEquipmentNM, 
                Product.ProductDescription_1 AS ScrapEquipmentSpec, Equipment.EquipmentNumber, Equipment.FixedAssetNumber, Equipment.PurchaseDate, 
                Workshop.WorkshopNM,Equipment.InstallDate ,
				 UserCode.UserCodeId  AS ScrapResionListId,  UserCode.UserCodeName AS ScrapResionList, 
			  EquipmentScrap.ScrapResion
FROM      ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId INNER JOIN
                EquipmentScrap INNER JOIN
                UserCode ON EquipmentScrap.ScrapResionListId = UserCode.UserCodeId INNER JOIN
                Equipment ON EquipmentScrap.EquipmentId = Equipment.EquipmentId ON 
                Product.ProductId = Equipment.EquipmentNOId LEFT OUTER JOIN
                Workshop ON Equipment.WorkshopId = Workshop.WorkshopId
			where EquipmentScrap.EquipmentScrapId=@I_PKId
		 
			return 0

END