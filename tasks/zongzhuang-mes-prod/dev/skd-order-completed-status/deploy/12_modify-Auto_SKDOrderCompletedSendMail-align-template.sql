-- =====================================================================
-- 总装 SKD：今日完成订单邮件调整 Excel 模板和筛选口径
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 对象：dbo.Auto_SKDOrderCompletedSendMail
--
-- 改动：
--   1) 模板改为共享目录新建的 SKD成品订单查询.xlsx（表头与主查询列一致，数据从第 2 行起）
--   2) 去掉成品编码 745 开头限制，取当天所有 MainState='7' 且 CompleteTime 为今天的订单
-- 回滚：rollback/12_modify-Auto_SKDOrderCompletedSendMail-align-template.rollback.sql
-- =====================================================================
ALTER PROCEDURE [dbo].[Auto_SKDOrderCompletedSendMail]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,
    @SendDate DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @Today DATE = ISNULL(@SendDate, CAST(GETDATE() AS DATE));
    DECLARE @Receiver NVARCHAR(MAX) = N'zhuozhenyu@szmtc.com.cn';
    DECLARE @Template NVARCHAR(100) = N'SKD成品订单查询.xlsx';
    DECLARE @FileName NVARCHAR(100) = N'SKD成品订单查询_' + CONVERT(VARCHAR(10), @Today, 112);
    DECLARE @Subject NVARCHAR(MAX) = N'SKD成品订单今日完成清单 ' + CONVERT(VARCHAR(10), @Today, 120);
    DECLARE @Content NVARCHAR(MAX) = N'日期 ' + CONVERT(VARCHAR(10), @Today, 120) + N' 完成的SKD成品订单见附件。';
    DECLARE @ExcelJson NVARCHAR(MAX) = N'';
    DECLARE @Msg NVARCHAR(MAX) = N'';
    DECLARE @Rc INT = 0;

    IF OBJECT_ID(N'tempdb..#SKDOrder') IS NOT NULL
        DROP TABLE #SKDOrder;

    SELECT  o.OrderNo, o.Customer, o.AssemblyType, o.SizeDesc, o.Area,
            o.Preparer, o.ProductsCode, o.MainStateDesc, o.CreateTime
    INTO    #SKDOrder
    FROM (
        SELECT  a.OrderNo, a.Customer,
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
        FROM    dbo.SKDOrderInfo a WITH (NOLOCK)
        LEFT JOIN dbo.SO c WITH (NOLOCK) ON c.SOName = a.SOName
        WHERE   a.MainState = '7'
          AND   a.CompleteTime >= @Today
          AND   a.CompleteTime < DATEADD(DAY, 1, @Today)
    ) o;

    IF NOT EXISTS (SELECT 1 FROM #SKDOrder)
    BEGIN
        DROP TABLE #SKDOrder;
        SET @I_ReturnMessage = N'ServerMessage:今天没有已完成的SKD成品订单';
        RETURN 0;
    END;

    SELECT  @ExcelJson = (
        SELECT  1 AS ExportType,
                @FileName AS FileName,
                @Template AS Template,
                (
                    SELECT  0 AS SheetNO,
                            (
                                SELECT  o.OrderNo AS '订单号',
                                        o.Customer AS '客户',
                                        o.AssemblyType AS '组装类型',
                                        o.SizeDesc AS '尺寸',
                                        o.Area AS '国家',
                                        o.Preparer AS '编制人',
                                        o.ProductsCode AS '成品编码',
                                        o.MainStateDesc AS '订单完成状态'
                                FROM    #SKDOrder o
                                ORDER BY o.CreateTime DESC, o.OrderNo OFFSET 0 ROWS
                                FOR JSON PATH
                            ) AS SheetData
                    FOR JSON PATH
                ) AS JsonData
        FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER
    );

    DROP TABLE #SKDOrder;

    EXEC @Rc = dbo.API_ExportExcelAndSendMail
        @ExcelJson = @ExcelJson,
        @Subject = @Subject,
        @Content = @Content,
        @IsHtml = 'false',
        @Receiver = @Receiver,
        @I_ReturnMessage = @Msg OUTPUT;

    SET @I_ReturnMessage = ISNULL(@Msg, N'');
    IF @Rc = -1
        RETURN -1;

    RETURN 0;
END;
