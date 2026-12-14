
-- =============================================
-- Author:		<1001942>
-- Create date: <03 16 2020  9:32AM>
-- Description:	为DIPCapacity创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DIPCapacityMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    --SELECT  ProductId, ProductName, WifiCapacity, FunctionalCapacity, GammaCapacity, KeyCapacity, WifiRightCapacity,
    --        Test5Capacity, Test6Capacity, a.TestGroup, a.HighVol, a.BurnTest, a.PointUpgrade, HighVolForJX, PointUpgradeForJX, ModifyUserId, ModifyDate,
    --        CreateUserId, CreateDate
    --FROM    DIPCapacity a
    --WHERE   DIPCapacityId = @I_PKId;

    --RETURN 0;
	
			SELECT     
                ProductId,
				ProductName,
				WifiCapacity,
                FunctionalCapacity,
				GammaCapacity,
				KeyCapacity,
				WifiRightCapacity,
                 Test5Capacity,
				 Test6Capacity,
				 a.TestGroup,
				  a.HighVol, a.BurnTest, a.PointUpgrade, HighVolForJX, PointUpgradeForJX,
				ModifyUserId,
                ModifyDate,
                CreateUserId,
				CreateDate,
				--TestProgramName,
				--TestProgramCapacity,
				TVAutoMateTest,
				TVHandAllFunctionTest,
				highPressureTest,
				TVHandWiting,
				powerAutomationTest,
				powerAgingTest,
				ponWiting,
				AVPowerOnTest,
				AVAllFunctionTest,
				AVUpgradationTest,
				WIFICalibration,
				WIFITest,
				handFunctionTest,
				pointUpgradeTest,
				crystalDisplayHighTest,
				crystalDisplayUpgradeTest,
				preburningTest
			FROM        DIPCapacity a
			where DIPCapacityId=@I_PKId

			return 0

END;



