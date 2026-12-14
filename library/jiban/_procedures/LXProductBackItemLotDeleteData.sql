
-- =============================================
-- Author:		<HUALEI01>
-- Create date: <06  4 2020  9:25AM>
-- Description:	删除LXProductBackItemLot表的数据
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LXProductBackItemLotDeleteData]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',			--插件命令
@I_OrBitUserId char(12)='',				--用户ID
@I_OrBitUserName nvarchar(100)='',		--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',		--资源名
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_PKId char(12)='',					--主键
@I_ParentPKId char(12)='',				--用于过滤的上级主键
@I_Parameter nvarchar(max)=''			--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行Delete
	--如果您不了解Delete过程如何编写，请参考我们提供的示例_SampleProjectDeleteData
	--获取删除前的记录	

		   SET @I_ReturnMessage = 'ServerMessage:不允许删除!'
	   RETURN -1


	declare @ProductBackStatus nvarchar(50)=''
	declare @Qty decimal(18,6)=0
	declare @LXProductBackId char(12)=''

	select @ProductBackStatus=ProductBackStatus from LXProductBack where LXProductBackId=
	(select LXProductBackId from LXProductBackItem where LXProductBackItemId=@I_ParentPKId)
	
	if isnull(@ProductBackStatus,'')<>'30'
	begin
	   SET @I_ReturnMessage = 'ServerMessage:零星退料单状态不是正在进行,不能删除!'
	   RETURN -1
	end
	
  	declare @FieldsChanged nvarchar(max)
	EXEC	SysGetTableFieldsCombine 'LXProductBackItemLot',@I_PKId,@FieldsChanged output
    
	select @Qty=isnull(sum(Qty),0) from LXProductBackItemLot where LXProductBackItemLotId = @I_PKId

	update LXProductBackItem set StartUpQty=isnull(StartUpQty,0)-@Qty
	where LXProductBackItemId=@I_ParentPKId

	delete WW_RMInventory where LotSN in(select LotSN from LXProductBackItemLot where LXProductBackItemLotId = @I_PKId)
	delete LXProductBackItemLot where LXProductBackItemLotId = @I_PKId 

	select @LXProductBackId=LXProductBackId from LXProductBackItem where LXProductBackItemId=@I_ParentPKId

	if not exists(select 1 from LXProductBack LX 
	inner join LXProductBackItem LXP on LX.LXProductBackId=LXP.LXProductBackId
	inner join LXProductBackItemLot LXB on LXP.LXProductBackItemId=LXB.LXProductBackItemId
	where LX.LXProductBackId=@LXProductBackId)
	begin
	     update LXProductBack set ProductBackStatus='20' where LXProductBackId=@LXProductBackId
	end

	--将所做的删除写入修改历史中
	EXEC	[dbo].[SysWriteInModifyHistory]
			@ObjectName = 'LXProductBackItemLot',
			@TablePKId = @I_PKId ,
			@ModifyType = 'Delete',
			@UserName = @I_OrBitUserName,
			@ModifyHistory =  @FieldsChanged

END


