
-- =============================================
-- Author:		<OrBit Andraw>
-- Create Date: <2016.09.23>
-- Description:	导出数据
-- =============================================
CREATE PROCEDURE  [dbo].[Txn_CommodityInspectionExportDataDoMethod]
@I_Sender nvarchar(200)='', --客户端执行按钮
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_ExceptionFieldName nvarchar(100)='' output, --向客户端报告引起冲突的字段
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKid char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)='',		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.

@Startdate datetime=null,
@Enddate datetime=null
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	

	--检查判断当前是否报表服务器，如果否，则提示
	if CAST(SERVERPROPERTY('MachineName') as varchar)<>(select top 1 ParameterValue from SysParameter where ParameterName='[Report Server]')
	begin
		set @I_ReturnMessage='ServerMessage:当前为生产服务器,请用报表数据库中的--商检报告导出功能导出.'
		return -1
	end


	select CommodityInspectionDate,CommodityInspection.CommodityInspectionName, Models,SerialNumber,ReturnedMaterialBadnessReason,
	RealBadnessReason,IdentifyTheSingle,AppearanceProblem,SwingingBase,RemoteControl,InstructionBook,CommodityInspectionItem.BatchNumber,
	Remarks,SysUser.UserName, CommodityInspectionPerson,p.PersonName,ObligateOptions1,ObligateOptions2,ObligateOptions3 from CommodityInspectionItem  
	inner join CommodityInspection on CommodityInspection.CommodityInspectionId=CommodityInspectionItem.CommodityInspectionId
	left join SysUser on SysUser.UserId=CommodityInspectionItem.UserId
	left join PersonInfo p on CommodityInspectionItem.CommodityInspectionPerson=p.PersonNumber
	where CommodityInspectionDate>=CONVERT(varchar(100), @Startdate, 111) and CommodityInspectionDate<=CONVERT(varchar(100), @Enddate, 111)
	group by CommodityInspection.CommodityInspectionName,CommodityInspectionDate, 
	Models,SerialNumber,ReturnedMaterialBadnessReason,RealBadnessReason,IdentifyTheSingle,CommodityInspectionItem.BatchNumber,
	AppearanceProblem,SwingingBase,RemoteControl,InstructionBook,Remarks, SysUser.UserName, CommodityInspectionPerson,p.PersonName,
	ObligateOptions1,ObligateOptions2,ObligateOptions3 

	
	return 0

END
 










