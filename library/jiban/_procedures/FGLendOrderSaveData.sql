

-- =============================================
-- Author:		<ch1001>
-- Create date: <08 31 2017  5:07PM>
-- Description:	为FGLendOrder创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[FGLendOrderSaveData]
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
@LOrdername  nchar(50) ='',
@FactoryID  nchar(12) ='',
@FactoryName nchar(50)='',
@ProductID  nchar(12) ='',
@productname nchar(50)='',
@ProductDescription nchar(50) ='',
@QTY  numeric(18,0)=0,	
@UserId  nchar(12)='',
@username nchar(50)='',
@ConfirmReMark  nchar(50)='',
@Remark  nchar(100)='',
@LendQTY  numeric(18,0)=0,	
@ReturnQty  numeric(18,0)=0,	 
@Confirmed  bit=0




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
	declare @inc  int

	declare @FieldsValueOld nvarchar(max)
	declare @FieldsValueNew nvarchar(max)
	declare @FieldsChanged nvarchar(max)
	declare @fglendid nvarchar(12)

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='FGLendOrder'   --这里必须要是当前操作的表名
	set @ModifyType =''
	set @fglendid = ''

	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	select @LOrdername = max(Lordername) from FGLendOrder 
	if isnull(@LOrdername,'') = ''
	begin
	   set @LOrdername = '80000000'
	end
	
	set @LOrdername = convert(varchar(8),convert(int,@Lordername) + 1)

	select  @LOrdername as Ordername
	--各种规则检查段开始
	--判断是否有命名冲突
	-- if exists(select XXXXId from XXXX 
	--	where XXXXName=@XXXXName and XXXId  != @I_PKId)		
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='XXXName'
	--		return -1
	--	end
	if ltrim(@userid) =''
	begin
	    set @I_ReturnMessage='请输入审批人！！，审批人不能为空'
		return -1 
	end
	
	if not exists(select top 1 userid from sysuser where userid = @userid and Userstatus = '在职')
	begin
	    set @I_ReturnMessage='输入审批人已经离职或者不存在！！'
		return -1 
	end

    if not exists(SELECT FGLendOrderId FROM FGLendOrder WHERE FGLendOrderId=@I_PKId)
		begin
		Insert into FGLendOrder(
				 Confirmed,
				 FactoryId,
				 QTY,
				 FGLendOrderid,
				 UserId,
				 ReturnQty,
				 ConfirmReMark,
				 Remark,
				 LOrderName,
				 ConfirmUserId,
				 productid,
				 Createuserid
      )Values(
				 @Confirmed,
				 @FactoryId,
				 @QTY,
				 @I_PKId,
				 @I_OrBitUserId,
				 @ReturnQty,
				 @ConfirmReMark,
				 @Remark,
				 @LOrderName,
				 @UserId,
				 @productid,
				 @I_OrBitUserId)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			exec SysGetObjectPKId '','FGlend',@fglendid output
	        insert into FGLend(fglendid,fglendorderid,Lordername,createuserid)
			    values(@fglendid,@I_PKId,@LOrdername,@I_OrBitUserId)

			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
			--获更新前的记录
			if not exists(select top 1 fglendorderid from FGLendOrder where FGLendOrderId=@I_PKId 
			          and Createuserid = @I_OrBitUserId)
		   begin
		      set @I_ReturnMessage='你不是这单号的申请人，不能进行修改！'
		       return -1 
		   end


			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				Update FGLendOrder set 
			    Confirmed=@Confirmed,
			    FactoryId=@FactoryId,
			    QTY=@QTY,
			    UserId=@I_OrBitUserId,
			    ReturnQty=@ReturnQty,
			    ConfirmReMark=@ConfirmReMark,
			    Remark=@Remark,
			    LOrderName=@LOrdername,
				productid = @Productid,
			    ConfirmUserId=@UserId WHERE FGLendOrderId=@I_PKId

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
