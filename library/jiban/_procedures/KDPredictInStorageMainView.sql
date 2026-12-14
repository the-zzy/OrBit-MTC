
-- =============================================
-- Author:		<benson>
-- Create date: <12 12 2016 12:35PM>
-- Description:	为KDPredictInStorage创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[KDPredictInStorageMainView]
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
		KDPredictInStorage.KDPredictInStorageId,   
		KDPredictInStorage.OrderName,
		KDPredictInStorage.SOName,
		KDOrderInfo.ProductCode as ProductName,
		KDPredictInStorage.FactoryName,
		Site.SiteName,
		KDPredictInStorage.Operator,
		KDPredictInStorage.CreateDate
	FROM        KDPredictInStorage
	inner join KDOrderInfo on KDOrderInfo.OrderName=KDPredictInStorage.OrderName
	left join Site on Site.SiteId=KDPredictInStorage.SiteId
	where KDPredictInStorageId=@I_PKId
	return 0

END