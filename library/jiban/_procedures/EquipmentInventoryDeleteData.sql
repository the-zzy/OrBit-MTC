
-- =============================================
-- Author:		<administrator>
-- Create date: <12 16 2015  3:10PM>
-- Description:	删除EquipmentInventory表的数据
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EquipmentInventoryDeleteData]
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
@I_Parameter nvarchar(100)=''			--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行Delete
	--如果您不了解Delete过程如何编写，请参考我们提供的示例_SampleProjectDeleteData
	--获取删除前的记录	
		DECLARE @planstatus CHAR( 1),@isenable bit
	SELECT @planstatus=PlanStatus,@isenable=isEnable   FROM dbo.EquipmentInventory WHERE EquipmentInventoryId =@I_PKId 
	  IF @planstatus ='0' AND @isenable='1'
	  BEGIN   ---允许盘点操作，但还没有操作的情况
	       
	  		set @I_ReturnMessage='ServerMessage:该计划的状态不允许删除!'
			 
			return -1
      END
	  IF @planstatus='1'  ---正在操作的情况下
	  BEGIN
	  set @I_ReturnMessage='ServerMessage:该计划正在操作不允许删除!'
			 
			return -1
      END      
       IF @planstatus IN ('2','3') AND @isenable='0'
	  BEGIN
	       ---计划关闭或自动完成后，看能不能删除数据就要判断子表有没有盘点数据如果有则不允许删除
		    IF EXISTS ( SELECT * FROM dbo.EquipmentInventoryDetail WHERE EquipmentInventoryId =@I_PKId AND IsPanDian ='1')
			begin
	  		set @I_ReturnMessage='ServerMessage:该计划有盘点数据，不允许删除!'
			 
			return -1
			 end
      end
  	declare @FieldsChanged nvarchar(max)
	EXEC	SysGetTableFieldsCombine 'EquipmentInventory',@I_PKId,@FieldsChanged output

	delete EquipmentInventory where EquipmentInventoryId = @I_PKId 
	DELETE EquipmentInventoryDetail WHERE EquipmentInventoryId = @I_PKId 
	--将所做的删除写入修改历史中
	EXEC	[dbo].[SysWriteInModifyHistory]
			@ObjectName = 'EquipmentInventory',
			@TablePKId = @I_PKId ,
			@ModifyType = 'Delete',
			@UserName = @I_OrBitUserName,
			@ModifyHistory =  @FieldsChanged

END