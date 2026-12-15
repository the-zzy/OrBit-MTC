-- =============================================
-- Description:	SKD 成品订单查询（查询元对象 SKD19 取数过程）
--              条件：CreateTimeFrom / CreateTimeTo（按 SKDOrderInfo.CreateTime）、
--                    Customer（客户，模糊包含）、AssemblyType（组装类型，支持 FG/SKD/CKD/CBU/空；
--                    传 N'空' 只查组装类型为空；传空串不过滤）。
--              结果：一单一行（成品），子部件由查询表单子查询配置另跑
--                    Query_SKDOrderSubQueryDoMethod（按 SKDOrderInfoId 取明细）。
-- =============================================
IF OBJECT_ID(N'dbo.Query_SKDOrderQueryDoMethod', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.Query_SKDOrderQueryDoMethod AS BEGIN SET NOCOUNT ON; SELECT N'''' AS Value; END');
GO
ALTER PROCEDURE [dbo].[Query_SKDOrderQueryDoMethod]
    @I_Sender NVARCHAR(200) = '' ,
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT ,
    @I_LanguageId CHAR(1) = '1' ,
    @I_PlugInCommand VARCHAR(5) = '' ,
    @I_OrBitUserId CHAR(12) = '' ,
    @I_OrBitUserName NVARCHAR(100) = '' ,
    @I_ResourceId CHAR(12) = '' ,
    @I_ResourceName NVARCHAR(100) = '' ,
    @I_PKid CHAR(12) = '' ,
    @I_ParentPKId CHAR(12) = '' ,
    @I_Parameter NVARCHAR(100) = '' ,
    @CreateTimeFrom DATETIME = NULL ,
    @CreateTimeTo DATETIME = NULL ,
    @Customer NVARCHAR(200) = N'' ,
    @AssemblyType NVARCHAR(50) = N''
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        IF OBJECT_ID(N'tempdb..#SKDOrder') IS NOT NULL DROP TABLE #SKDOrder;

        SELECT  o.SKDOrderInfoId, o.OrderNo, o.Customer, o.AssemblyType,
                o.SizeDesc, o.Area, o.Preparer, o.ProductsCode, o.MainStateDesc, o.CreateTime
        INTO    #SKDOrder
        FROM (
            SELECT  a.SKDOrderInfoId, a.OrderNo, a.Customer,
                    CASE WHEN ISNULL(c.AssemblyType, N'') <> N'' THEN c.AssemblyType
                         WHEN LEFT(a.SOName, 3) IN (N'203', N'212', N'221') THEN N'CKD'
                         WHEN LEFT(a.SOName, 3) IN (N'202', N'213') THEN N'SKD'
                         WHEN LEFT(a.SOName, 3) IN (N'201') THEN N'FG'
                         ELSE N''
                    END AS AssemblyType,
                    IIF(a.ProductsCode LIKE '7%', SUBSTRING(a.ProductsCode, 9, 2), SUBSTRING(a.ProductsCode, 5, 2)) AS SizeDesc,
                    a.Area, a.Preparer, a.ProductsCode,
                    CASE WHEN a.MainState = 0 THEN N'待装箱'
                         WHEN a.MainState = 1 THEN N'待装栈'
                         WHEN a.MainState = 2 THEN N'待QC检验'
                         WHEN a.MainState = 3 THEN N'待入库'
                         WHEN a.MainState = 4 THEN N'待客户检验'
                         WHEN a.MainState = 5 THEN N'待出库'
                         WHEN a.MainState = 6 THEN N'订单完结'
                         WHEN a.MainState = '7' THEN N'已完成'
                         ELSE N'待装箱'
                    END AS MainStateDesc,
                    a.CreateTime
            FROM dbo.SKDOrderInfo a WITH (NOLOCK)
            LEFT JOIN dbo.SO c WITH (NOLOCK) ON c.SOName = a.SOName
            WHERE ISNULL(a.ProductsCode, N'') LIKE N'745%'
              AND (a.CreateTime >= @CreateTimeFrom OR ISNULL(@CreateTimeFrom, '') = '')
              AND (a.CreateTime < DATEADD(DAY, 1, @CreateTimeTo) OR ISNULL(@CreateTimeTo, '') = '')
              AND (ISNULL(@Customer, N'') = N'' OR ISNULL(a.Customer, N'') LIKE N'%' + @Customer + N'%')
        ) o
        WHERE ISNULL(@AssemblyType, N'') = N''
           OR ( @AssemblyType = N'空' AND o.AssemblyType = N'' )
           OR ( @AssemblyType <> N'空' AND o.AssemblyType = @AssemblyType );

        SELECT  o.OrderNo AS '订单号',
                o.Customer AS '客户',
                o.AssemblyType AS '组装类型',
                o.SizeDesc AS '尺寸',
                o.Area AS '国家',
                o.Preparer AS '编制人',
                o.ProductsCode AS '成品编码',
                o.MainStateDesc AS '订单完成状态',
                o.SKDOrderInfoId AS SKDOrderInfoId
        FROM #SKDOrder o
        ORDER BY o.CreateTime DESC, o.OrderNo;

        DROP TABLE #SKDOrder;

        SET @I_ReturnMessage = N'ServerMessage:获取数据成功!';
        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        IF OBJECT_ID(N'tempdb..#SKDOrder') IS NOT NULL DROP TABLE #SKDOrder;

        INSERT INTO dbo.SqlProcedureIssueLog (
            ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId
        )
        VALUES (
            'Query_SKDOrderQueryDoMethod', N'SQL_EXCEPTION', N'CATCH',
            N'SKD成品订单查询异常', @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId
        );

        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;
GO
