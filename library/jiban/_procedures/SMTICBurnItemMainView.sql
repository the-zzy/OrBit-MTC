
-- =============================================
-- Author:		<1001714>
-- Create date: <05 21 2020  7:57PM>
-- Description:	为SMTICBurnItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SMTICBurnItemMainView]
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
                S.WorkcenterName,
                S.MOName,
				p.Prdname AS ICProductName,
				S.ICProductId,               
				S.SOName,
				s.updateCount,
				s.SoftVer,
                S.SoftPath,
                S.OANumber,
                S.SoftStatus,
                S.BurnType
				,DCode
				,RepeatRrder,MD51,MD52,CompileTime
				,ProjectName
				,ProjectChecksum
				,TaskName
				,ICPackage
				,S.CreateUserId
				,s.MD51URL
				,s.MD52URL
				
			FROM        SMTICBurnItem  s LEFT JOIN dbo.Product p ON p.ProductId=s.ICProductId
			where SMTICBurnItemId=@I_PKId
			return 0

END













