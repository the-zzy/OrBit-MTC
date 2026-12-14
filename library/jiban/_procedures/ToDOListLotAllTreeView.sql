
-- =============================================
-- Author:		<1001714>
-- Create date: <07  9 2020  7:38AM>
-- Description:	为ToDOListLot创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE  PROCEDURE [dbo].[ToDOListLotAllTreeView]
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

    --IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    --BEGIN
    --    SELECT  ToDOListLotId,ToDOListItemId,WorkDate,AMPM,DevUser,PluginId AS 插件命令,TableName,ProcName,WorkDesc,DailyWorkReview
    --    FROM    ToDOListLot
    --    WHERE   ToDOListLotId = @I_PKId; 
    --    RETURN 0;
    --END;
		
    --IF @I_ParentPKId <> ''  --当SaveData执行完成后刷新单行时执行
    --BEGIN
    --    SELECT  ToDOListLotId,ToDOListItemId,WorkDate,AMPM,DevUser,PluginId AS 插件命令,TableName,ProcName,WorkDesc,DailyWorkReview
    --    FROM    ToDOListLot
    --    WHERE   ToDOListItemId = @I_ParentPKId; 
    --    RETURN 0;
    --END;	
			--向前台返回所有的数据时执行
 --   SELECT  a.ToDOListItemLotId, a.ToDOListItemId,
 --           CAST(DATEPART(YEAR, a.WorkDate) AS NVARCHAR(20)) + '年第' + CAST(DATEPART(WEEK, a.WorkDate) AS NVARCHAR(20)) + '周'
 --           AS '周数', DATENAME(WEEKDAY, a.WorkDate) '星期', a.DevUser AS '开发人工号', b.PersonName AS '开发人名称',
 --           a.WorkDate AS '工作日期', a.AMPM AS '上午下午', a.WorkDesc AS '工作描述', a.DailyWorkReview '工作回顾', c.TaskStep, c.AssignDate, c.TaskDesc, c.DeadDate, d.TaskName
 --   FROM    dbo.ToDOListItemLot a ( NOLOCK )
 --   LEFT JOIN dbo.PersonInfo b ( NOLOCK ) ON b.PersonNumber = a.DevUser
	--LEFT JOIN dbo.ToDOListItem c (NOLOCK) ON c.ToDOListItemId = a.ToDOListItemId
	--LEFT JOIN dbo.ToDOList d (NOLOCK) ON d.ToDOListId = c.ToDOListId
 --   WHERE   a.WorkDate >= DATEADD(DAY, -10, GETDATE())
 --   ORDER BY '周数' DESC, a.DevUser, a.WorkDate, a.AMPM ASC; 

 
    SELECT  '项目经理分类' AS '类别', ISNULL(ps.PersonName, '未分项目') AS '分类名称', CAST(COUNT(*) AS NVARCHAR(500)) AS '数量'
    FROM    dbo.ToDOList a
    LEFT JOIN dbo.PersonInfo ps ON ps.PersonNumber = a.ProjectMgr
    WHERE   a.IsFinished = 0 AND ISNULL(a.TaskNum, '') NOT LIKE 'TDO%'
    GROUP BY ps.PersonName
    UNION ALL
    SELECT  '按公司分类' AS '类别', ISNULL(a.FactoryName, '无公司') AS '分类名称', CAST(COUNT(*) AS NVARCHAR(500)) AS '数量'
    FROM    dbo.ToDOList a
    WHERE   a.IsFinished = 0 AND ISNULL(a.TaskNum, '') NOT LIKE 'TDO%'
    GROUP BY FactoryName
    UNION ALL
    SELECT  '本周任务' AS '类别', ISNULL(ps.PersonName, '') AS '分类名称', a.TaskName AS '数量'
    FROM    dbo.ToDOList a
    LEFT JOIN dbo.PersonInfo ps ON ps.PersonNumber = a.ProjectMgr
    WHERE   a.IsNextWeekToDo = 0 AND ISNULL(a.TaskNum, '') NOT LIKE 'TDO%'
    UNION ALL
    SELECT  '下周任务' AS '类别', ISNULL(ps.PersonName, '') AS '分类名称', a.TaskName AS '数量'
    FROM    dbo.ToDOList a
    LEFT JOIN dbo.PersonInfo ps ON ps.PersonNumber = a.ProjectMgr
    WHERE   a.IsNextWeekToDo = 1 AND ISNULL(a.TaskNum, '') NOT LIKE 'TDO%';



    RETURN 0;



END;




