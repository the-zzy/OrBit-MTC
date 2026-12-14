
-- =============================================
-- Author:		<HJKJ001>
-- Create date: <09 24 2023  4:30PM>
-- Description:	为Man_FirstBoardCheckItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[Man_FirstBoardCheckItemTreeView]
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

	IF @I_ParentPKId <> ''
	BEGIN
		 SELECT Man_FirstBoardCheckItemID,PCIPAddress,Man_FirstBoardCheckItem.FBCCode, Man_FirstBoardCheckItem.Position, Man_FirstBoardCheckItem.MaterialCode,
			Man_FirstBoardCheckItem.MaterialName, Man_FirstBoardCheckItem.LcrStandardValue,
			Man_FirstBoardCheckItem.LcrUnitCode, Man_FirstBoardCheckItem.LcrMaxValue, Man_FirstBoardCheckItem.LcrMinValue,
			Man_FirstBoardCheckItem.LcrCheckValue, Man_FirstBoardCheckItem.ResultType, Man_FirstBoardCheckItem.CheckResult,
			Man_FirstBoardCheckItem.Status, Man_FirstBoardCheckItem.Remarks, Man_FirstBoardCheckItem.Creator,
			Man_FirstBoardCheckItem.CreationDate, Man_FirstBoardCheckItem.LcrType, Man_FirstBoardCheckItem.Size,
			Man_FirstBoardCheckItem.IsSMD, Man_FirstBoardCheckItem.BoardId, Man_FirstBoardCheckItem.FailCause
	 FROM   Man_FirstBoardCheckItem
	 WHERE Man_FirstBoardCheckID = @I_ParentPKId
	END

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT     *
			FROM        Man_FirstBoardCheckItem
			where Man_FirstBoardCheckItemId=@I_PKId 
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.Man_FirstBoardCheckItem INNER JOIN
			--			dbo.WorkflowStep ON dbo.Man_FirstBoardCheckItem.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.Man_FirstBoardCheckItem.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.Man_FirstBoardCheckItem INNER JOIN
			--			  dbo.WorkflowStep ON dbo.Man_FirstBoardCheckItem.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.Man_FirstBoardCheckItem.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行
			SELECT     *
			FROM        Man_FirstBoardCheckItem
			return 0
END

