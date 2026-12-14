
-- =============================================
-- Author:		<yf1002>
-- Create date: <06 15 2020  2:11PM>
-- Description:	为ToDOList创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ToDOListTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = ''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT DISTINCT
                a.ToDOListId, CONVERT(VARCHAR(10), a.TaskDate, 120) AS '申请日期', a.TaskName,
                DATEDIFF(DAY, a.TaskDate, GETDATE()) '周期', a.TaskNum, a.TaskDeadDate AS '要求完成日期', p.PersonName AS '项目经理',
                b.PersonName AS '申请人', a.TaskStatus
        FROM    ToDOList a ( NOLOCK )
        LEFT JOIN dbo.PersonInfo b ( NOLOCK ) ON b.PersonNumber = a.ApplyUser
        LEFT JOIN dbo.PersonInfo p ( NOLOCK ) ON p.PersonNumber = a.ProjectMgr
        LEFT JOIN dbo.ToDOListItem c ( NOLOCK ) ON c.ToDOListId = a.ToDOListId
        LEFT JOIN dbo.ToDOListItemLot d ( NOLOCK ) ON d.ToDOListItemId = c.ToDOListItemId
        WHERE   a.ToDOListId = @I_PKId AND IsFinished = 0 AND (
                                                                a.ProjectMgr = @I_OrBitUserName OR c.DevUser = @I_OrBitUserName OR d.DevUser = @I_OrBitUserName
                                                              )
        ORDER BY 周期 DESC;
        RETURN 0;
    END;
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.ToDOList INNER JOIN
			--			dbo.WorkflowStep ON dbo.ToDOList.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.ToDOList.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.ToDOList INNER JOIN
			--			  dbo.WorkflowStep ON dbo.ToDOList.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.ToDOList.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			

    IF ISNULL(@I_OrBitUserName, '') = '1001714'
    BEGIN 

        SELECT  a.ToDOListId, CONVERT(VARCHAR(10), a.TaskDate, 120) AS '申请日期', a.TaskName,
                DATEDIFF(DAY, a.TaskDate, GETDATE()) '周期', a.TaskNum, a.TaskDeadDate AS '要求完成日期',
                c.PersonName AS 'OA项目经理', p.PersonName AS '开发工程师', b.PersonName AS '申请人', a.TaskStatus
        FROM    ToDOList a ( NOLOCK )
        LEFT JOIN dbo.PersonInfo b ( NOLOCK ) ON b.PersonNumber = a.ApplyUser
        LEFT JOIN dbo.PersonInfo p ( NOLOCK ) ON p.PersonNumber = a.ProjectMgr
        LEFT JOIN dbo.PersonInfo c ( NOLOCK ) ON c.PersonNumber = a.OAProjectMgr
        WHERE   IsFinished = 0
        ORDER BY 周期 DESC;
        RETURN 0;

    END; 

    IF NOT EXISTS ( SELECT  *
                    FROM    dbo.PersonInfo
                    WHERE   PersonNumber = @I_OrBitUserName )
    BEGIN 
        SELECT  @I_OrBitUserName = EmployeeNo
        FROM    dbo.SysUser
        WHERE   UserName = @I_OrBitUserName;
    END; 


	--向前台返回所有的数据时执行
    SELECT  a.ToDOListId, CONVERT(VARCHAR(10), a.TaskDate, 120) AS '申请日期', a.TaskName,
            DATEDIFF(DAY, a.TaskDate, GETDATE()) '周期', a.TaskNum, a.TaskDeadDate AS '要求完成日期', p.PersonName AS '项目经理',
            b.PersonName AS '申请人', a.TaskStatus
    FROM    ToDOList a ( NOLOCK )
    LEFT JOIN dbo.PersonInfo b ( NOLOCK ) ON b.PersonNumber = a.ApplyUser
    LEFT JOIN dbo.PersonInfo p ( NOLOCK ) ON p.PersonNumber = a.ProjectMgr
    WHERE   IsFinished = 0 AND ( a.ProjectMgr = @I_OrBitUserName )
    ORDER BY 周期 DESC;
    RETURN 0;
END;













