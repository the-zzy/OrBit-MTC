
-- =============================================
-- Author:		<Chay>
-- Create date: <2017.11.02>
-- Description:	<获取订单列表>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[OrderNamePallet_ViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	select distinct
	    OrderFieldSetting.OrderFieldSettingId,
		OrderFieldSetting.OrderName,
		ProductRoot.ProductName as ProductName,
		OrderFieldSetting.Quantity
	from OrderFieldSetting
	left join Product on Product.ProductId=OrderFieldSetting.ProductId
	left join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
	where OrderFieldSetting.IsClose=0
	order by OrderFieldSetting.OrderName desc

	return 0

END

