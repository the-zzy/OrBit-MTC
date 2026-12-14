
-- =============================================
-- Author:		<benson>
-- Create date: <07 26 2016  2:05PM>
-- Description:	为SO创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SOMainView]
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
            SO.SOName,
            SO.SODescription,
			so.CustomerId,
            Customer.CustomerName+' '+Customer.CustomerAbbr as CustomerName,
			SO.RequiredDate,SOType,
			Factory1.FactoryName,
			Factory2.FactoryName as DeliveryFactoryName,
            SO.ERPDate,
            SO.ModifyDate,
			SO.XSGJ
		FROM        SO
		left join Customer on Customer.CustomerId=SO.CustomerId
		left join Factory Factory1 on Factory1.FactoryId=SO.FactoryId
		left join Factory Factory2 on Factory2.FactoryId=SO.DeliveryFactoryId
		where SOId=@I_PKId
		return 0

END