
-- =============================================
-- Author:		<phoenix>
-- Create date: <08 25 2016 10:46PM>
-- Description:	为SMTCapacity创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SMTCapacityMainView]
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
                PCBModel,
				a.ProductId,
                c.ProductName,
                WorkcenterModel,
                Side,
                StandardCapacity,
                a.ModifyDate,
                CreateUserId
			FROM        SMTCapacity a
			left join Product  b on a.ProductId=b.ProductId
			left join ProductRoot c on b.ProductId=c.DefaultProductId 
			where SMTCapacityId=@I_PKId
			return 0

END