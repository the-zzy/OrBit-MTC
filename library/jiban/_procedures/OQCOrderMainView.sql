
-- =============================================
-- Author:		<andraw>
-- Create date: <09  4 2016 12:39PM>
-- Description:	为OQCOrder创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OQCOrderMainView]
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
	
				OQCOrder.OQCOrderId,
                --OQCOrderName,
				--(case when AffirmResult='0'  then '待检'  when AffirmResult='1' then '合格' else  '不合格' end)   as  AffirmResult,
				OrderFieldSetting.OrderName,
				OQCOrder.OrderFieldSettingId,
				Product.ProductId,
				OrderFieldSetting.SOName,
				ProductRoot.ProductName,
				Product.ProductDescription,
				OQCOrder.AffirmDate,
				SysUser.UserName AffirmPerson 
			FROM     OQCOrder
			                           left join SysUser on SysUser.UserId=OQCOrder.UserId
									           left join Product on Product.ProductId=OQCOrder.ProductId
								                       left join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
								                                left join OrderFieldSetting on OrderFieldSetting.OrderFieldSettingId=OQCOrder.OrderFieldSettingId
			                                      where OQCOrderId=@I_PKId
			return 0

END