
-- =============================================
-- Author:		<neil>
-- Create date: <03 27 2012  2:13PM>
-- Description:	为Stocktake创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StocktakeStdMainView]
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
		Stocktake.StocktakeName ,
		Stocktake.StocktakeDescription ,
		Stocktake.StocktakeDate ,
		Stocktake.StocktakeType        AS StocktakeTypeId ,
		StocktakeType.ParameterDescription AS StocktakeType ,
		Stocktake.StocktakeStatus,
		Stocktake.Factoryid,
		Factory.FactoryName +Factory.FactoryDescription as FactoryName,
		Stocktake.WorkcenterId ,
		Workcenter.WorkcenterName as WareHouseName,		
		Stocktake.StocktakeUser 
	FROM
		Stocktake
	inner join
	( SELECT
			ParameterId ,
			ParameterValue ,
			ParameterDescription
		FROM
			SysParameter
		WHERE
			ParameterName = '[Stocktake Type]' )    AS  StocktakeType ON Stocktake.StocktakeType = StocktakeType.ParameterValue			
	inner join Factory on Factory.FactoryId = Stocktake.Factoryid
	left JOIN Workcenter  ON Stocktake.WorkcenterId = Workcenter.WorkcenterId
	where
		StocktakeId = @I_PKId
			return 0

END


