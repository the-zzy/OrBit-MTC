
-- =============================================
-- Author:		<administrator>
-- Create date: <01  6 2016  9:24AM>
-- Description:	为GagesubtenancyDetail创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[GagesubtenancyDetailMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT   GagesubtenancyDetail.GagesubtenancyDetailId, GagesubtenancyDetail.GagesubtenancyId, 
                GagesubtenancyDetail.GageLentStatusId, 
              Equipment.EquipmentId AS GageCodeId,
				 Equipment.EquipmentNumber AS GageCode, Equipment.FixedAssetNumber AS GageFixa, 
                Product.ProductDescription AS GageName, Product.ProductDescription_1 AS GageMode,
				UserCode.UserCodeName AS GageLentStatus,  GagesubtenancyDetail.GageLentDesc
FROM      GagesubtenancyDetail INNER JOIN
                Equipment ON GagesubtenancyDetail.EquipmentId = Equipment.EquipmentId INNER JOIN
                Product ON Equipment.EquipmentNOId = Product.ProductId LEFT OUTER JOIN
                UserCode ON GagesubtenancyDetail.GageLentStatusId = UserCode.UserCodeId
			where GagesubtenancyDetailId=@I_PKId
			return 0

END