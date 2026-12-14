
-- =============================================
-- Author:		<1002731>
-- Create date: <06  3 2023  3:45PM>
-- Description:	为ProcessFileMaintenanceItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProcessFileMaintenanceItemSaveData]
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
@Station  nvarchar(50)='',
@EmployeeNum  decimal(18,3)=0,	 
@Operator  nvarchar(50)='',
@ProcessFileMaintenanceId  char(12)='',
@CreateDate DATETIME=''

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
	set @ModifyObject='ProcessFileMaintenanceItem'   --这里必须要是当前操作的表名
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
	IF ISNULL(@Station,'')=''
	BEGIN
		SET @I_ReturnMessage='ServerMessage:请输入工位！'
		RETURN -1 
	END

	IF ISNULL(@EmployeeNum,0)=0
	BEGIN
		SET @I_ReturnMessage='ServerMessage:请输入用人数量！'
		RETURN -1 
	END



	IF EXISTS(SELECT 1 FROM dbo.ProcessFileMaintenance WHERE ProcessFileMaintenanceId = @I_ParentPKId AND IsEnable=1)
	BEGIN
		SET @I_ReturnMessage='ServerMessage:当前为启用状态，不可新增或修改！'
		RETURN -1 
	END

    IF NOT EXISTS(SELECT ProcessFileMaintenanceItemId FROM ProcessFileMaintenanceItem WHERE ProcessFileMaintenanceItemId=@I_PKId)
	BEGIN
        
		IF EXISTS(SELECT 1 FROM dbo.ProcessFileMaintenanceItem WHERE ProcessFileMaintenanceId = @I_ParentPKId AND Station = @Station)
		BEGIN
		    SET @I_ReturnMessage='ServerMessage:工序段下当前工位在已存在1！'+@Station
			RETURN -1 
		END
		
		INSERT into ProcessFileMaintenanceItem(
				Station,
				EmployeeNum,
				Operator,
				ProcessFileMaintenanceItemId,
				ProcessFileMaintenanceId,CreateDate
		)VALUES(
					@Station,
					@EmployeeNum,
					@I_OrBitUserName,
					@I_PKId,
					@I_ParentPKId,GETDATE())

			SET  @I_IsNewRow=1		
			SET  @ModifyType='Insert'
		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

	END
    ELSE
	BEGIN
         
		IF EXISTS(SELECT TOP 1 1 FROM dbo.ProcessFileMaintenanceItem WHERE ProcessFileMaintenanceId=@I_ParentPKId AND Station=@Station)
		AND NOT EXISTS(SELECT TOP 1 1 FROM dbo.ProcessFileMaintenanceItem WHERE ProcessFileMaintenanceId=@I_ParentPKId AND Station=@Station AND ProcessFileMaintenanceItemId=@I_PKId)
		BEGIN
			set @I_ReturnMessage='ServerMessage:工序段下当前工位在已存在2！'
			set @I_ExceptionFieldName='WorkingSection'
			return -1
		END

		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

			UPDATE ProcessFileMaintenanceItem SET  
			Station=@Station,
			EmployeeNum=@EmployeeNum,
			Operator=@I_OrBitUserName,CreateDate=GETDATE(),
			ProcessFileMaintenanceId=@I_ParentPKId WHERE ProcessFileMaintenanceItemId=@I_PKId

			SET  @ModifyType='Update'
		--获更新后的记录,并进行比较
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
		EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

	END

    	--最后将所做的修改入修改历史中
		IF @FieldsChanged<>''
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = @ModifyObject,
				@TablePKId = @I_PKId ,
				@ModifyType = @ModifyType,
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged

		RETURN 0

END
