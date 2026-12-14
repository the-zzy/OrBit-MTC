 
-- =============================================
-- Author:		<administrator>
-- Create date: <01  8 2016  9:00AM>
-- Description:	为GageMiss创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[GageMissMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT   GageMiss.GageMissId, GageMiss.GageMissSN, GageMiss.GageCodeId, 
                Equipment.EquipmentNumber AS GageCode, Equipment.FixedAssetNumber AS GageFixa, Product.ProductDescription AS GageName, 
                Product.ProductDescription_1 AS GageMode, Equipment.BuyPrice, SysUser.UserName AS MissUserNO, SysUser.UserDescription AS MissUserName,
				GageMiss.MissResion,GageMiss.GageLossDate---,GageMiss.GageFindDate
FROM      SysUser RIGHT OUTER JOIN
                GageMiss ON SysUser.UserId = GageMiss.MissUserId LEFT OUTER JOIN
                Product INNER JOIN
                Equipment ON Product.ProductId = Equipment.EquipmentNOId ON GageMiss.GageCodeId = Equipment.EquipmentId
			where GageMissId=@I_PKId
			return 0

END