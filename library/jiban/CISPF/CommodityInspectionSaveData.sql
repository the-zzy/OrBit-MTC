
-- =============================================
-- Author:		<andraw>
-- Create date: <09 23 2016 10:36AM>
-- Description:	为CommodityInspection创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[CommodityInspectionSaveData]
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
 
@CommodityInspectionId VARCHAR(12)='',
@CommodityInspectionName  nvarchar(50)='',
@CommodityInspectionDescription  nvarchar(50)='',
@CreateDate datetime =null,
@CustomerId VARCHAR(12)='',
@CustomerName VARCHAR(50)='',
@CreateName  nvarchar(50)=''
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
	set @ModifyObject='CommodityInspection'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	--set @I_ReturnMessage=@CustomerId
		--return -1

	IF ISNULL(@I_ParentPKId,'') =''
	SET @I_ParentPKId = @CustomerId

	--各种规则检查段开始
	--判断是否有命名冲突
	 if exists(select CommodityInspectionId from CommodityInspection 
		where CommodityInspectionName=@CommodityInspectionName and CommodityInspectionId  != @I_PKId)		
		begin
			set @I_ReturnMessage='已存在客批号不能增加！'
			set @I_ExceptionFieldName='CommodityInspectionName'
			return -1
		end

    if not exists(SELECT CommodityInspectionId FROM CommodityInspection WHERE CommodityInspectionId=@I_PKId)
		begin
		Insert into CommodityInspection(
				 CommodityInspectionId,
				 CommodityInspectionName,
				 ResourceId,
				 UserId,
				 CommodityInspectionDescription,CustomerId 
      )Values(
				 @I_PKId,
				 @CommodityInspectionName,
				 @I_ResourceId,
				 @I_OrBitUserId,
				 @CommodityInspectionDescription,@I_ParentPKId )

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				Update CommodityInspection set 
			    CommodityInspectionName=@CommodityInspectionName,CustomerId=@I_ParentPKId,
			    CommodityInspectionDescription=@CommodityInspectionDescription WHERE CommodityInspectionId=@I_PKId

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