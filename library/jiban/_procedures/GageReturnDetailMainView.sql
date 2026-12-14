
-- =============================================
-- Author:		<administrator>
-- Create date: <01  5 2016 10:45AM>
-- Description:	为GageReturnDetail创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[GageReturnDetailMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT GageReturnDetailId,  GageReturnDetail.EquipmentId AS GageCodeId, GageReturnDetail.GageReturnInforId, 
                Equipment.EquipmentNumber AS GageCode, Equipment.FixedAssetNumber AS GageFixa, 
                Product.ProductDescription AS GageName, Product.ProductDescription_1 AS GageMode, 
                GageReturnDetail.GageReturnStr, UserCode.UserCodeName AS GageReturnInfor
FROM      GageReturnDetail INNER JOIN
                Equipment ON GageReturnDetail.EquipmentId = Equipment.EquipmentId INNER JOIN
                Product ON Equipment.EquipmentNOId = Product.ProductId LEFT OUTER JOIN
                UserCode ON GageReturnDetail.GageReturnInforId = UserCode.UserCodeId
			where GageReturnDetailId=@I_PKId
			return 0

END