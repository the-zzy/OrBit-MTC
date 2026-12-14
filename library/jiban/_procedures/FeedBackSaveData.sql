
-- =============================================
-- Author:		<1001714>
-- Create date: <09  1 2021  9:34PM>
-- Description:	为FeedBack创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
create PROCEDURE [dbo].[FeedBackSaveData]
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
@FeedBackBatch  varchar(20)='',
@ProductId  char(12)='',
@ProductName  varchar(50)='',
@SOName  varchar(20)='',
@ModelName  varchar(50)='',
@CustomerId  char(12)='',
@CustomerAbbr  nvarchar(20)='',
@FeedBackQty  numeric(18,4)=0,	 
@IsFeedBack  bit=0,
@FeedBackDate  datetime=null,
@Customer_KEY  varchar(50)='',
@CustomerPN  varchar(20)='',
@CustProductName  varchar(50)='',
@busi_type  varchar(10)='',
@FeedBackUserId  varchar(12)='',
@MOQtyRequired  numeric(18,4)=0,	 
@MOList  varchar(30)='',
@PrdDate  datetime=null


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
	set @ModifyObject='FeedBack'   --这里必须要是当前操作的表名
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

    if not exists(SELECT FeedBackId FROM FeedBack WHERE FeedBackId=@I_PKId)
		begin
		Insert into FeedBack(
				 FeedBackBatch,
				 ProductId,
				 ProductName,
				 SOName,
				 ModelName,
				 CustomerId,
				 CustomerAbbr,
				 FeedBackQty,
				 IsFeedBack,
				 FeedBackDate,
				 Customer_KEY,
				 CustomerPN,
				 CustProductName,
				 busi_type,
				 FeedBackUserId,
				 MOQtyRequired,
				 MOList,
				 PrdDate,
				 FeedBackId
      )Values(
				 @FeedBackBatch,
				 @ProductId,
				 @ProductName,
				 @SOName,
				 @ModelName,
				 @CustomerId,
				 @CustomerAbbr,
				 @FeedBackQty,
				 @IsFeedBack,
				 @FeedBackDate,
				 @Customer_KEY,
				 @CustomerPN,
				 @CustProductName,
				 @busi_type,
				 @FeedBackUserId,
				 @MOQtyRequired,
				 @MOList,
				 @PrdDate,
				 @I_PKId)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				Update FeedBack set 
			    FeedBackBatch=@FeedBackBatch,
			    ProductId=@ProductId,
			    ProductName=@ProductName,
			    SOName=@SOName,
			    ModelName=@ModelName,
			    CustomerId=@CustomerId,
			    CustomerAbbr=@CustomerAbbr,
			    FeedBackQty=@FeedBackQty,
			    IsFeedBack=@IsFeedBack,
			    FeedBackDate=@FeedBackDate,
			    Customer_KEY=@Customer_KEY,
			    CustomerPN=@CustomerPN,
			    CustProductName=@CustProductName,
			    busi_type=@busi_type,
			    FeedBackUserId=@FeedBackUserId,
			    MOQtyRequired=@MOQtyRequired,
			    MOList=@MOList,
			    PrdDate=@PrdDate WHERE FeedBackId=@I_PKId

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