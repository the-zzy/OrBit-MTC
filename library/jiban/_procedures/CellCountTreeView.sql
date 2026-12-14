-- =============================================
-- Author:		<terry>
-- Create date: <02 28 2012  2:02PM>
-- Description:	为Cell创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- EXEC CellCountTreeView
-- =============================================
CREATE PROCEDURE dbo.CellCountTreeView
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

	--获取登陆用户的工厂和部门
    DECLARE @FactoryId CHAR(12) ,
        @DivisionId CHAR(12);
    SELECT  @FactoryId = FactoryId, @DivisionId = DivisionId
    FROM    SysUser
    WHERE   UserId = @I_OrBitUserId;
		
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
    IF @I_ParentPKId <> ''
    BEGIN
        SELECT  CAST(ROW_NUMBER() OVER ( ORDER BY CellType ) AS INT) AS '序号', a.CellType AS '类型',
                CAST(COUNT(1) AS NVARCHAR(100)) AS 总数量,
                CAST(SUM(CASE WHEN a.IsActivity = 0 AND ISNULL(b.CellName, '') <> '' THEN 1
                              ELSE 0
                         END) AS NVARCHAR(100)) AS '已使用', CAST(SUM(CASE WHEN a.IsActivity = 1 THEN 1
                                                                        ELSE 0
                                                                   END) AS NVARCHAR(100)) AS '空闲',
                CAST(SUM(CASE WHEN a.IsActivity = 0 AND ISNULL(b.CellName, '') = '' THEN 1
                              ELSE 0
                         END) AS NVARCHAR(100)) AS '不可用', CONVERT(NVARCHAR(20), GETDATE(), 120) AS '时间'
        FROM    dbo.Cell a
        LEFT JOIN (
                    SELECT DISTINCT
                            CellName
                    FROM    dbo.WW_RMInventory
                    WHERE   ISNULL(CellName, '') <> '' AND IsIssueToPickingList = 0
                  ) b ON b.CellName = a.CellName
        WHERE   a.IsAGVCell = 1
        GROUP BY a.CellType
        UNION ALL
        SELECT  9 AS '序号', '总计' AS '类型', CAST(COUNT(1) AS NVARCHAR(100)) AS 总数量,
                CAST(SUM(CASE WHEN a.IsActivity = 0 AND ISNULL(b.CellName, '') <> '' THEN 1
                              ELSE 0
                         END) AS NVARCHAR(100)) AS '已使用', CAST(SUM(CASE WHEN a.IsActivity = 1 THEN 1
                                                                        ELSE 0
                                                                   END) AS NVARCHAR(100)) AS '空闲',
                CAST(SUM(CASE WHEN a.IsActivity = 0 AND ISNULL(b.CellName, '') = '' THEN 1
                              ELSE 0
                         END) AS NVARCHAR(100)) AS '不可用', CONVERT(NVARCHAR(20), GETDATE(), 120) AS '时间'
        FROM    dbo.Cell a
        LEFT JOIN (
                    SELECT DISTINCT
                            CellName
                    FROM    dbo.WW_RMInventory
                    WHERE   ISNULL(CellName, '') <> '' AND IsIssueToPickingList = 0
                  ) b ON b.CellName = a.CellName
        WHERE   a.IsAGVCell = 1
        UNION ALL
        SELECT  10, '', '上架总数量' AS '上架总数量', '下架总数量' AS '下架总数量', '上下架总数量' AS '上下架总数量', '', '上下架日期' AS '时间'
        UNION ALL
        SELECT  a.Seq + 10, '', CAST(ISNULL(B.UPQty, 0) AS NVARCHAR(100)) AS '上架总数量',
                CAST(ISNULL(c.DownQty, 0) AS NVARCHAR(100)) AS '下架总数量',
                CAST(ISNULL(B.UPQty, 0) + ISNULL(c.DownQty, 0) AS NVARCHAR(100)) AS '上下架总数量', '',
                CONVERT(VARCHAR(10), a.UpDownDate, 120) AS '时间'
        FROM    (
                  SELECT    ROW_NUMBER() OVER ( ORDER BY CONVERT(VARCHAR(10), A.CreateDate, 23) DESC ) AS Seq,
                            CONVERT(VARCHAR(10), a.CreateDate, 23) AS UpDownDate
                  FROM      AGVTaskInstructItem a WITH(NOLOCK)
                  INNER JOIN AGVTaskInstruct B   WITH(NOLOCK) ON B.AGVTaskInstructId = a.AGVTaskInstructId
                  WHERE     a.CreateDate > GETDATE() - 15 AND IsSendAGV = 1
                  GROUP BY  CONVERT(VARCHAR(10), a.CreateDate, 23)
                ) a
        LEFT JOIN (
                    SELECT  COUNT(DISTINCT a.CellName) UPQty, CONVERT(VARCHAR(10), a.CreateDate, 23) AS UpDownDate
                    FROM    AGVTaskInstructItem a  WITH(NOLOCK)
                    INNER JOIN AGVTaskInstruct B  WITH(NOLOCK) ON B.AGVTaskInstructId = a.AGVTaskInstructId
                    WHERE   a.CreateDate > GETDATE() - 15 AND IsSendAGV = 1 AND B.TaskType = 0
                    GROUP BY CONVERT(VARCHAR(10), a.CreateDate, 23)
                  ) B ON B.UpDownDate = a.UpDownDate
        LEFT JOIN (
                    SELECT  ROW_NUMBER() OVER ( ORDER BY CONVERT(VARCHAR(10), A.CreateDate, 23) DESC ) AS Seq,
                            COUNT(DISTINCT a.CellName) DownQty, CONVERT(VARCHAR(10), a.CreateDate, 23) AS UpDownDate
                    FROM    AGVTaskInstructItem a  WITH(NOLOCK)
                    INNER JOIN AGVTaskInstruct B   WITH(NOLOCK) ON B.AGVTaskInstructId = a.AGVTaskInstructId
                    WHERE   a.CreateDate > GETDATE() - 15 AND IsSendAGV = 1 AND B.TaskType = 1
                    GROUP BY CONVERT(VARCHAR(10), a.CreateDate, 23)
                  ) c ON c.UpDownDate = a.UpDownDate
        ORDER BY 序号;
        RETURN 0;
    END;
	
    IF @I_PKId <> ''
    BEGIN
        SELECT  CAST(ROW_NUMBER() OVER ( ORDER BY CellType ) AS INT) AS '序号', a.CellType AS '类型',
                CAST(COUNT(1) AS NVARCHAR(100)) AS 总数量,
                SUM(CASE WHEN a.IsActivity = 0 AND ISNULL(b.CellName, '') <> '' THEN 1
                         ELSE 0
                    END) AS '已使用', SUM(CASE WHEN a.IsActivity = 1 THEN 1
                                            ELSE 0
                                       END) AS '空闲',
                SUM(CASE WHEN a.IsActivity = 0 AND ISNULL(b.CellName, '') = '' THEN 1
                         ELSE 0
                    END) AS '不可用', CONVERT(NVARCHAR(20), GETDATE(), 120) AS '时间'
        FROM    dbo.Cell a
        LEFT JOIN (
                    SELECT DISTINCT
                            CellName
                    FROM    dbo.WW_RMInventory
                    WHERE   ISNULL(CellName, '') <> '' AND IsIssueToPickingList = 0
                  ) b ON b.CellName = a.CellName
        WHERE   a.IsAGVCell = 1
        GROUP BY a.CellType
        UNION ALL
        SELECT  '' AS '序号', '总计' AS '类型', CAST(COUNT(1) AS NVARCHAR(100)) AS 总数量,
                SUM(CASE WHEN a.IsActivity = 0 AND ISNULL(b.CellName, '') <> '' THEN 1
                         ELSE 0
                    END) AS '已使用', SUM(CASE WHEN a.IsActivity = 1 THEN 1
                                            ELSE 0
                                       END) AS '空闲',
                SUM(CASE WHEN a.IsActivity = 0 AND ISNULL(b.CellName, '') = '' THEN 1
                         ELSE 0
                    END) AS '不可用', CONVERT(NVARCHAR(20), GETDATE(), 120) AS '时间'
        FROM    dbo.Cell a
        LEFT JOIN (
                    SELECT DISTINCT
                            CellName
                    FROM    dbo.WW_RMInventory
                    WHERE   ISNULL(CellName, '') <> '' AND IsIssueToPickingList = 0
                  ) b ON b.CellName = a.CellName
        WHERE   a.IsAGVCell = 1
        ORDER BY a.CellType; 
        RETURN 0;
    END;


    SELECT  CAST(ROW_NUMBER() OVER ( ORDER BY CellType ) AS INT) AS '序号', a.CellType AS '类型',
            CAST(COUNT(1) AS NVARCHAR(100)) AS 总数量,
            SUM(CASE WHEN a.IsActivity = 0 AND ISNULL(b.CellName, '') <> '' THEN 1
                     ELSE 0
                END) AS '已使用', SUM(CASE WHEN a.IsActivity = 1 THEN 1
                                        ELSE 0
                                   END) AS '空闲', SUM(CASE WHEN a.IsActivity = 0 AND ISNULL(b.CellName, '') = '' THEN 1
                                                          ELSE 0
                                                     END) AS '不可用', CONVERT(NVARCHAR(20), GETDATE(), 120) AS '时间'
    FROM    dbo.Cell a
    LEFT JOIN (
                SELECT DISTINCT
                        CellName
                FROM    dbo.WW_RMInventory
                WHERE   ISNULL(CellName, '') <> '' AND IsIssueToPickingList = 0
              ) b ON b.CellName = a.CellName
    WHERE   a.IsAGVCell = 1
    GROUP BY a.CellType
    UNION ALL
    SELECT  11 AS '序号', '总计' AS '类型', CAST(COUNT(1) AS NVARCHAR(100)) AS 总数量,
            SUM(CASE WHEN a.IsActivity = 0 AND ISNULL(b.CellName, '') <> '' THEN 1
                     ELSE 0
                END) AS '已使用', SUM(CASE WHEN a.IsActivity = 1 THEN 1
                                        ELSE 0
                                   END) AS '空闲', SUM(CASE WHEN a.IsActivity = 0 AND ISNULL(b.CellName, '') = '' THEN 1
                                                          ELSE 0
                                                     END) AS '不可用', CONVERT(NVARCHAR(20), GETDATE(), 120) AS '时间'
    FROM    dbo.Cell a
    LEFT JOIN (
                SELECT DISTINCT
                        CellName
                FROM    dbo.WW_RMInventory
                WHERE   ISNULL(CellName, '') <> '' AND IsIssueToPickingList = 0
              ) b ON b.CellName = a.CellName
    WHERE   a.IsAGVCell = 1
    ORDER BY a.CellType; 
 


	  

 
 
    RETURN 0;

END;












