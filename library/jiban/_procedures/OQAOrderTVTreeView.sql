
-- =============================================
-- Author:		<andraw>
-- Create date: <09  4 2016 12:39PM>
-- Description:	为OQCOrder创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OQAOrderTVTreeView]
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

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT    OQAOrderTVId,
	
					
					  OQAOrderName,
					
			           (case when AffirmResult='0'  then '待检'  when AffirmResult='1' then '合格' when AffirmResult='3' then '免检' else  '不合格' end)   as  AffirmResult,
					     OrderFieldSetting.OrderName
					      
						   
					  
			FROM        OQAOrderTV
			               inner join OrderFieldSetting on OrderFieldSetting.OrderFieldSettingId=OQAOrderTV.OrderFieldSettingId
			where OQAOrderTVId=@I_PKId and IsCancel=0  
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.OQAOrder INNER JOIN
			--			dbo.WorkflowStep ON dbo.OQAOrder.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.OQAOrder.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  OQAOrderId,
			--           OQAOrderName,
			--		   (case when AffirmResult='0'  then '待检'  when AffirmResult='1' then '合格' when AffirmResult='3' then '免检' else  '不合格' end)   as  AffirmResult,
			--		  OrderFieldSetting.OrderName

			--			FROM         dbo.OQAOrder INNER JOIN
			--			  dbo.WorkflowStep ON dbo.OQAOrder.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId 
			--			   INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			     left join OrderFieldSetting on OrderFieldSetting.OrderFieldSettingId=OQAOrder.OrderFieldSettingId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.OQAOrder.WorkflowStepId =@I_Parameter	 and IsCancel=0
			--			ORDER BY  OrderFieldSetting.OrderName,OQAOrder.CreateDate		
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行
				SELECT     OQAOrderTVId,
		
					  OQAOrderName,
					   
			           (case when AffirmResult='0'  then '待检'  when AffirmResult='1' then '合格' when AffirmResult='3' then '免检' else  '不合格' end)   as  AffirmResult,
					     OrderFieldSetting.OrderName
					      
						   
					  
			FROM        OQAOrderTV
			               inner join OrderFieldSetting on OrderFieldSetting.OrderFieldSettingId=OQAOrderTV.OrderFieldSettingId
					where  IsCancel=0
             return 0

END