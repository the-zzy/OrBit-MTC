-- =====================================================================
-- 总装 SKD：订单完成邮件增加第二封「ONN / 夏普 成品订单 515/514 检查」
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 对象：dbo.Auto_SKDOrderCompletedSendMail
--
-- 改动：
--   1) 第一封邮件保持不变（全部 745 成品订单，MainState='7'，CompleteTime 为统计日）
--   2) 新增第二封邮件（同一过程内顺序发送，供同一编排调用）：
--      - 在第一封口径上进一步限定客户：ONN、夏普（Customer LIKE '%SHARP%'）
--      - Excel 列：订单号、客户、订单状态、是否包含515、是否包含514
--      - 是否包含515/514：同一 SOName 下非 745 散件子订单的 SKDOrderItem.MtcPartNo 是否有 515/514 开头明细
--      - 模板：SKD成品订单检查_515_514.xlsx
-- 回滚：rollback/15_modify-Auto_SKDOrderCompletedSendMail-add-customer-check.rollback.sql
-- =====================================================================
ALTER PROCEDURE [dbo].[Auto_SKDOrderCompletedSendMail]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,
    @SendDate DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    -- 不传日期时默认取前一天（脚本每天 8 点跑，统计前一天完成的成品订单）
    DECLARE @Today DATE = ISNULL(@SendDate, DATEADD(DAY, -1, CAST(GETDATE() AS DATE)));
    DECLARE @Receiver NVARCHAR(MAX) = N'zhuozhenyu@szmtc.com.cn';
    DECLARE @Template NVARCHAR(100) = N'SKD成品订单查询.xlsx';
    DECLARE @TemplateCheck NVARCHAR(100) = N'SKD成品订单检查_515_514.xlsx';
    DECLARE @FileName NVARCHAR(100) = N'SKD成品订单查询_' + CONVERT(VARCHAR(10), @Today, 112);
    DECLARE @FileNameCheck NVARCHAR(100) = N'SKD成品订单检查_ONN夏普_' + CONVERT(VARCHAR(10), @Today, 112);
    DECLARE @Subject NVARCHAR(MAX) = N'SKD成品订单完成清单 ' + CONVERT(VARCHAR(10), @Today, 120);
    DECLARE @SubjectCheck NVARCHAR(MAX) = N'SKD成品订单检查清单（ONN/夏普） ' + CONVERT(VARCHAR(10), @Today, 120);
    DECLARE @Content NVARCHAR(MAX) = N'日期 ' + CONVERT(VARCHAR(10), @Today, 120) + N' 完成的SKD成品订单见附件。';
    DECLARE @ContentCheck NVARCHAR(MAX) = N'日期 ' + CONVERT(VARCHAR(10), @Today, 120) + N' 完成的ONN/夏普成品订单及是否包含515、514明细见附件。';
    DECLARE @ExcelJson NVARCHAR(MAX) = N'';
    DECLARE @Msg NVARCHAR(MAX) = N'';
    DECLARE @Msg2 NVARCHAR(MAX) = N'';
    DECLARE @Rc INT = 0;

    -- ========== 第一封：全部成品订单 ==========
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
        WHERE   ISNULL(a.ProductsCode, N'') LIKE N'745%'
          AND   a.MainState = '7'
          AND   a.CompleteTime >= @Today
          AND   a.CompleteTime < DATEADD(DAY, 1, @Today)
    ) o;

    IF NOT EXISTS (SELECT 1 FROM #SKDOrder)
    BEGIN
        DROP TABLE #SKDOrder;
        SET @I_ReturnMessage = N'ServerMessage:' + CONVERT(VARCHAR(10), @Today, 120) + N' 没有已完成的SKD成品订单';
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

    -- ========== 第二封：ONN / 夏普，检查散件是否包含 515、514 明细 ==========
    IF OBJECT_ID(N'tempdb..#SKDCheck') IS NOT NULL
        DROP TABLE #SKDCheck;

    SELECT  o.OrderNo, o.Customer, o.MainStateDesc, o.Has515, o.Has514, o.CreateTime
    INTO    #SKDCheck
    FROM (
        SELECT  a.OrderNo, a.Customer,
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
                CASE WHEN EXISTS (
                            SELECT  1
                            FROM    dbo.SKDOrderInfo s WITH (NOLOCK)
                            INNER JOIN dbo.SKDOrderItem si WITH (NOLOCK)
                                    ON si.SKDOrderInfoId = s.SKDOrderInfoId
                            WHERE   s.SOName = a.SOName
                              AND   s.SKDOrderInfoId <> a.SKDOrderInfoId
                              AND   ISNULL(s.ProductsCode, N'') NOT LIKE N'745%'
                              AND   LEFT(LTRIM(RTRIM(ISNULL(si.MtcPartNo, N''))), 3) = N'515'
                        ) THEN N'是' ELSE N'否'
                END AS Has515,
                CASE WHEN EXISTS (
                            SELECT  1
                            FROM    dbo.SKDOrderInfo s WITH (NOLOCK)
                            INNER JOIN dbo.SKDOrderItem si WITH (NOLOCK)
                                    ON si.SKDOrderInfoId = s.SKDOrderInfoId
                            WHERE   s.SOName = a.SOName
                              AND   s.SKDOrderInfoId <> a.SKDOrderInfoId
                              AND   ISNULL(s.ProductsCode, N'') NOT LIKE N'745%'
                              AND   LEFT(LTRIM(RTRIM(ISNULL(si.MtcPartNo, N''))), 3) = N'514'
                        ) THEN N'是' ELSE N'否'
                END AS Has514,
                a.CreateTime
        FROM    dbo.SKDOrderInfo a WITH (NOLOCK)
        WHERE   ISNULL(a.ProductsCode, N'') LIKE N'745%'
          AND   a.MainState = '7'
          AND   a.CompleteTime >= @Today
          AND   a.CompleteTime < DATEADD(DAY, 1, @Today)
          AND   ( a.Customer = N'ONN' OR UPPER(ISNULL(a.Customer, N'')) LIKE N'%SHARP%' )
    ) o;

    IF EXISTS (SELECT 1 FROM #SKDCheck)
    BEGIN
        SET @ExcelJson = N'';
        SELECT  @ExcelJson = (
            SELECT  1 AS ExportType,
                    @FileNameCheck AS FileName,
                    @TemplateCheck AS Template,
                    (
                        SELECT  0 AS SheetNO,
                                (
                                    SELECT  o.OrderNo AS '订单号',
                                            o.Customer AS '客户',
                                            o.MainStateDesc AS '订单状态',
                                            o.Has515 AS '是否包含515',
                                            o.Has514 AS '是否包含514'
                                    FROM    #SKDCheck o
                                    ORDER BY o.CreateTime DESC, o.OrderNo OFFSET 0 ROWS
                                    FOR JSON PATH
                                ) AS SheetData
                        FOR JSON PATH
                    ) AS JsonData
            FOR JSON PATH, INCLUDE_NULL_VALUES, WITHOUT_ARRAY_WRAPPER
        );

        DROP TABLE #SKDCheck;

        EXEC @Rc = dbo.API_ExportExcelAndSendMail
            @ExcelJson = @ExcelJson,
            @Subject = @SubjectCheck,
            @Content = @ContentCheck,
            @IsHtml = 'false',
            @Receiver = @Receiver,
            @I_ReturnMessage = @Msg2 OUTPUT;

        IF ISNULL(@Msg2, N'') <> N''
            SET @I_ReturnMessage = ISNULL(@I_ReturnMessage, N'') + N'; ' + @Msg2;
        IF @Rc = -1
            RETURN -1;
    END
    ELSE
    BEGIN
        DROP TABLE #SKDCheck;
    END;

    RETURN 0;
END;
