
-- =============================================
-- Author:		<1001714>
-- Create date: <05 20 2021  8:19AM>
-- Description:	为PlacodeBorrow创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PlacodeBorrowTreeView]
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
        SELECT  a.PlacodeBorrowId, CONVERT(VARCHAR(10), a.CreateDate, 120) AS '日期', a.BorrowName,
                CASE WHEN a.IsRec = 0 THEN '未接收'
                     WHEN a.IsRec = 1 THEN '已接收'
                     WHEN a.IsRec = 2 THEN '已退回'
                END '状态', a.SOName, RIGHT(b.MOName, 10) AS MOName, p.prdname AS ProductName, a.LotQty AS '过板数量',
                a.WorkShop 'From车间', ToWorkShop AS 'To车间', CASE WHEN ISNULL(a.IsRec, 0) = 1 THEN '[RowColor:YDZ]'
                                                            WHEN ISNULL(a.IsRec, 0) = 2 THEN '[RowColor:Y4Z]'
                                                            ELSE '[RowColor:YAZ]'
                                                       END ColorControlId
        FROM    PlacodeBorrow a ( NOLOCK )
        LEFT JOIN dbo.MO b ( NOLOCK ) ON b.MOId = a.MOId
        LEFT JOIN dbo.Product p ( NOLOCK ) ON p.ProductId = a.ProductId
        LEFT JOIN dbo.PersonInfo ps ( NOLOCK ) ON ps.PersonNumber = a.Operator
        LEFT JOIN dbo.PersonInfo pc ( NOLOCK ) ON pc.PersonNumber = a.RecUser
        WHERE   a.PlacodeBorrowId = @I_PKId;

        RETURN 0;


    END;
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.PlacodeBorrow INNER JOIN
			--			dbo.WorkflowStep ON dbo.PlacodeBorrow.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.PlacodeBorrow.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.PlacodeBorrow INNER JOIN
			--			  dbo.WorkflowStep ON dbo.PlacodeBorrow.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.PlacodeBorrow.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行
    SELECT  a.PlacodeBorrowId, CONVERT(VARCHAR(10), a.CreateDate, 120) AS '日期', a.BorrowName,
            CASE WHEN a.IsRec = 0 THEN '未接收'
                 WHEN a.IsRec = 1 THEN '已接收'
                 WHEN a.IsRec = 2 THEN '已退回'
            END '状态', a.SOName, RIGHT(b.MOName, 10) AS MOName, p.prdname AS ProductName, a.LotQty AS '过板数量',
            a.WorkShop 'From车间', ToWorkShop AS 'To车间', CASE WHEN ISNULL(a.IsRec, 0) = 1 THEN '[RowColor:YDZ]'
                                                            WHEN ISNULL(a.IsRec, 0) = 2 THEN '[RowColor:Y4Z]'
                                                            ELSE '[RowColor:YAZ]'
                                                       END ColorControlId
    FROM    PlacodeBorrow a ( NOLOCK )
    LEFT JOIN dbo.MO b ( NOLOCK ) ON b.MOId = a.MOId
    LEFT JOIN dbo.Product p ( NOLOCK ) ON p.ProductId = a.ProductId
    LEFT JOIN dbo.PersonInfo ps ( NOLOCK ) ON ps.PersonNumber = a.Operator
    LEFT JOIN dbo.PersonInfo pc ( NOLOCK ) ON pc.PersonNumber = a.RecUser
    WHERE   a.IsCancel = 0
    ORDER BY BorrowName DESC;
    RETURN 0;
END;








