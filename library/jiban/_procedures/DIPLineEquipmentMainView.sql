
-- =============================================
-- Author:		<yf1002>
-- Create date: <10 24 2022 10:24AM>
-- Description:	为DIPLineEquipment创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DIPLineEquipmentMainView]
@I_PKId CHAR(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT     
                TestPlatform3,
                VerticalAI,
                VariantMc3,
				ForceAOI,
                AOI,
                WorkCenterName,
                TestPlatform6,
                VariantMc1,
                VariantMc4,
                TestPlatform1,
                HorizontalAI,
                TestPlatform4,
                TestPlatform5,
                VariantMc2,
                WaveSoldering,
                TestPlatform2,
				ZhaDao,
				AutoMoTao,
				LuQianDJJ,
				LuHouDJJ,
				AutoTestSys
			FROM  DIPLineEquipment
			where DIPLineEquipmentId=@I_PKId
			return 0

END