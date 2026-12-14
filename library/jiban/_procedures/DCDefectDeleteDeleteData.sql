


-- =============================================
-- Author:		<Phoenix>
-- Create date: <2017.1.19>
-- Description:	<获取DCDefectScan的导航树>
-- Rev: 10.00
-- =============================================
CREATE  PROCEDURE [dbo].[DCDefectDeleteDeleteData]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKid char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个Delete过程中实现.
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	declare  @LotId char(12)='',
	@WorkflowId char(12)='',
	@LotSN nvarchar(50)='',
	@WorkflowDefectid char(12)=''
	
	select @LotId=LotId,@LotSN=LotSN,@WorkflowId=WorkflowId from DCDefectScan where DCDefectScanId = @I_PKId
	if exists(select 1 from lot where  LotId=@LotId and LotStatus=1)
	begin
		set @I_ReturnMessage='ServerMessage:维修数据['+@LotSN+']没有失效,不允许删除!'
		return -1
	end

	select @WorkflowDefectid=WorkflowDefectId  from WorkflowDefect where DefectDataId=
	(select DCDefectScanId from DCDefectScan where DCDefectScanId = @I_PKId)
	if isnull(@WorkflowDefectid,'')<>''
	begin
		--获取删除前的记录	
  		declare @FieldsChanged nvarchar(max)
		EXEC	SysGetTableFieldsCombine 'WorkflowDefect',@WorkflowDefectid,@FieldsChanged output

		delete from WorkflowDefectItem where WorkflowDefectid =@WorkflowDefectid 	

		delete from WorkflowDefect where DefectDataId=
		(select DCDefectScanId from DCDefectScan where DCDefectScanId = @I_PKId)

		--将所做的删除写入修改历史中
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = 'WorkflowDefect',
				@TablePKId = @WorkflowDefectid ,
				@ModifyType = 'Delete',
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged
		 --获取删除前的记录	
  		set @FieldsChanged=''
		EXEC	SysGetTableFieldsCombine 'DCDefectScan',@I_PKId,@FieldsChanged output
		delete from DCDefectScan where (DCDefectScanId = @I_PKId)

		--将所做的删除写入修改历史中
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = 'DCDefectScan',
				@TablePKId = @I_PKId ,
				@ModifyType = 'Delete',
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged
	end

END



