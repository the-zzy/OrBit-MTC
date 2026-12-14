
-- =============================================
-- Author:		<administrator>
-- Create date: <10 28 2014  7:22PM>
-- Description:	为GageTable创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[GageTableSaveData]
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
@Types  nvarchar(20)='',
@CategoryCode  nvarchar(20)='',
@Model  nvarchar(100)='',
@TypeId CHAR(12),
@UsageUOM NVARCHAR( 10)='',
@UsageUOMId CHAR( 12)='',
@ProductRootId	char(12)='',
@CategorySPC NVARCHAR( 30)=''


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
	set @ModifyObject='GageTable'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	END
    
		--判断是否有命名冲突
	if exists(SELECT   ProductRoot.ProductRootId
FROM      ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId where ProductName=@CategoryCode AND product.ProductId !=@I_PKId )
		BEGIN
           DECLARE @readdesc NVARCHAR( 30)
		     SELECT    @readdesc=Product.ProductDescription
FROM      Product INNER JOIN
                ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId
				WHERE ProductRoot.ProductName=@CategoryCode
				IF @readdesc IS NULL SET @readdesc=''
			set @I_ReturnMessage='ServerMessage:该编码已经存在!,被['+@readdesc+']使用!,并且全局唯一'
			set @I_ExceptionFieldName='ProductName'
			return -1
		END
     
   --判断是否是新增的记录
	if not exists(select ProductId from Product where ProductId=@I_PKId)
	begin
		 
		--判断是否要增加ProductRoot
	 
			--申请主PK
			EXEC	[dbo].[SysGetObjectPKId]
					@ObjectName = 'ProductRoot',
					@PKID=@ProductRootId OUTPUT	



			Insert into ProductRoot (
					ProductRootId,
					ProductName,
					DefaultProductId,
					ProductFamilyId
					)
					values(
					@ProductRootId,
					@CategoryCode,
					@I_PKId,
					@TypeId
					)
					--执行主表的Insert
		Insert into Product (
				ProductId,
				ProductRootId,
				ProductRevision,
				ProductDescription,
				UsageUOMId,
				IsActivity,
				IsDefaultProduct,
				ProductDescription_1
				) 
				values(
				@I_PKId,
				@ProductRootId,
				'1.0',
				@Model,
				@UsageUOMId,
				'1',
				'1',
				@CategorySPC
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

				begin tran
			update ProductRoot set 
					ProductName=@CategoryCode,
					ProductFamilyId=@TypeId
					where ProductRootId=@ProductRootId
		commit tran

		begin tran
			update Product set
					ProductDescription=@Model ,
					UsageUOMId=@UsageUOMId ,
					ProductDescription_1=@CategorySPC					 
					where ProductId = @I_PKId 
		 commit tran 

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
					--返回默认值产品ID
	declare @ProductId char(12)
	select @ProductId=ProductId from product where productRootId=@ProductRootId and 
			IsDefaultProduct=1
	set @I_ReturnMessage=@ProductId
		return 0

END



