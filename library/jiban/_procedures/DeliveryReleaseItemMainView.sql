
-- =============================================
-- Author:		<phoenix>
-- Create date: <03 21 2017  2:34PM>
-- Description:	为DeliveryReleaseItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DeliveryReleaseItemMainView]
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
            [dbo].[RemoveZero](a.LineSequence) as LineSequence,	
			[dbo].[RemoveZero](e.ProductName) as ProductName,
			a.Qty,
			d.ProductDescription,    
			b.SOName,
            a.ModifyDate,
            a.SOId,
            a.SOItemId,
            a.ProductId
		FROM        DeliveryReleaseItem a
		left  join SO b on a.SOId=b.SOId
		left join SOItem c on a.SOItemId= c.SOItemId
		left join Product d on a.ProductId=d.ProductId
		left join ProductRoot e on d.ProductRootId=e.ProductRootId
		where DeliveryReleaseItemId=@I_PKId 
		return 0

END