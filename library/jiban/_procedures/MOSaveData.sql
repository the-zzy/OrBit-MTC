
-- =============================================
-- Author:		<administrator>
-- Create date: <09  1 2009  8:04AM>
-- Description:	为MO创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MOSaveData]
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
@MOName nvarchar(50)='',
@CreateDate datetime=null,
@MODescription nvarchar(1000)='',
@ProductDescription nvarchar(1000)='',
@MOTypeId char(12)='',
@MOType nvarchar(50)='', 
@MOStatus char(1)='',
@ProductId char(12)='', 
@ProductName nvarchar(50)='',
@PlannedDateFrom datetime=null, 
@PlannedDateTo datetime =null, 
@MOQtyRequired int=null,
@ExecuteDateFrom datetime=null,
@ExecuteDateTo datetime=null,
@MOQtyDone int=null,
@WorkflowId char(12)='',
@WorkflowName nvarchar(100)=''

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
	if not exists(select MOId from MO
		 where MOId = @I_PKId)
	begin		
    set @I_ReturnMessage ='ServerMessage:MO来源于ERP,此处不能新增保存,请点击取消修改按钮退出.'
    return -1
    end
    else
    begin
    
     declare @ABillStatus nvarchar(2)
            set @ABillStatus=''
            --------获取单据当前状态
            SELECT @ABillStatus=MOStatus From MO where MOId=@I_PKId
            if left(@ABillStatus,1)='2' 
			begin
			   set @I_ReturnMessage='The current document approved, cannot update.' --当前单据已审核，不能更新.
			   return -1
			end

			if left(@ABillStatus,1)<>'1' 
			begin
				set @I_ReturnMessage='Documents have been performed, cannot update.'--单据已经执行，不能更新
				return -1
            end
			--if @mostatus='3' 
			--begin
			--set @I_ReturnMessage='ServerMessage:'+@MOName+'当前MO审核不能更新.'
			--return -1
			--end

			--if @mostatus='4' or @mostatus='5' or @mostatus='6' or @mostatus='7' or @mostatus='8'
			--begin
			--set @I_ReturnMessage='ServerMessage:'+@MOName+'当前MO已执行不能更新.'
			--return -1
   --         end
            begin tran  
			update MO set
                WorkflowId=@WorkflowId
				where
				MOId = @I_PKId 
            commit tran       
--     set @I_ReturnMessage ='MO来源于ERP,此处仅能保存工作流名称的修改.'
     return 0
    end

END