
-- =============================================
-- Author:		<gc3033>
-- Create date: <03  7 2018  9:22AM>
-- Description:	为PretreatmentReworMO创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PretreatmentReworkMOSaveData]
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
@PretreatmentReworkMOId CHAR(12) ='',
@MOId  char(12)='',
@MOName  nvarchar(50)=''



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

	declare @MOQtyRequired decimal(18,2)=0
	declare	@MOQtyDone decimal(18,2)=0
	declare @MOTypeId char(12)=''
	declare @MOProductId char(12)=''
	declare @OrderNameProductId char(12)=''
	declare @OrderName nvarchar(50)=''
	declare @SOName nvarchar(50)=''
	declare @NewMOQtyDone decimal(18,2)=0

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='PretreatmentReworMO'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	END
   
	--各种规则检查段开始
	--判断是否有命名冲突
	-- if exists(select XXXXId from XXXX 
	--	where XXXXName=@XXXXName and XXXId  != @I_PKId)		
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='XXXName'
	--		return -1
	--	end
	 
	select @OrderName=OrderName, @SOName=SOName from PretreatmentRework where PretreatmentReworkId=@I_ParentPKId
	if not exists(select MOId from mo where MOId=@MOId and MOName=@MOName)
	begin
		 set @I_ReturnMessage='ServerMessage:工单号['+@MOName+']不存在，请检查!'
		 return -1 
	end
	select @MOQtyRequired=MOQtyRequired,@MOQtyDone=MOQtyDone,@MOTypeId=MOTypeId,@MOProductId=ProductId 
	from mo where MOId=@MOId and SOName=@SOName
	if isnull(@MOTypeId,'')=''
	begin
		set @I_ReturnMessage='ServerMessage:销售订单号['+@SOName+']没有此工单号['+@MOName+']，请检查!'
		return -1 
	end
	if isnull(@MOTypeId,'')NOT IN('URC1000000T2','URC1000000T4','URC1000000T3')
	begin
		 set @I_ReturnMessage='ServerMessage:销售订单号['+@SOName+']中工单号['+@MOName+']不是返工工单，请检查!'
		 return -1 
	end
		--表UserCode:
	   --URC1000000Q6:Z101标准生产订单;URC1000000T5:Z105试产生产工单;URC1000000T7:107备货生产工单;URC1000000T4:改制生产工单
	   --;URC1000000T2返工工单

	select top 1 @OrderNameProductId=ProductId from Lot where OrderName=@OrderName and LotStatus='1'
	if ISNULL(@OrderNameProductId,'')<>ISNULL(@MOProductId,'')
	begin
		 set @I_ReturnMessage='ServerMessage:订单号['+@SOName+']与工单号['+@MOName+']品号不一致，请检查!'
		 return -1 
	end
	if isnull(@MOQtyRequired,0)=ISNULL(@MOQtyDone,0)
	begin
		 set @I_ReturnMessage='ServerMessage:工单号['+@MOName+']已完结，不能增加，请检查!'
		 return -1 
	end

	select @NewMOQtyDone=count(PretreatmentReworkItemId) from PretreatmentReworkItem where ISNULL(ReworkMOId,'')=@MOId and IsCancel=0
	if isnull(@MOQtyRequired,0)=ISNULL(@NewMOQtyDone,0)
	begin
		 set @I_ReturnMessage='ServerMessage:工单号['+@MOName+']已完结，不能增加，请检查!'+ @moid
		 return -1 
	end

    if not exists(SELECT PretreatmentReworkMOId FROM PretreatmentReworkMO WHERE PretreatmentReworkMOId=@I_PKId)
		begin
		if exists(select 1 from PretreatmentReworkMO where PretreatmentReworkId=@I_ParentPKId and MOId=@MOId)
		begin
			 set @I_ReturnMessage='ServerMessage:工单号['+@MOName+']已存在，不能再增加，请检查!'
		     return -1 
		end
		Insert into PretreatmentReworkMO(
				 PretreatmentReworkMOId,
				 PretreatmentReworkId,
				 MOId,
				 MOName,
				 ProductId,
				 MOQtyRequired,
				 MOQtyDone
      )Values(
				 @I_PKId,
				 @I_ParentPKId,
				 @MOId,
				 @MOName,
				 @MOProductId,
				 @MOQtyRequired,
				 @NewMOQtyDone
				 )

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
			if exists(select 1 from PretreatmentReworkItem where PretreatmentReworkId=@I_ParentPKId and isnull(ReworkMOId,'')=@MOId and IsCancel=0)
			begin
				 set @I_ReturnMessage='ServerMessage:工单号['+@MOName+']在当前批次中已有扫描数据，不能修改，请检查!'
				 return -1 
			end
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				Update PretreatmentReworkMO set 

			    MOId=@MOId,
			    MOName=@MOName,
				ProductId=@MOProductId,
				MOQtyRequired=@MOQtyRequired,
				MOQtyDone=@NewMOQtyDone
			     WHERE PretreatmentReworkMOId=@I_PKId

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