
-- =============================================
-- Author:		<YF1002>
-- Create date: <11 19 2020  2:44PM>
-- Description:	为ForCastorBom创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ForCastorBomMainView]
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
                b.ModelName,a.ForcastQty, a.DonQty,
				a.ProductName,a.StartDate,a.PlanDayQty,
				b.ProductDescription,        			
                a.BomQty,
                a.Capacity,
				a.PlandDays,	
                a.ForCastorItemID,
				 a.Productid,
                a.CreateUserid,MachineModel
               
			FROM        ForCastorBom a
			   INNER JOIN dbo.ForCastorItem b ON b.ForCastorItemid = a.ForCastorItemID

			where ForCastorBomId=@I_PKId
			return 0

END