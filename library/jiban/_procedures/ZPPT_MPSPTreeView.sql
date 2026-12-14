
-- =============================================
-- Author:		<yf1002>
-- Create date: <11 17 2022 10:50AM>
-- Description:	为ZPPT_MPSP创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ZPPT_MPSPTreeView]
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
        SELECT  A1.*, CASE WHEN A2.StockListName IS NULL THEN '未绑定备料单'
                           ELSE A2.StockListName
                      END AS StockListName
        FROM    ZPPT_MPSP A1
        LEFT JOIN StockList A2 ON A2.StockListId = A1.StockListId
        WHERE   ZPPT_MPSPId = @I_PKId; 
        RETURN 0;
    END;
    IF @I_ParentPKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT DISTINCT
                ZPPT_MPSPId, MPSDT, AUFNR, MENGE, MPSAB, LINE_TYPE, CASE LEFT(LINE_TYPE, 1)
                                                                      WHEN 'C' THEN 'DIP'
                                                                      WHEN 'D' THEN 'DIP'
                                                                      WHEN 'S' THEN 'SMT'
                                                                      WHEN 'A' THEN 'AI'
                                                                    END AS 车间, FNAME, MAT_ZK, SPLIT, GRPNO,
                A1.CreateDate, CASE WHEN A2.StockListName IS NULL AND n.StockList_MOId IS NULL THEN '未绑定备料单'
                                    ELSE A2.StockListName
                               END AS StockListName
        FROM    ZPPT_MPSP A1
        LEFT JOIN StockList A2 ON A2.StockListId = A1.StockListId
        LEFT JOIN dbo.MO m ON m.MOName = A1.AUFNR
        LEFT JOIN dbo.StockList_MO n ON n.MOId = m.MOId
        WHERE   ZPPT_MPSID = @I_ParentPKId AND A1.ModifyDate = (
                                                                 SELECT MAX(x.ModifyDate)
                                                                 FROM   dbo.ZPPT_MPSP x
                                                                 WHERE  x.AUFNR = A1.AUFNR AND x.MPSAB = A1.MPSAB
                                                               )
        ORDER BY MPSDT;
			
        RETURN 0;
    END;
			
			--向前台返回所有的数据时执行
    SELECT DISTINCT
            A1.*, CASE WHEN A2.StockListName IS NULL AND n.StockList_MOId IS NULL THEN '未绑定备料单'
                       ELSE A2.StockListName
                  END AS StockListName
    FROM    ZPPT_MPSP A1
    LEFT JOIN StockList A2 ON A2.StockListId = A1.StockListId
    LEFT JOIN dbo.MO m ON m.MOName = A1.AUFNR
    LEFT JOIN dbo.StockList_MO n ON n.MOId = m.MOId
    WHERE   A1.ModifyDate = (
                              SELECT    MAX(x.ModifyDate)
                              FROM      dbo.ZPPT_MPSP x
                              WHERE     x.AUFNR = A1.AUFNR AND x.MPSAB = A1.MPSAB
                            );
    RETURN 0;
END;




