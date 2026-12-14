

-- =============================================
-- Author:		<1001815>
-- Create date: <01  9 2019  4:43PM>
-- Description:	为ProductPlan创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductPlanSaveData]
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
@conn_id  nvarchar(50)='',
@batch_id  nvarchar(50)='',
@lifnr  nvarchar(50)='',
@plan_date  datetime=null,
@group_level  nvarchar(50)='',
@project  nvarchar(50)='',
@product_id  nvarchar(50)='',
@product_desc  nvarchar(200)='',
@product_type  nvarchar(50)='',
@sku  nvarchar(50)='',
@sku_desc  nvarchar(200)='',
@plan_quan  bigint=0,
@actual_quan  bigint=0,
@unit  nvarchar(50)='',
@memo  nvarchar(200)='',
@responsible  nvarchar(50)='',
@reason  nvarchar(200)='',
@IsUpload int =0,
@IsCancel  bit=0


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

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='ProductPlan'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	--各种规则检查段开始
	--判断是否有命名冲突
	-- if exists(select XXXXId from XXXX 
	--	where XXXXName=@XXXXName and XXXId  != @I_PKId)		
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='XXXName'
	--		return -1
	--	end

	set @batch_id=@I_PKId
	set @product_type='1'
	set @lifnr='107010'
	set @conn_id=@lifnr+'_'+CONVERT(nvarchar(50), @plan_date, 23)+'_'+SUBSTRING(sys.fn_sqlvarbasetostr(HASHBYTES('MD5', 'sd')), 3, 32)

	if ISNULL(@group_level,'')=''
	begin
	   set @I_ReturnMessage='ServerMessage：生产阶段不可为空!'
	   return -1
	end

    if not exists(SELECT ProductPlanId FROM ProductPlan WHERE ProductPlanId=@I_PKId)
		begin
		Insert into ProductPlan(
				 ProductPlanId,
				 conn_id,
				 batch_id,
				 lifnr,
				 plan_date,
				 group_level,
				 project,
				 product_id,
				 product_desc,
				 product_type,
				 sku,
				 sku_desc,
				 plan_quan,
				 actual_quan,
				 unit,
				 memo,
				 responsible,
				 reason,
				 IsCancel,
				 CreateDate
      )Values(
				 @I_PKId,
				 @conn_id,
				 @batch_id,
				 @lifnr,
				 @plan_date,
				 @group_level,
				 @project,
				 @product_id,
				 @product_desc,
				 @product_type,
				 @sku,
				 @sku_desc,
				 @plan_quan,
				 @actual_quan,
				 @unit,
				 @memo,
				 @responsible,
				 @reason,
				 @IsCancel,
				 GETDATE())

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
			select  @IsUpload=ISNULL(IsUpload,0) from ProductPlan where ProductPlanId=@I_PKId
			if ISNULL(@IsUpload,0)=0
			begin
				--获更新前的记录
				EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output
				Update ProductPlan set 
			    conn_id=@conn_id,
			    batch_id=@batch_id,
			    lifnr=@lifnr,
			    plan_date=@plan_date,
			    group_level=@group_level,
			    project=@project,
			    product_id=@product_id,
			    product_desc=@product_desc,
			    product_type=@product_type,
			    sku=@sku,
			    sku_desc=@sku_desc,
			    plan_quan=@plan_quan,
			    actual_quan=@actual_quan,
			    unit=@unit,
			    memo=@memo,
			    responsible=@responsible,
			    reason=@reason,
				IsUpload=0
			    WHERE ProductPlanId=@I_PKId

				 set @ModifyType='Update'
				--获更新后的记录,并进行比较
				EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
				EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT
			end
			else
			begin
				set @I_ReturnMessage='已上传数据不可修改!'
				return -1
			end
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
