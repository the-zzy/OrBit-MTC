

-- =============================================
-- Author:		<benson>
-- Create date: <06  3 2015  9:26AM>
-- Description:	为SMTMountItemReplace创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SMTMountItemReplaceMainView]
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
		SMTMountItemReplaceId,
		SMTMountItemReplace.SMTMountItemId,		
		SMTMountItemReplace.ProductId,
		ProductRoot.ProductName as MaterialName,	
		Product.ProductDescription as MaterialDescription,
		SMTMountItemReplace.IsProtect,
		SysUser.UserName as ModifyUserName,
		SMTMountItemReplace.ModifyDate,
		''AS Password
	FROM        SMTMountItemReplace
	inner join Product on Product.ProductId=SMTMountItemReplace.ProductId
	inner join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
	left join SysUser on SysUser.UserId=SMTMountItemReplace.ModifyUserId
	where SMTMountItemReplaceId=@I_PKId
	
	return 0

END


