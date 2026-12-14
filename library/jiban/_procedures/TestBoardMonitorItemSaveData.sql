
-- =============================================
-- Author:		<1003153>
-- Create date: <09 18 2025  9:34AM>
-- Description:	为TestBoardMonitorItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[TestBoardMonitorItemSaveData]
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
  
@TestModel  nvarchar(50)='',
@WorkcenterName  nvarchar(50)='',
@TestOperator  nvarchar(50)='',
@BoardDeformCheck  bit=0,
@TestPointCheck  bit=0,
@ThermoCoupleCheck  bit=0,
@Remark  NVARCHAR(200)='' ,
@CreateDate DATETIME=NULL


--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

	DECLARE @ModifyObject NVARCHAR(50)
	DECLARE @ModifyType NVARCHAR(20)
	DECLARE	@return_value INT
	DECLARE @S_ReturnMessage NVARCHAR(100)

	DECLARE @FieldsValueOld nvarchar(max)
	declare @FieldsValueNew nvarchar(max)
	declare @FieldsChanged nvarchar(max)

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='TestBoardMonitorItem'   --这里必须要是当前操作的表名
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
	DECLARE @CurrentStatus INT 
	DECLARE @UsedQty INT=0
	DECLARE @BoardNo NVARCHAR(50)=''
	DECLARE @GoalQty int=0
	SELECT @CurrentStatus= CurrentStatus,@UsedQty=UsedQty,@GoalQty=GoalQty ,@BoardNo=BoardNo
	FROM dbo.TestBoardMonitor WHERE TestBoardMonitorId=@I_ParentPKId  
	IF @CurrentStatus=2 
	BEGIN  
		SET @I_ReturnMessage = 'ServerMessage:测温板编号【' + @BoardNo + '】已经报废,请检查！';
		RETURN -1; 
	END 
		IF NOT EXISTS(SELECT 1 FROM dbo.Workcenter WHERE WorkcenterName=@WorkcenterName)
	BEGIN  
		SET @I_ReturnMessage = 'ServerMessage:线体【' + @WorkcenterName + '】不存在,请检查！';
		RETURN -1; 
	END 
	 
	IF NOT EXISTS(SELECT 1 FROM dbo.PersonInfo WHERE PersonNumber=@TestOperator AND IsActivity=1)
	BEGIN  
		SET @I_ReturnMessage = 'ServerMessage:员工工号【' + @TestOperator + '】不存在或失效,请检查！';
		RETURN -1; 
	END 


    if not exists(SELECT TestBoardMonitorItemId FROM TestBoardMonitorItem WHERE TestBoardMonitorItemId=@I_PKId)
	begin
		Insert into TestBoardMonitorItem(
				 TestBoardMonitorItemId,
				 TestBoardMonitorId, 
				 TestModel,
				 WorkcenterName,
				 TestOperator,
				 BoardDeformCheck,
				 TestPointCheck,
				 ThermoCoupleCheck,
				 Remark,
				 CreateUserId,
				 CreateDate 
      )Values(
				 @I_PKId,
				 @I_ParentPKId, 
				 @TestModel,
				 @WorkcenterName,
				 @TestOperator,
				 @BoardDeformCheck,
				 @TestPointCheck,
				 @ThermoCoupleCheck,
				 @Remark,
				 @I_OrBitUserId,
				 GETDATE())
		--使用次数新增+1
		UPDATE TestBoardMonitor SET 
		UsedQty=UsedQty+1,
		CurrentStatus =CASE WHEN @UsedQty+1=@GoalQty THEN 2 
							WHEN  @BoardDeformCheck =1 OR @TestPointCheck=1 OR @ThermoCoupleCheck=1 THEN 2  ELSE 1 END  
		WHERE TestBoardMonitorId=@I_ParentPKId

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				Update TestBoardMonitorItem set 
			    TestModel=@TestModel,
			    WorkcenterName=@WorkcenterName,
			    TestOperator=@TestOperator,
			    BoardDeformCheck=@BoardDeformCheck,
			    TestPointCheck=@TestPointCheck,
			    ThermoCoupleCheck=@ThermoCoupleCheck,
			    Remark=@Remark,
			    CreateUserId=@I_OrBitUserId,
				CreateDate=GETDATE() WHERE TestBoardMonitorItemId=@I_PKId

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