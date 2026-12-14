
-- =============================================
-- Author:		<administrator>
-- Create date: <01  7 2016  9:27AM>
-- Description:	为GageSongJianDing创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[GageSongJianDingMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

		SELECT GageSongJianDing.EquipmentId AS gagecodeid,  GageSongJianDing.GageSongJianDingSN, 
		Equipment.EquipmentNumber AS gagecode,   Product.ProductDescription AS gagename, 
                Product.ProductDescription_1 AS gagemode, GageSongJianDing.GageSongJianDesc,
				Equipment.CaliUnit AS GageUnit ,
				 GageSongJianDing.GageSongJianResultPanDing, 
                GageSongJianDing.GageSongJianResult,GageSongJianDing.GageJianDingDate
                
FROM      GageSongJianDing INNER JOIN
                Equipment ON GageSongJianDing.EquipmentId = Equipment.EquipmentId INNER JOIN
                Product ON Equipment.EquipmentNOId = Product.ProductId
			where GageSongJianDingId=@I_PKId
			return 0

END