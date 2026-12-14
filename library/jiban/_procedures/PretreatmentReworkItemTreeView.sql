
-- =============================================
-- Author:		<gc3033>
-- Create date: <03  2 2018  9:21AM>
-- Description:	为PretreatmentReworkItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PretreatmentReworkItemTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	if @I_ParentPKId<>''
	begin
			SELECT     
				PretreatmentReworkItemId,
				PalletSN,
				BoxSN,
				a.LotSN,
				b.ProductName,
				PZConfirmOperator,
				PZConfirmDate,
				IsChangeBarcode,
				IsFailureReStepData,
				d.WorkflowStepName as ReWorkflowStepName,
				a.BackWriteMethond,
				EngConfirmOperator,
				EngConfirmDate,
				EngDescription,
				case IsClose when 0 then '未关闭' else '已关闭' end as IsClose,
				c.WorkflowName,
				ReworkMOName,
				a.CreateDate,
				'[PZConfirmOperator:YAZ][PZConfirmDate:YAZ][IsChangeBarcode:XFY0Z][IsFailureReStepData:XFY0Z][ReWorkflowStepName:XFY0Z][BackWriteMethond:XFY0Z][EngConfirmOperator:XFY0Z][EngConfirmDate:XFY0Z][EngDescription:XFY0Z]' as ColorControlId

			FROM        PretreatmentReworkItem a
			left join ProductRoot b on a.ProductId=b.DefaultProductId
			left join WorkflowRoot c on a.ReworkWorkflowId=c.DefaultWorkflowId
			left join WorkflowStep d on a.ReworkWorkflowStepId=d.WorkflowStepId
			where a.PretreatmentReworkId=@I_ParentPKId and a.IsCancel=0
			order by PalletSN,BoxSN,a.LotSN

			
			return 0
	end

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT     
				PretreatmentReworkItemId,
				PalletSN,
				BoxSN,
				LotSN,
				b.ProductName,
				PZConfirmOperator,
				PZConfirmDate,
				IsChangeBarcode,
				IsFailureReStepData,
				d.WorkflowStepName as ReworkWorkflowStepName,
				a.BackWriteMethond,
				EngConfirmOperator,
				EngConfirmDate,
				EngDescription,
				case IsClose when 0 then '未关闭' else '已关闭' end as IsClose,
				c.WorkflowName,
				ReworkMOName,
				a.CreateDate,
				'[PZConfirmOperator:YGZ][PZConfirmDate:YGZ][IsChangeBarcode:XFY4Z][IsFailureReStepData:XFY4Z][ReWorkflowStepName:XFY4Z][BackWriteMethond:XFY0Z][EngConfirmOperator:XFY4Z][EngConfirmDate:XFY4Z][EngDescription:XFY4Z]' as ColorControlId

			FROM        PretreatmentReworkItem a
			left join ProductRoot b on a.ProductId=b.DefaultProductId
			left join WorkflowRoot c on a.ReworkWorkflowId=c.DefaultWorkflowId
			left join WorkflowStep d on a.ReworkWorkflowStepId=d.WorkflowStepId
			where a.PretreatmentReworkItemId=@I_PKId and a.IsCancel=0
			order by PalletSN,BoxSN,LotSN
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.PretreatmentReworkItem INNER JOIN
			--			dbo.WorkflowStep ON dbo.PretreatmentReworkItem.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.PretreatmentReworkItem.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.PretreatmentReworkItem INNER JOIN
			--			  dbo.WorkflowStep ON dbo.PretreatmentReworkItem.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.PretreatmentReworkItem.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行
			SELECT     
				PretreatmentReworkItemId,
				PalletSN,
				BoxSN,
				LotSN,
				b.ProductName,
				PZConfirmOperator,
				PZConfirmDate,
				IsChangeBarcode,
				IsFailureReStepData,
				d.WorkflowStepName as ReworkWorkflowStepName,
				a.BackWriteMethond,
				EngConfirmOperator,
				EngConfirmDate,
				EngDescription,
				case IsClose when 0 then '未关闭' else '已关闭' end as IsClose,
				c.WorkflowName,
				ReworkMOName,
				a.CreateDate,
				'[PZConfirmOperator:YGZ][PZConfirmDate:YGZ][IsChangeBarcode:XFY4Z][IsFailureReStepData:XFY4Z][ReWorkflowStepName:XFY4Z][BackWriteMethond:XFY0Z][EngConfirmOperator:XFY4Z][EngConfirmDate:XFY4Z][EngDescription:XFY4Z]' as ColorControlId

			FROM        PretreatmentReworkItem a
			left join ProductRoot b on a.ProductId=b.DefaultProductId
			left join WorkflowRoot c on a.ReworkWorkflowId=c.DefaultWorkflowId
			left join WorkflowStep d on a.ReworkWorkflowStepId=d.WorkflowStepId
			where a.IsCancel=0
			order by PalletSN,BoxSN,LotSN
			return 0
END

