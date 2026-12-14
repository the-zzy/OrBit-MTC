
-- =============================================
-- Author:		<gc3033>
-- Create date: <03  2 2018  9:21AM>
-- Description:	为PretreatmentRework创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PretreatmentReworkTreeView]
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
	DECLARE @Divisionid VARCHAR(12)=''
	SELECT @Divisionid = Divisionid FROM dbo.SysUser WHERE UserId = @I_OrBitUserId
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT PretreatmentReworkId,PRName, Convert(int,ReworkQty) as ReworkQty,
			case PReStates when '0' then '品质待确认' when '1' then '工程待确认' when '2' then '仓库待扫描' else '关闭' end as PReStates,OrderName,
			Operator,
			case PReStates when '3' then '[PReStates:XAY0Z]' else '[PReStates:X4Y0Z]' end as ColorControlId
			FROM        PretreatmentRework
			where PretreatmentReworkId=@I_PKId 
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.PretreatmentRework INNER JOIN
			--			dbo.WorkflowStep ON dbo.PretreatmentRework.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.PretreatmentRework.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.PretreatmentRework INNER JOIN
			--			  dbo.WorkflowStep ON dbo.PretreatmentRework.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.PretreatmentRework.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			IF @I_OrBitUserName IN('YF1002','Liaodm')
			BEGIN
              SELECT    PretreatmentReworkId,PRName, Convert(int,ReworkQty) as ReworkQty,
			case PReStates when '0' then '品质待确认' when '1' then '工程待确认' when '2' then '仓库待扫描' else '关闭' end as PReStates,OrderName,
			Operator,
			case PReStates when '3' then '[PReStates:XAY0Z]' else '[PReStates:X4Y0Z]' end as ColorControlId
			FROM        PretreatmentRework  a WITH(NOLOCK) 
			   
			   WHERE IsCancel=0 
			order by PretreatmentReworkId desc

			  RETURN 0
			end

			
			--向前台返回所有的数据时执行


			SELECT    PretreatmentReworkId,PRName, Convert(int,ReworkQty) as ReworkQty,
			case PReStates when '0' then '品质待确认' when '1' then '工程待确认' when '2' then '仓库待扫描' else '关闭' end as PReStates,OrderName,
			Operator,
			case PReStates when '3' then '[PReStates:XAY0Z]' else '[PReStates:X4Y0Z]' end as ColorControlId
			FROM        PretreatmentRework  a WITH(NOLOCK) 
			   --INNER JOIN dbo.SysUser b WITH(NOLOCK)  ON b.UserId = a.UserId 
			   WHERE a.IsCancel=0-- AND b.DivisionId = @Divisionid
			order by PretreatmentReworkId desc
			return 0
END

--SELECT DISTINCT b.DivisionId FROM dbo.PretreatmentRework  a
--   INNER JOIN dbo.SysUser b ON b.UserId = a.UserId
