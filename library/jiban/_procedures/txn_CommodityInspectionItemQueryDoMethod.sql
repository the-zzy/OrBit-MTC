
-- =============================================
-- Author:		<1001815>
-- Create date: <2019.01.24>
-- Description:	商检报表
-- =============================================
CREATE PROCEDURE  [dbo].[txn_CommodityInspectionItemQueryDoMethod]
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
--Factoryname,CostCenterCode,Roommer
@CommodityInspectionId char(12)=''

AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	select CommodityInspectionDate AS 复判时间, Models AS 机型, SerialNumber AS 机编, 
	AppearanceProblem AS 外箱是否有鉴定, ReturnedMaterialBadnessReason AS 鉴定单故障, ScrapType AS 不良类别, ScrapZoone AS 不良区域, RealBadnessReason AS 实际复判故障, DepartName AS 责任单位, 
	Attechment AS 缺少附件, SwingingBase AS 是否有底座, Pol AS POL, 
	BackShellng AS 后壳外观, BackBoardng AS 背板外观, PreBoxng AS 前框外观, 
	ServicesWeb AS 网点是否存在误判, Remarks AS 备注
	from CommodityInspectionItem
	where CommodityInspectionId = @I_ParentPKId
	
	return 0

END