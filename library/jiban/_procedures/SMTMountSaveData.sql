-- =============================================
-- Author:		<administrator>
-- Create date: <09  1 2009  6:28PM>
-- Description:	为MOSMTMount创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SMTMountSaveData]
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
@SMTMountId char(12)='',
@SMTMountName nvarchar(50)='',
@IsActivity bit=0,
@SMTMountDescription nvarchar(500)='',
@MachineNumber varchar(30)='',
@WorkcenterId char(12)='',
@WorkcenterName nvarchar(50)='',
@ProductDescription nvarchar(100)='',
@MachineModel nvarchar(100)='',
@MOId char(12)='',
@MOName nvarchar(50)='',
@Side varchar(10)='',
@UploadFileName nvarchar(100)='',
@UploadSheetName nvarchar(50)='',
@ModifyDate datetime=null,
@ProductId char(12)='',
@ProductName nvarchar(50)='',
@CreateDate datetime=null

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

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='SMTMount'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	set @I_ReturnMessage='ServerMessage:不允许新建、编辑!'
	return -1

    --各种规则检查段开始
	--判断是否有命名冲突
	if exists(select SMTMountId from SMTMount where SMTMountId != @I_PKId)		
	begin
		set @I_ReturnMessage='NamingConflicts'
		set @I_ExceptionFieldName='POName'
		return -1
	end

	--判断是否是新增的记录
	if not exists(select SMTMountId from SMTMount where SMTMountId = @I_PKId)
	begin		
		--新增
		--执行主表的Insert
		Insert into SMTMount(
				SMTMountId ,
				SMTMountName ,
				SMTMountDescription ,
				ProductId,
				MOId,
				MachineModel,
                MachineNumber,
                WorkcenterId,
                Side,
				UploadFileName
				) 
			values(
				@I_PKId,
				@SMTMountName,
				@SMTMountDescription,
				@ProductId,
				@MOId,
				@MachineModel,
                @MachineNumber,
                @WorkcenterId,
                @Side,
				@UploadFileName
				)

		set @I_IsNewRow=1		
		set @ModifyType='Insert'

		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

	end
    else
	begin
		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

		--更新
		begin tran  
			update SMTMount set
				IsActivity=@IsActivity,
				SMTMountName=@SMTMountName,
				SMTMountDescription=@SMTMountDescription,
				MOId=@MOId,
				MachineModel=@MachineModel,
				ProductId=@ProductId,
				WorkcenterId=@WorkcenterId,
				MachineNumber=@MachineNumber,
				Side=@Side
			where SMTMountId = @I_PKId 
		commit tran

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

	IF EXISTS(SELECT 1 FROM dbo.StockListSMTMount a INNER JOIN dbo.SMTMountitem b ON b.SMTMountItemId=a.SMTMountItemId
			  INNER JOIN dbo.SMTMount c ON c.SMTMountId=b.SMTMountId WHERE c.SMTMountId = @I_PKId)       -----------raoym 20240727
	BEGIN
	

		SELECT a.StockListId INTO #tempid FROM dbo.StockListSMTMount a (NOLOCK) INNER JOIN dbo.SMTMountitem b (NOLOCK) ON b.SMTMountItemId=a.SMTMountItemId
			  INNER JOIN dbo.SMTMount c (NOLOCK) ON c.SMTMountId=b.SMTMountId WHERE c.SMTMountId = @I_PKId

			  DELETE   FROM StockListSMTMount WHERE StockListId IN(SELECT StockListId FROM #tempid)

	END
	return 0

END




