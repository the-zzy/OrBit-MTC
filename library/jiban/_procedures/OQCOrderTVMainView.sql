
-- =============================================
-- Author:		<andraw>
-- Create date: <09  4 2016 12:39PM>
-- Description:	为OQCOrderTV创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OQCOrderTVMainView]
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
		OQCOrderTV.OQCOrderTVId,
		OrderFieldSetting.OrderName,
		OQCOrderTV.OrderFieldSettingId,
		Product.ProductId,
		OrderFieldSetting.SOName,
		CASE OQCOrderTV.AffirmResult 
			when '0' then '待检' 
			when '1' then '合格' 
			when '2' then '不合格' 
			when '3' then '免检' end as AffirmResult,
		ProductRoot.ProductName,
		Product.ProductDescription,
		SysUser2.UserName as CreateUserName,
		OQCOrderTV.CreateDate,
		OQCOrderTV.AffirmDate,
		SysUser.UserName as AffirmPerson 
	FROM     OQCOrderTV
	left join SysUser on SysUser.UserId=OQCOrderTV.AffirmUserId
	left join SysUser SysUser2 on SysUser2.UserId=OQCOrderTV.UserId
	left join Product on Product.ProductId=OQCOrderTV.ProductId
	left join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
	left join OrderFieldSetting on OrderFieldSetting.OrderFieldSettingId=OQCOrderTV.OrderFieldSettingId
	where OQCOrderTVId=@I_PKId
	return 0

END