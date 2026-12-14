
-- =============================================
-- Author:		<administrator>
-- Create date: <11  8 2015 11:20AM>
-- Description:	为PUROFAssets创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PUROFAssetsTreeView]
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
		DECLARE @workflowstepid CHAR( 12),@workflowid CHAR( 12)
	 
	
	
	DECLARE @firstWorkflowstepid CHAR( 12)
    
	 

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT   PUROFAssetsId, ApplySN, ApplicationContent,PUROFAssets.UserName AS '申请者',CONVERT(NVARCHAR(20), CreateDate) AS '建单时间'
FROM      PUROFAssets
			where PUROFAssetsId=@I_PKId  
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			BEGIN
			 
				set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
				SELECT @workflowid=workflowid FROM dbo.WorkflowStep WHERE WorkflowStepId =@I_Parameter
				---得到排序第一的节点，即第一个节点时把谁创建的数据给谁显示出来，否则不按创建者显示出来，而按规程中的下面挂的用户显示出来
				
				IF @firstWorkflowstepid=LTRIM(RTRIM(@I_Parameter))
				 begin
				SELECT   COUNT(*) AS CountId
						FROM      dbo.PUROFAssets INNER JOIN
						dbo.WorkflowStep ON dbo.PUROFAssets.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
						dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
						WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.PUROFAssets.WorkflowStepId =@I_Parameter AND PUROFAssets.UserId =@I_OrBitUserId and  PUROFAssets.ApplyType ='0' AND PUROFAssets.isdelete='0'
				return 0
				 END
                 ELSE
                 BEGIN
				 SELECT   COUNT(*) AS CountId
						FROM      dbo.PUROFAssets INNER JOIN
						dbo.WorkflowStep ON dbo.PUROFAssets.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
						dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
						WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.PUROFAssets.WorkflowStepId =@I_Parameter   and  PUROFAssets.ApplyType ='0' AND PUROFAssets.isdelete='0'
                 end
			END
			
			if ltrim(@I_Parameter)<>''
			BEGIN
			
			---得到排序第一的节点，即第一个节点时把谁创建的数据给谁显示出来，否则不按创建者显示出来，而按规程中的下面挂的用户显示出来
			SELECT @workflowid=workflowid FROM dbo.WorkflowStep WHERE WorkflowStepId =@I_Parameter
            SELECT TOP 1 @firstWorkflowstepid=WorkflowStepId  FROM dbo.WorkflowPath WHERE WorkflowId=@workflowid ORDER BY WorkflowPathId
			 
            IF @firstWorkflowstepid=LTRIM(RTRIM(@I_Parameter))
				 begin
				
				SELECT PUROFAssets.PUROFAssetsId, PUROFAssets.ApplySN , PUROFAssets.ApplicationContent ,PUROFAssets.UserName AS '申请者',CONVERT(NVARCHAR(20), PUROFAssets.CreateDate) AS '建单时间'
						FROM         dbo.PUROFAssets INNER JOIN
						  dbo.WorkflowStep ON dbo.PUROFAssets.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
						  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
						WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.PUROFAssets.WorkflowStepId =@I_Parameter AND PUROFAssets.UserId =@I_OrBitUserId   AND PUROFAssets.ApplyType ='0' AND PUROFAssets.isdelete='0'
								
				return 0
				end
				ELSE
                BEGIN

					SELECT PUROFAssets.PUROFAssetsId, PUROFAssets.ApplySN , PUROFAssets.ApplicationContent ,PUROFAssets.UserName AS '申请者',CONVERT(NVARCHAR(20), PUROFAssets.CreateDate) AS '建单时间'
						FROM         dbo.PUROFAssets INNER JOIN
						  dbo.WorkflowStep ON dbo.PUROFAssets.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
						  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
						WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.PUROFAssets.WorkflowStepId =@I_Parameter  AND PUROFAssets.ApplyType ='0' AND PUROFAssets.isdelete='0'
								
				return 0
                end
			end 
			
			--向前台返回所有的数据时执行
				SELECT   PUROFAssetsId, ApplySN, ApplicationContent,PUROFAssets.UserName AS '申请者',CONVERT(NVARCHAR(20), PUROFAssets.CreateDate) AS '建单时间'
              FROM      PUROFAssets WHERE  PUROFAssets.ApplyType ='0' AND PUROFAssets.isdelete='0'
			  
			return 0
   
 

END