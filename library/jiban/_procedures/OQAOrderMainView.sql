
-- =============================================
-- Author:		<Andraw>
-- Create date: <05 17 2016 10:10AM>
-- Description:	为OQAOrder创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OQAOrderMainView]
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
				OQAOrder.OQAOrderId,
                OQAOrderName,
				OQAOrder.AffirmDate,
				SysUser.UserName AffirmPerson ,
				OQAOrder.OrderFieldSettingId,
				Product.ProductId,
				--(case when AffirmResult='0'  then '待检'  when AffirmResult='1' then '合格' else  '不合格' end)   as  AffirmResult,
				OrderFieldSetting.OrderName,
				OrderFieldSetting.SOName,
				ProductRoot.ProductName,
				Product.ProductDescription,
		
                StandardQty,
                RealQty,
                SendCheckDate
				
            
			FROM        OQAOrder
					left join Product on Product.ProductId=OQAOrder.ProductId
								left join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
								        left join OrderFieldSetting on OrderFieldSetting.OrderFieldSettingId=OQAOrder.OrderFieldSettingId
										    left join SysUser on SysUser.UserId=OQAOrder.UserId
			 
			where OQAOrderId=@I_PKId
			return 0

			
END