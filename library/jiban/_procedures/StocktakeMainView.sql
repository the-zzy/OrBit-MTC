
-- =============================================
-- Author:		<neil>
-- Create date: <03 27 2012  2:13PM>
-- Description:	为Stocktake创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StocktakeMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT     a.StocktakeName, a.StocktakeDescription, a.StocktakeDate, d.ParameterDescription AS StocktakeType, a.StocktakeType AS StocktakeTypeId, a.StocktakeUser, 
                      a.WorkcenterId, b.WorkcenterName, a.CellId,a.Factoryid,
                       a.ApproveUserId,e.UserName AS ApproveUserName, a.ApproveDate, c.UserName AS CreateUser, a.CreateUserId, a.CreateDate
			FROM         Stocktake AS a LEFT OUTER JOIN
                      Workcenter AS b ON a.WorkcenterId = b.WorkcenterId LEFT OUTER JOIN
                      SysUser as e on a.ApproveUserId = e.UserId LEFT OUTER JOIN
                      SysUser AS c ON a.CreateUserId = c.UserId LEFT OUTER JOIN
                          (SELECT     ParameterId, ParameterValue, ParameterDescription
                            FROM          SysParameter
                            WHERE      (ParameterName = '[Stocktake Type]')) AS d ON a.StocktakeType = d.ParameterValue
			where StocktakeId=@I_PKId
			return 0

END