

-- =============================================
-- Author:		<benson>
-- Create date: <03 24 2015 11:18AM>
-- Description:	为CollectItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[CollectItemMainView]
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
		CollectItem.CollectItemId,
        CollectItem.CollectItemName,
        CollectItem.ItemDescription,
		CollectItem.IsSole,
		CollectItem.IsEqual,
		CollectItem.IsInternalLot,
        CollectItem.IsInspectRule,
        CollectItem.IsInspectPN,	
		CollectItem.IsEqualStep,
		CollectItem.IsField,
		SysUser1.UserName as CreateUserName,
		SysUser2.UserName as ModifyUserName,
        CollectItem.ModifyDate
	FROM        CollectItem
	left join SysUser SysUser1 on SysUser1.UserId=CollectItem.CreateUserId
	left join SysUser SysUser2 on SysUser2.UserId=CollectItem.ModifyUserId
	where CollectItemId=@I_PKId
	return 0

END
