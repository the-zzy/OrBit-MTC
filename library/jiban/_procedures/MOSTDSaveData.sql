

-- =============================================
-- Author:		<administrator>
-- Create date: <09  1 2009  8:04AM>
-- Description:	为MO创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MOSTDSaveData]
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
@MOId char(12)='',
@MOName nvarchar(50)='',
@MOTypeId char(12)='',
@MOType nvarchar(50)='', 
@MOStatus char(2)='',
@MODescription nvarchar(1000)='',
@ProductId char(12)='', 
@ProductName nvarchar(50)='',
@ProductDescription nvarchar(1000)='',
@PlannedDateFrom datetime=null, 
@PlannedDateTo datetime =null, 
@ExecuteDateFrom datetime=null,
@ExecuteDateTo datetime=null,
@MOQtyRequired int=null,
@MOQtyDone int=null,
@WorkflowId char(12)='',
@WorkflowName nvarchar(50)='',
@CreateUserName nvarchar(100)='', 
@CreateDate datetime=null,
@ModifyDate datetime=null,
@ApproveUserName nvarchar(100)='', 
@ApproveDate datetime=null,
@FactoryName nvarchar(50)='',
@SOName nvarchar(50)='',
@MOERPStatus nvarchar(50)='',
@MOQtyStart  int=NULL,
@OrganID  NVARCHAR(20)='',
@BatchNum  NVARCHAR(20)='',
@DataValue  VARCHAR(12)='',
@NoStartqty DECIMAL(18,0)=0,
@MaterialType Varchar(10)='',
@MOQtyExtendAllow bigint=NULL


--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

	declare @ModifyObject nvarchar(50)
	declare @ModifyType nvarchar(20)
	declare	@return_value int
	declare @S_ReturnMessage nvarchar(100)
	declare @FieldsValueOld nvarchar(max)
	declare @FieldsValueNew nvarchar(max)
	declare @FieldsChanged nvarchar(max)
	DECLARE @Lotworkflowid VARCHAR(12)=''


	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='MO'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	if not exists(select MOId from MO where MOId = @I_PKId)
	begin		
		set @I_ReturnMessage='ServerMessage:不允许新建!'
		return -1
    end
    else
    begin
		--获更新前的记录
		--SELECT * FROM mo WHERE moname = '001010311629'
		--SELECT * FROM lot WHERE moid = 'MOD100005LV8'
		--SELECT * FROM dbo.SpecificationRoot WHERE DefaultSpecificationId = 'SPE1000001A6'

		--SELECT * FROM dbo.SysUser WHERE USERID = 'SUR10000036C'
		
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld OUTPUT
        
		DECLARE @moworkflowid CHAR(12) =''
		SELECT @moworkflowid=WorkflowId FROM mo WHERE MOId = @I_PKId  -----取工单工作流 
		SELECT * FROM lot WHERE MOId=@I_PKId

		IF EXISTS(SELECT TOP 1 1 FROM lot WITH(NOLOCK) WHERE moid = @I_PKId AND WorkflowId <> @WorkflowId AND ISNULL(WorkflowId,'')<> '' AND LEFT(lotsn,3) <> 'BOT' )
		 AND @lotworkflowid = @moworkflowid  -------raoym 20240724
		BEGIN
          	set @I_ReturnMessage='ServerMessage:批号已启动，不允许单独更改工作流!，只能通过更换工作流进行更换！' + @lotworkflowid +'//'+@moworkflowid
		    RETURN -1
		end

		--begin tran  
		
			update MO set
				WorkflowId=@WorkflowId,OrganID = @OrganID,BatchNum=@BatchNum
			where MOId = @I_PKId 
       -- commit tran       
        
		set @ModifyType='Update'

		--获更新后的记录,并进行比较
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
		EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

    end
		
	--最后将所做的修改写入修改历史中
	if @FieldsChanged<>''	
	EXEC	[dbo].[SysWriteInModifyHistory]
			@ObjectName = @ModifyObject,
			@TablePKId = @I_PKId ,
			@ModifyType = @ModifyType,
			@UserName = @I_OrBitUserName,
			@ModifyHistory =  @FieldsChanged

     return 0
END
