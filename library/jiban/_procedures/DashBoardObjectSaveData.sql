


-- =============================================
-- Author:		<neil>
-- Create date: <02 12 2011 10:09AM>
-- Description:	为DashBoardObject创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DashBoardObjectSaveData]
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
@DashBoardGroupID  char(12)='',
@DashBoardObjectName  nvarchar(100)='',
@ObjectSequence  nvarchar(100)='',
@IsVisibleBorder bit =0,
@ChartNo  nvarchar(5)='0',
@DisplayType  nvarchar(5)='0',
@QueryProcedure  nvarchar(100)='',
@QueryCommand nvarchar(100)='',
@QuerySummaryField  nvarchar(100)='',
@ChartType nvarchar(100) = '',
@ChartType3D nvarchar(100)='',
@IsLegend bit = 0,
@IsSwapRowsAndColumns bit = 0,
@IsHideColumn bit = 0,
@HideColumn nvarchar(100)='',
@StandardValue nvarchar(100)='',
@WarningValue nvarchar(100)='',
@IsVisibleTitle bit =0,
@DashBoardDescription nvarchar(400)='',


@EndValue int=0,
@TickmarkInterValue int=0,
@RedStartValue int=0,
@OrangeStartValue int=0,
@GreenStartValue int=0,
@StartAngle int=0,
@EndAngle int=0,
@IsVisibleEndValue  bit=0,

@Text1 nvarchar(100)='',
@Text2 nvarchar(100)='',
@Text3 nvarchar(100)='',
@Text4 nvarchar(100)='',
@Text5 nvarchar(100)='',
@Text6 nvarchar(100)='',
@Text7 nvarchar(100)='',
@Text8 nvarchar(100)=''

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
	declare @ChartType2D nvarchar(100)

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='DashBoardObject'   --这里必须要是当前操作的表名
	set @ModifyType =''


	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	--查询三维图表	
	SELECT  @ChartType3D=UserCodeDescription FROM  UserCode WHERE  (ParentUserCodeId = 'URC1000000F7' AND UserCodeName=@ChartType)
	--判断是否存在3D字样
	if charindex('3D',@ChartType)> 0
	begin
	  set @ChartType3D=@ChartType
	end
	else
	begin
		set @ChartType2D=@ChartType
	end

    if not exists(SELECT DashBoardObjectId FROM DashBoardObject WHERE DashBoardObjectId=@I_PKId)
		begin

		if exists(SELECT DashBoardObjectId FROM DashBoardObject WHERE DashBoardGroupID=@I_ParentPKId and ObjectSequence = @ObjectSequence)
		begin
			set @I_ReturnMessage='Cannot enter repetitive sequence'
			return -1
		end

		Insert into DashBoardObject(
				 DashBoardObjectID,
				 DashBoardGroupID,
				 DashBoardObjectName,
                 DashBoardDescription,
				 ObjectSequence,
                 IsVisibleBorder,
				 ChartNo,
				 DisplayType,
				 QueryProcedure,
                 QueryCommand,
				 QuerySummaryField,
				 ChartType, 
				ChartType2D,
				ChartType3D,
				IsLegend,                       
				IsSwapRowsAndColumns, 
				IsHideColumn, 
				HideColumn, 
				StandardValue, 
				WarningValue, 
				IsVisibleTitle,
				EndValue ,
				TickmarkInterValue ,
				RedStartValue ,
				OrangeStartValue ,
				GreenStartValue ,
				StartAngle ,
				EndAngle ,
				IsVisibleEndValue
      )Values(
				 @I_PKId,
				 @I_ParentPKId,
				 @DashBoardObjectName,
                 @DashBoardDescription,
				 @ObjectSequence,
                 @IsVisibleBorder,
				 @ChartNo,
				 @DisplayType,
				 @QueryProcedure,
				 @QueryCommand,
				 @QuerySummaryField,
				@ChartType, 
				@ChartType2D,
				@ChartType3D,
				@IsLegend,                       
				@IsSwapRowsAndColumns, 
				@IsHideColumn, 
				@HideColumn, 
				@StandardValue, 
				@WarningValue, 
				@IsVisibleTitle,
				@EndValue ,
				@TickmarkInterValue ,
				@RedStartValue ,
				@OrangeStartValue ,
				@GreenStartValue ,
				@StartAngle ,
				@EndAngle ,
				@IsVisibleEndValue)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				Update DashBoardObject set 
			    DashBoardGroupID=@DashBoardGroupID,
			    DashBoardObjectName=@DashBoardObjectName,
                DashBoardDescription=@DashBoardDescription,
			    ObjectSequence=@ObjectSequence,
                IsVisibleBorder=@IsVisibleBorder,
			    ChartNo=@ChartNo,
			    DisplayType=@DisplayType,
			    QueryProcedure=@QueryProcedure,
                QueryCommand=@QueryCommand,
			    QuerySummaryField=@QuerySummaryField,
				ChartType=@ChartType, 
                ChartType2D=@ChartType2D,
				ChartType3D=@ChartType3D,
				IsLegend=@IsLegend,                       
				IsSwapRowsAndColumns=@IsSwapRowsAndColumns, 
				IsHideColumn=@IsHideColumn, 
				HideColumn=@HideColumn, 
				StandardValue=@StandardValue, 
				WarningValue=@WarningValue, 
				IsVisibleTitle=@IsVisibleTitle,
                EndValue=@EndValue ,
				TickmarkInterValue=@TickmarkInterValue ,
				RedStartValue=@RedStartValue ,
				OrangeStartValue=@OrangeStartValue ,
				GreenStartValue=@GreenStartValue ,
				StartAngle=@StartAngle ,
				EndAngle=@EndAngle ,
				IsVisibleEndValue=@IsVisibleEndValue WHERE DashBoardObjectId=@I_PKId

			 set @ModifyType='Update'
			--获更新后的记录,并进行比较
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
			EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

		end

  --将Text1-Text8插入到SysText表中
		 EXEC	[dbo].[SysTextSaveModuleValue]
				@TextModule = @DashBoardObjectName ,
				@Text1 = @Text1,
				@Text2 = @Text2,
				@Text3 = @Text3,
				@Text4 = @Text4,
				@Text5 = @Text5,
				@Text6 = @Text6,
				@Text7 = @Text7,
				@Text8 = @Text8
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








