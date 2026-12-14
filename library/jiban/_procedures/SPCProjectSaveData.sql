
-- =============================================
-- Author:		<bill>
-- Create date: <10 18 2012 11:11AM>
-- Description:	为SPCProject创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SPCProjectSaveData]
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
@SPCProjectName nvarchar(100)='',
@SPCProjectDescription nvarchar(200)='',
@CustomerId char(12)='',
@CustomerName nvarchar(100)='',
@SPCChartType nvarchar(20)='',
@FontSize char(1)='',
@VNumSamplesPerSubGroup int=0,
@VNumDataPointsInView int=0,
@VIsShowTableHeader bit=0,
@VSampleDecimalPrecision int=0,
@VCalcDecimalPrecision int=0,
@VIsFrequencyHistogram bit=0,
@IsShowSample bit=0,
@IsShowCP bit=0,
@IsShowCPK bit=0,
@IsShowCPL bit=0,
@IsShowCPM bit=0,
@IsShowCPU bit=0,
@IsShowCustom_PC bit=0,
@IsShowPP bit=0,
@IsShowPPK bit=0,
@IsShowPPL bit=0,
@IsShowPPU bit=0,
@IsAlramA bit=0,
@IsAlarmB bit=0,
@IsAlarmC bit=0,
@AlarmCPoint int=0,
@IsAlarmD bit=0,
@AlarmDPoint int=0,
@IsAlarmE bit=0,
@AlarmEPoint int=0,
@IsAlarmF bit=0,
@AlarmFPoint char(3)='',
@IsAlarmG bit=0,
@AlarmGPoint char(3)='',
@IsAlarmH bit=0,
@AlarmHPoint int=0,
@IsAlarmI bit =0,
@AlarmIPoint int=0,
@IsSendMessage bit=0,
@MessageAlramA  nvarchar(200)='',
@MessageAlramB  nvarchar(200)='',
@MessageAlramC nvarchar(200)='',
@IsSendEMail bit=0,
@EMailAlramA nvarchar(200)='',
@EMailAlramB nvarchar(200)='',
@EMailAlramC nvarchar(200)='',
@CreateUserName  nvarchar(50)='',
@CreateDate datetime=null,
@DefectGroupName nvarchar(100)='',
@GoodCode nvarchar(100)='',
@DefectCodeE nvarchar(100)='',
@DefectCodeD nvarchar(100)='',
@DefectCodeC nvarchar(100)='',
@DefectCodeB nvarchar(100)='',
@DefectCodeA nvarchar(100)='',
@ANumSamplesPerSubGroup int = 50,
@ANumDataPointsInView int=17,
@AGoodCodeId char(12)='',
@ADefectGroupId char(12)='',
@ADefectCodeEId char(12)='',
@ADefectCodeDId char(12)='',
@ADefectCodeCId char(12)='',
@ADefectCodeBId char(12)='',
@ADefectCodeAId char(12)=''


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
	set @ModifyObject='SPCProject'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end
	
	--判断计数型图表不良原因的ID是否有重复
	
	if ((@AGoodCodeId<>'' and charindex(@AGoodCodeId,@ADefectCodeAId+@ADefectCodeBId+@ADefectCodeCId+@ADefectCodeDId+@ADefectCodeEId)>0) 
	or (@ADefectCodeAId<>'' and charindex(@ADefectCodeAId,@AGoodCodeId+@ADefectCodeBId+@ADefectCodeCId+@ADefectCodeDId+@ADefectCodeEId)>0)
	or (@ADefectCodeBId<>'' and charindex(@ADefectCodeBId,@AGoodCodeId+@ADefectCodeAId+@ADefectCodeCId+@ADefectCodeDId+@ADefectCodeEId)>0)
	or (@ADefectCodeCId<>'' and charindex(@ADefectCodeCId,@AGoodCodeId+@ADefectCodeAId+@ADefectCodeBId+@ADefectCodeDId+@ADefectCodeEId)>0)
	or (@ADefectCodeDId<>'' and charindex(@ADefectCodeDId,@AGoodCodeId+@ADefectCodeAId+@ADefectCodeBId+@ADefectCodeCId+@ADefectCodeEId)>0)
	or (@ADefectCodeEId<>'' and charindex(@ADefectCodeEId,@AGoodCodeId+@ADefectCodeAId+@ADefectCodeBId+@ADefectCodeCId+@ADefectCodeDId)>0))
	begin
		set @I_ReturnMessage='ServerMessage:不良/缺陷类别定义有重复.'
		return -1
	end 
		
	
	
	--判断是否有命名冲突
	if exists(select SPCProjectId from SPCProject 
		where SPCProjectName=@SPCProjectName and SPCProjectId  != @I_PKId)		
		begin
			set @I_ReturnMessage='NamingConflicts'
			set @I_ExceptionFieldName='SPCProjectName'
			return -1
		end
		
    if not exists(SELECT SPCProjectId FROM SPCProject WHERE SPCProjectId=@I_PKId)
		begin
		Insert into SPCProject(
				 SPCProjectId,
				 SPCProjectName,
					SPCProjectDescription,
					CustomerId,
					SPCChartType,
					FontSize,
					VNumSamplesPerSubGroup,
					VNumDataPointsInView,
					VIsShowTableHeader,
					VSampleDecimalPrecision,
					VCalcDecimalPrecision,
					VIsFrequencyHistogram,
					IsShowSample,
					IsShowCP,
					IsShowCPK,
					IsShowCPL,
					IsShowCPM,
					IsShowCPU,
					IsShowCustom_PC,
					IsShowPP,
					IsShowPPK,
					IsShowPPL,
					IsShowPPU,
					IsAlramA,
					IsAlarmB,
					IsAlarmC,
					AlarmCPoint,
					IsAlarmD,
					AlarmDPoint,
					IsAlarmE,
					AlarmEPoint,
					IsAlarmF,
					AlarmFPoint,
					IsAlarmG,
					AlarmGPoint,
					IsAlarmH,
					AlarmHPoint,
					IsAlarmI,
					AlarmIPoint,
					IsSendMessage,
					MessageAlramA,
					MessageAlramB,
					MessageAlramC,
					IsSendEMail,
					EMailAlramA,
					EMailAlramB,
					EMailAlramC,
					CreateUserId,
					CreateDate,
					ANumSamplesPerSubGroup,
					ANumDataPointsInView,
					AGoodCodeId,
					ADefectGroupId,
					ADefectCodeEId,
					ADefectCodeDId,
					ADefectCodeCId,
					ADefectCodeBId,
					ADefectCodeAId
      )Values(
				 @I_PKId,
				 @SPCProjectName,
					@SPCProjectDescription,
					@CustomerId,
					@SPCChartType,
					@FontSize,
					@VNumSamplesPerSubGroup,
					@VNumDataPointsInView,
					@VIsShowTableHeader,
					@VSampleDecimalPrecision,
					@VCalcDecimalPrecision,
					@VIsFrequencyHistogram,
					@IsShowSample,
					@IsShowCP,
					@IsShowCPK,
					@IsShowCPL,
					@IsShowCPM,
					@IsShowCPU,
					@IsShowCustom_PC,
					@IsShowPP,
					@IsShowPPK,
					@IsShowPPL,
					@IsShowPPU,
					@IsAlramA,
					@IsAlarmB,
					@IsAlarmC,
					@AlarmCPoint,
					@IsAlarmD,
					@AlarmDPoint,
					@IsAlarmE,
					@AlarmEPoint,
					@IsAlarmF,
					@AlarmFPoint,
					@IsAlarmG,
					@AlarmGPoint,
					@IsAlarmH,
					@AlarmHPoint,
					@IsAlarmI,
					@AlarmIPoint,
					@IsSendMessage,
					@MessageAlramA,
					@MessageAlramB,
					@MessageAlramC,
					@IsSendEMail,
					@EMailAlramA,
					@EMailAlramB,
					@EMailAlramC,
					@I_OrBitUserId,
					getdate(),
					@ANumSamplesPerSubGroup,
					@ANumDataPointsInView,
					@AGoodCodeId,
					@ADefectGroupId,
					@ADefectCodeEId,
					@ADefectCodeDId,
					@ADefectCodeCId,
					@ADefectCodeBId,
					@ADefectCodeAId)

			set @I_IsNewRow=1		
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

				Update SPCProject set 
			    SPCProjectName=@SPCProjectName,
					SPCProjectDescription=@SPCProjectDescription,
					CustomerId=@CustomerId,
					SPCChartType=@SPCChartType,
					FontSize=@FontSize,
					VNumSamplesPerSubGroup=@VNumSamplesPerSubGroup,
					VNumDataPointsInView=@VNumDataPointsInView,
					VIsShowTableHeader=@VIsShowTableHeader,
					VSampleDecimalPrecision=@VSampleDecimalPrecision,
					VCalcDecimalPrecision=@VCalcDecimalPrecision,
					VIsFrequencyHistogram=@VIsFrequencyHistogram,
					IsShowSample=@IsShowSample,
					IsShowCP=@IsShowCP,
					IsShowCPK=@IsShowCPK,
					IsShowCPL=@IsShowCPL,
					IsShowCPM=@IsShowCPM,
					IsShowCPU=@IsShowCPU,
					IsShowCustom_PC=@IsShowCustom_PC,
					IsShowPP=@IsShowPP,
					IsShowPPK=@IsShowPPK,
					IsShowPPL=@IsShowPPL,
					IsShowPPU=@IsShowPPU,
					IsAlramA=@IsAlramA,
					IsAlarmB=@IsAlarmB,
					IsAlarmC=@IsAlarmC,
					AlarmCPoint=@AlarmCPoint,
					IsAlarmD=@IsAlarmD,
					AlarmDPoint=@AlarmDPoint,
					IsAlarmE=@IsAlarmE,
					AlarmEPoint=@AlarmEPoint,
					IsAlarmF=@IsAlarmF,
					AlarmFPoint=@AlarmFPoint,
					IsAlarmG=@IsAlarmG,
					AlarmGPoint=@AlarmGPoint,
					IsAlarmH=@IsAlarmH,
					AlarmHPoint=@AlarmHPoint,
					IsAlarmI=@IsAlarmI,
					AlarmIPoint=@AlarmIPoint,
					IsSendMessage=@IsSendMessage,
					MessageAlramA=@MessageAlramA,
					MessageAlramB=@MessageAlramB,
					MessageAlramC=@MessageAlramC,
					IsSendEMail=@IsSendEMail,
					EMailAlramA=@EMailAlramA,
					EMailAlramB=@EMailAlramB,
					EMailAlramC=@EMailAlramC,
					ANumSamplesPerSubGroup=@ANumSamplesPerSubGroup,
					ANumDataPointsInView=@ANumDataPointsInView,
					AGoodCodeId=@AGoodCodeId,
					ADefectGroupId=@ADefectGroupId,
					ADefectCodeEId=@ADefectCodeEId,
					ADefectCodeDId=@ADefectCodeDId,
					ADefectCodeCId=@ADefectCodeCId,
					ADefectCodeBId=@ADefectCodeBId,
					ADefectCodeAId=@ADefectCodeAId
			     WHERE SPCProjectId=@I_PKId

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