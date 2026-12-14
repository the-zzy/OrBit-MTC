-- =============================================
-- Author:		<Wang AL>
-- Create date: <2023.11.27>
-- Description:	为StockList创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE   PROCEDURE dbo.StockListLossASideTreeView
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
	
    SELECT  a.StockList_MOId, a.StockListId, CONVERT(VARCHAR(10), a.CreateDate, 120) AS '投单日期', d.StockListName,
            c.MOName, c.MOERPStatus, a.BoardFace, w.WorkcenterName, a.CTypeSequence, a.ATypeSequence, c.MOQtyRequired,
            e.MaterialIssuanceNO AS 'A类发料单', g.MaterialIssuanceNO AS 'C类发料单'
           -- a.Sequence -- , a.ActualBoardFace, a.MOStartTime
    FROM    dbo.StockList_MO a WITH ( NOLOCK )
    LEFT JOIN dbo.StockList_MO b WITH ( NOLOCK ) ON b.MOId = a.MOId AND b.BoardFace = 'A'
    LEFT JOIN dbo.MO c WITH ( NOLOCK ) ON c.MOId = a.MOId
    LEFT JOIN dbo.StockList d WITH ( NOLOCK ) ON d.StockListId = a.StockListId
    LEFT JOIN dbo.Workcenter w WITH ( NOLOCK ) ON w.WorkcenterId = a.WorkcenterID
    LEFT  JOIN dbo.MaterialIssuance e WITH ( NOLOCK ) ON a.StockListId = e.StockListId AND ISNULL(e.ATypeSequence, '') <> ''
    INNER JOIN dbo.MaterialIssuanceMO f WITH ( NOLOCK ) ON f.MaterialIssuanceId = e.MaterialIssuanceID AND f.MOId = a.MOId
    LEFT JOIN dbo.MaterialIssuance g WITH ( NOLOCK ) ON a.StockListId = g.StockListId AND ISNULL(g.ATypeSequence, '') = ''
    INNER JOIN dbo.MaterialIssuanceMO h WITH ( NOLOCK ) ON h.MaterialIssuanceId = g.MaterialIssuanceID AND h.MOId = a.MOId
    WHERE   1 = 1 AND a.BoardFace = 'B' AND c.MOERPStatus = '已释放' AND a.CreateDate >= GETDATE() - 365 AND b.StockList_MOId IS NULL -- AND c.MOName = '001010737828'
    ORDER BY a.CreateDate DESC;


    RETURN 0;
END;




