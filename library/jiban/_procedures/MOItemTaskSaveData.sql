-- =============================================
-- Author:		<administrator>
-- Create date: <04  6 2011 10:11AM>
-- Description:	为MOItemTask创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
Create PROCEDURE [dbo].[MOItemTaskSaveData]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_IsNewRow bit = 0 output,				--向客户端报告是否是新行
@I_ExceptionFieldName nvarchar(100)='' output, --向客户端报告引起冲突的字段
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) = '',				--主键
@I_SourcePKId char(12)='',			--执行拷贝时传入的源主键  
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)='',		--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！

@ProductName nvarchar(50)='',
@ProductDescription nvarchar(50)='',
@ExecuteDateFrom  datetime=null,
@ExecuteDateTo  datetime=null,
@WorkcenterId  char(12)='',
@WorkcenterName nvarchar(50)='',
@ShiftId  char(12)='',
@ShiftName nvarchar(50)='',
@TaskPlannedQty  int=0,
@TaskStatus  char(1)='',
@TaskPriorityLevel  char(5)=''


--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;

	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

	declare @ModifyObject nvarchar(50)
	declare @ModifyType nvarchar(20)
	declare	@return_value int
	declare @S_ReturnMessage nvarchar(100)

	declare @FieldsValueOld nvarchar(max)
	declare @FieldsValueNew nvarchar(max)
	declare @FieldsChanged nvarchar(max)
	declare @MOItemQtyRequired int
	declare @MOItemTaskSumQty int

	declare @ProductId char(12)
	declare @MOId char(12)
	declare @MOItemId char(12)
	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='MOItemTask'   --这里必须要是当前操作的表名
	set @ModifyType =''
	--任务数量管控
	Select @MOItemTaskSumQty=SUM(TaskPlannedQty) From MOItemTask
    Where MOItemId=@I_ParentPKId and MOItemTaskId<>@I_PKId
	Select @ProductId=ProductId,@MOId=MOId,@MOItemQtyRequired=ItemQtyRequired From MOItem
	Where MOItemId=@I_ParentPKId
	
	IF @MOItemTaskSumQty+@TaskPlannedQty>@MOItemQtyRequired
	Begin
		set @I_ReturnMessage='ServerMessage:任务总数不能大于工单明细总需求数'
		return -1
	End

	--工单已完工则禁止创建任务
	IF Exists(Select MOId From MO Where MOId=@MOId and MOStatus in ('5','6','7','8','9','P'))
	Begin
		set @I_ReturnMessage='ServerMessage:工单已关闭，不能增加任务'
		return -1
	End

	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

    if not exists(SELECT MOItemTaskId FROM MOItemTask WHERE MOItemTaskId=@I_PKId)
		begin


---申请MOItemTaskName
		declare @MOItemTaskName nvarchar(50)
		declare @MProductName nvarchar(50)
		SELECT @MProductName=ProductName FROM dbo.ProductRoot WHERE DefaultProductId=@ProductId

		SELECT  @MOItemTaskName=MAX(MOItemTaskName)+1 FROM MOItemTask 
		WHERE MOItemId=@I_ParentPKId AND @ProductId=ProductId AND @MOId=MOId

		if len(@MOItemTaskName)>0 and @MOItemTaskName<>''
		begin
				set  @MOItemTaskName=RIGHT('000'+@MOItemTaskName,4) 
		end
		else
		begin
				set  @MOItemTaskName=RIGHT('0001',4) 
		end
		---判断是否是APS产生的主键
		if len(ltrim(rtrim(@I_PKId)))<>12
		begin
			EXEC	[dbo].[SysGetObjectPKId]
			@ObjectName = 'MOItemTask',
			@PKID=@I_PKId OUTPUT	
		end

		Insert into MOItemTask(
				 MOItemTaskId,
			     MOItemTaskName,
				 MOId,
				 MOItemId,
				 ProductId,
				 ExecuteDateFrom,
				 ExecuteDateTo,
				 WorkcenterId,
				 ShiftId,
				 TaskPlannedQty,
				 TaskStatus,
				 TaskPriorityLevel
      )Values(
				 @I_PKId,
                 @MOItemTaskName,
				 @MOId,
				 @I_ParentPKId,
				 @ProductId,
				 @ExecuteDateFrom,
				 @ExecuteDateTo,
				 @WorkcenterId,
				 @ShiftId,
				 @TaskPlannedQty,
				 @TaskStatus,
				 @TaskPriorityLevel)


---------APS 返回结果
            SELECT   MOItemTaskId as 'ID',@MProductName+'_'+@MOItemTaskName as 'Name' FROM MOItemTask WHERE MOItemTaskId=@I_PKId
			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				Update MOItemTask set 
			    ExecuteDateFrom=@ExecuteDateFrom,
			    ExecuteDateTo=@ExecuteDateTo,
			    WorkcenterId=@WorkcenterId,
			    ShiftId=@ShiftId,
			    TaskPlannedQty=@TaskPlannedQty,
			    TaskStatus=@TaskStatus,
			    TaskPriorityLevel=@TaskPriorityLevel WHERE MOItemTaskId=@I_PKId

			 set @ModifyType='Update'
			--获更新后的记录,并进行比较
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
			EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

		end

    	--最后将所做的修改入修改历史中
		if @FieldsChanged<>''
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = @ModifyObject,
				@TablePKId = @I_PKId ,
				@ModifyType = @ModifyType,
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged

		return 0

END