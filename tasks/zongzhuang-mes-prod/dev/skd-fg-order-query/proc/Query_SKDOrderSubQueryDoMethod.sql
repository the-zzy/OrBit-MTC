-- =============================================
-- Description:	SKD 成品订单查询 —— 查询表单子查询配置用取数过程
--              由 SysMetadataMethod.SubQuerySQLMethod 绑定，SubQueryParameter=SKDOrderInfoId。
--              主查询选中一条 745 成品订单后，从同一张表 SKDOrderInfo 取该 SOName 下
--              挂的其他子订单（排除本条、排除 745 成品订单）。
-- =============================================
IF OBJECT_ID(N'dbo.Query_SKDOrderSubQueryDoMethod', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.Query_SKDOrderSubQueryDoMethod AS BEGIN SET NOCOUNT ON; SELECT N'''' AS Value; END');
GO
ALTER PROCEDURE [dbo].[Query_SKDOrderSubQueryDoMethod]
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
    @SKDOrderInfoId CHAR(12) = ''
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        DECLARE @SOName NVARCHAR(50) = N'';
        SET @SOName = '';
        SELECT TOP 1 @SOName = a.SOName
        FROM dbo.SKDOrderInfo a WITH (NOLOCK)
        WHERE a.SKDOrderInfoId = @SKDOrderInfoId;

        SELECT  s.OrderNo AS '订单号',
                s.Customer AS '客户',
                CASE WHEN ISNULL(c.AssemblyType, N'') <> N'' THEN c.AssemblyType
                     WHEN LEFT(s.SOName, 3) IN (N'203', N'212', N'221') THEN N'CKD'
                     WHEN LEFT(s.SOName, 3) IN (N'202', N'213') THEN N'SKD'
                     WHEN LEFT(s.SOName, 3) IN (N'201') THEN N'FG'
                     ELSE N''
                END AS '组装类型',
                IIF(s.ProductsCode LIKE '7%', SUBSTRING(s.ProductsCode, 9, 2), SUBSTRING(s.ProductsCode, 5, 2)) AS '尺寸',
                s.Area AS '国家',
                s.Preparer AS '编制人',
                s.ProductsCode AS '成品编码',
                CASE WHEN s.MainState = 0 THEN N'待装箱'
                     WHEN s.MainState = 1 THEN N'待装栈'
                     WHEN s.MainState = 2 THEN N'待QC检验'
                     WHEN s.MainState = 3 THEN N'待入库'
                     WHEN s.MainState = 4 THEN N'待客户检验'
                     WHEN s.MainState = 5 THEN N'待出库'
                     WHEN s.MainState = 6 THEN N'订单完结'
                     WHEN s.MainState = '7' THEN N'已完成'
                     ELSE N'待装箱'
                END AS '订单完成状态'
        FROM dbo.SKDOrderInfo s WITH (NOLOCK)
        LEFT JOIN dbo.SO c WITH (NOLOCK) ON c.SOName = s.SOName
        WHERE ISNULL(@SOName, N'') <> N''
          AND s.SOName = @SOName
          AND s.SKDOrderInfoId <> @SKDOrderInfoId
          AND ISNULL(s.ProductsCode, N'') NOT LIKE N'745%'
        ORDER BY s.OrderNo;

        SET @I_ReturnMessage = N'ServerMessage:获取数据成功!';
        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog (
            ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId
        )
        VALUES (
            'Query_SKDOrderSubQueryDoMethod', N'SQL_EXCEPTION', N'CATCH',
            N'SKD成品订单子订单查询异常', @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId
        );

        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;
GO
