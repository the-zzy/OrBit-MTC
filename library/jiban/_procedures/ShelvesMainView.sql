
-- =============================================
-- Author:		<ldm>
-- Create date: <10 18 2017 11:54AM>
-- Description:	为Shelves创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ShelvesMainView]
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
                Shelves.Flat,
				AreaFlat1 AS WarehouseName,
				AreaFlat2 AS AreaName,
                Shelves.FactoryId,
				Factory.FactoryDescription,
                Shelves.Address,
				IsCancel,
                Shelves.Manager
			FROM        Shelves
			inner join Factory on Factory.FactoryId=Shelves.FactoryId
			where ShelvesId=@I_PKId
			return 0

END