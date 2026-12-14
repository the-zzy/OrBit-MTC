-- =============================================
-- Author:		<Wang AL>
-- Create date: <2023.10.17>
-- Description:	为StockList创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE  PROCEDURE dbo.ZPPT_DONETreeView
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
    DECLARE @PlanDate VARCHAR(20)= '';

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
      
        SELECT  ZPPT_DONEId, a.PlanDate, a.PlanLen, a.MOName, p.prdname, c.StockListName, c.CreateDate, d.State AS '工单下达状态',
                e.MOERPStatus, a.MENGE, a.MPSAB, a.MPSDT, a.WERKS, a.LINE_TYPE, a.WORKSHOP, a.SyncModifyDate,
                a.SyncCreateDate
        FROM    ZPPT_DONE a
        LEFT JOIN dbo.StockList_MO b ON b.MOId = a.MOId
        LEFT JOIN dbo.StockList c ON c.StockListId = b.StockListId
        LEFT JOIN dbo.UpSAPWOLog d ON d.MOName = a.MOName
        LEFT JOIN dbo.MO e ON e.MOId = a.MOId
		LEFT JOIN dbo.Product p ON e.ProductId=p.ProductId
        WHERE   a.PlanDate = @PlanDate AND (
                                             c.CreateDate >= @PlanDate OR c.StockListId IS NULL
                                           );

        RETURN 0;

    END;


    IF @I_ParentPKId <> ''
    BEGIN      
      
        SELECT  @PlanDate = ZPP_MPSNO
        FROM    dbo.ZPPT_MPS
        WHERE   ZPPT_MPSID = @I_ParentPKId;
	
     	SELECT DISTINCT  ZPPT_DONEId, a.PlanDate '计划日期', a.PlanLen '计划天数', a.MOName,p.prdname,  d.State AS '工单下达状态',
            e.MOERPStatus,  c.StockListName,a.MENGE, a.MPSAB, a.MPSDT, a.WERKS, a.LINE_TYPE, a.WORKSHOP, c.CreateDate AS '备料单生成日期',a.SyncModifyDate AS '计划最后同步日期',
            a.SyncCreateDate AS '计划创建日期'
        FROM    ZPPT_DONE a
        LEFT JOIN dbo.StockList_MO b ON b.MOId = a.MOId
        LEFT JOIN dbo.StockList c ON c.StockListId = b.StockListId
        LEFT JOIN dbo.UpSAPWOLog d ON d.MOName = a.MOName
        LEFT JOIN dbo.MO e ON e.MOId = a.MOId
		LEFT JOIN dbo.Product p ON e.ProductId=p.ProductId
        WHERE   a.PlanDate = @PlanDate AND (
                                             c.CreateDate >= @PlanDate OR c.StockListId IS NULL
                                           );


        RETURN 0;
    END;
			
	--向前台返回所有的数据时执行 

    SELECT  ZPPT_DONEId,  a.PlanDate '计划日期', a.PlanLen '计划天数', a.MOName,p.prdname,  d.State AS '工单下达状态',
            e.MOERPStatus,c.StockListName,  a.MENGE, a.MPSAB, a.MPSDT, a.WERKS, a.LINE_TYPE, a.WORKSHOP, c.CreateDate AS '备料单生成日期',a.SyncModifyDate AS '计划最后同步日期',
            a.SyncCreateDate AS '计划创建日期'
    FROM    ZPPT_DONE a
    LEFT JOIN dbo.StockList_MO b ON b.MOId = a.MOId
    LEFT JOIN dbo.StockList c ON c.StockListId = b.StockListId
    LEFT JOIN dbo.UpSAPWOLog d ON d.MOName = a.MOName
    LEFT JOIN dbo.MO e ON e.MOId = a.MOId
	LEFT JOIN dbo.Product p ON e.ProductId=p.ProductId


    RETURN 0;
END;






