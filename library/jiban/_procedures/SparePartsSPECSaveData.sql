 
CREATE PROCEDURE [dbo].[SparePartsSPECSaveData]  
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
@I_Parameter nvarchar(100)='',			--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。
--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--@ProductName nvarchar(50)='',
--@ProductRootId	char(12)='',
--@ProductRevision	nvarchar(20)='',
--@ProductTypeId char(12)='',
--@ProductType nvarchar(50)='',
--@ProductFamilyId	char(12)='',
--@ProductFamilyName	nvarchar(100)='',
--@ProductDescription	nvarchar(1000)='',
@UsageUOMId char(12)='',--使用单位
--@UsageUOM char(10)='',
--@PurchaseUOMId char(12)='',--采购单位
--@PurchaseUOM char(10)='',

--@UOMDescription char(10)='',
--@IsActivity	bit=1,
--@IsDefaultProduct	bit=1,
--@DataStatus char(1)='', 
--@CustomerPN nvarchar(50)='',
--@StandardCost float=null,
--@CurrentCost float=null,
--@Weight float=null,
--@NetWeight float=null,
----@SpecificationGroupId char(12)='',
--@SpecificationGroupName nvarchar(50)='',
--@bomid char(12)='',
--@workflowid char(12)='',
--@bomname nvarchar(50)='',
--@workflowname nvarchar(50)='',
--@CustomerId char(12)='',
--@CustomerName nvarchar(100)='',
--@IsExceedPicking bit=1 ,
--@SafeStorageTime int=0,
--@AQLQualityStandard nvarchar(50) = '',
--@CheckLevelCode nvarchar(50) = '',
--@ProductBarcodeId char(12)='',
--@ProductBarcode nvarchar(50) = '',

@SparePartNO NVARCHAR(30)='',
@SparePartName NVARCHAR(30)='',
@SparePartsTYPE NVARCHAR( 20)='',
@UOMName NVARCHAR(10)=''

AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	--初始化一些变量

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
	set @ModifyObject='Product'
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	--各种规则检查段开始
	--判断是否有命名冲突
	if exists(select ProductRootId from ProductRoot where ProductName=@SparePartNO  )
		BEGIN
           DECLARE @readdesc NVARCHAR( 30)
		     SELECT    @readdesc=Product.ProductDescription
FROM      Product INNER JOIN
                ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId
				WHERE ProductRoot.ProductName=@SparePartNO
				IF @readdesc IS NULL SET @readdesc=''
			set @I_ReturnMessage='ServerMessage:该编码已经存在!,被['+@readdesc+']使用!,并且全局唯一'
			set @I_ExceptionFieldName='ProductName'
			return -1
		end

	--if exists(select ProductId from Product where ProductRevision=@ProductRevision and ProductId != @I_PKId
	--		  And ProductRootId = @ProductRootId)
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='ProductRevision'
	--		return -1
	--	end

	--所编辑的当前子项默认产品为真时，应保持为真
	--declare @DefaultProduct bit
	--select @DefaultProduct=IsDefaultProduct from Product where ProductId=@I_PKId
	--if @DefaultProduct =1 and @IsDefaultProduct=0
	--   set	@IsDefaultProduct=1

	----当初次创建产品时，也应将子项默认产品置为真
	--if @ProductRootId=''
	--	set	@IsDefaultProduct=1

	--if 	@IsDefaultProduct=1
	--begin
	--	begin tran		
	--		update Product set 
	--				IsDefaultProduct=0 
	--		where ProductRootId=@ProductRootId
	--	commit tran
	--	begin tran		
	--		update ProductRoot set 
	--				DefaultProductId=@I_PKId 
	--		where ProductRootId=@ProductRootId
	--	commit tran	
	--end


	 --规则检查段结束

	 DECLARE @ProductRootId CHAR( 12)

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
					@SparePartNO,
					@I_PKId,
					'PDF100000057'
					)
 

		--新增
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
				@SparePartName,
				@UsageUOMId,
				'1',
				'1',
				@SparePartsTYPE
				)


		set @I_IsNewRow=1		
		set @ModifyType='Insert'
		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

	end
    else
	begin

	   --更新
		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output


		begin tran
			update ProductRoot set 
					ProductName=@SparePartNO
					where ProductRootId=@ProductRootId
		commit tran

		begin tran
			update Product set
					ProductDescription=@SparePartName,
					ProductDescription_1=@SparePartsTYPE ,
					UsageUOMId=@UsageUOMId 
					 
					where ProductId = @I_PKId 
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


	--返回默认值产品ID
	declare @ProductId char(12)
	select @ProductId=ProductId from product where productRootId=@ProductRootId and 
			IsDefaultProduct=1
	set @I_ReturnMessage=@ProductId
	return 0
    
END









