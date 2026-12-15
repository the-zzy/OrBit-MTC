-- =====================================================================
-- 总装 SKD：订单完成邮件收件人改为读取用户编码
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 对象：dbo.Auto_SKDOrderCompletedSendMail
--
-- 改动：
--   1) 收件人不再写死，改为读取 UserCode 根节点「SKD成品订单完成邮件收件人」下的
--      子项 UserCodeName（多个邮箱用分号拼接），客户可在用户编码界面直接维护
--   2) 未配置任何收件人时返回 -1 并提示；两封邮件的发送逻辑和列不变
--   3) 第二封 515/514 判定改为只看同一 SOName 下的 539Q 子订单清单明细
--   4) 没有数据也发邮件（正文带摘要、无附件，写“无”）
-- 回滚：rollback/18_modify-Auto_SKDOrderCompletedSendMail-UserCode-receiver.rollback.sql
-- =====================================================================
ALTER PROCEDURE [dbo].[Auto_SKDOrderCompletedSendMail]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,
    @SendDate DATE = NULL
AS
BEGIN
    BEGIN TRY
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    -- 不传日期时默认取前一天（脚本每天 8 点跑，统计前一天完成的成品订单）
    DECLARE @Today DATE = ISNULL(@SendDate, DATEADD(DAY, -1, CAST(GETDATE() AS DATE)));
    DECLARE @Receiver NVARCHAR(MAX) = N'';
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
    DECLARE @Cnt INT = 0;
    DECLARE @Summary NVARCHAR(MAX) = N'';

    -- 收件人：读取用户编码根节点「SKD成品订单完成邮件收件人」下的子项邮箱
    SELECT  @Receiver = STUFF((
        SELECT  N';' + LTRIM(RTRIM(c.UserCodeName))
        FROM    dbo.UserCode c WITH (NOLOCK)
        INNER JOIN dbo.UserCode p WITH (NOLOCK)
                ON p.UserCodeId = c.ParentUserCodeId
        WHERE   RTRIM(ISNULL(p.ParentUserCodeId, N'')) = N''
          AND   RTRIM(ISNULL(p.UserCodeName, N'')) = N'SKD成品订单完成邮件收件人'
          AND   ISNULL(LTRIM(RTRIM(c.UserCodeName)), N'') <> N''
        ORDER BY c.UserCodeName
        FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 1, N'');

    IF ISNULL(LTRIM(RTRIM(@Receiver)), N'') = N''
    BEGIN
        SET @I_ReturnMessage = N'ServerMessage:未配置用户编码【SKD成品订单完成邮件收件人】的收件邮箱';
        RETURN -1;
    END;

    -- ========== 第一封：全部成品订单 ==========
    IF OBJECT_ID(N'tempdb..#SKDOrder') IS NOT NULL
        DROP TABLE #SKDOrder;

    SELECT  o.OrderNo, o.ProductsCode, o.Customer, o.BusinessName, o.AssemblyType,
            o.SizeDesc, o.Area, o.Preparer, o.MainStateDesc, o.CompleteTimeText, o.CreateTime
    INTO    #SKDOrder
    FROM (
        SELECT  a.OrderNo, a.ProductsCode, a.Customer, ISNULL(c.SalesName, N'') AS BusinessName,
                CASE WHEN ISNULL(c.AssemblyType, N'') <> N'' THEN c.AssemblyType
                     WHEN LEFT(a.SOName, 3) IN (N'203', N'212', N'221') THEN N'CKD'
                     WHEN LEFT(a.SOName, 3) IN (N'202', N'213') THEN N'SKD'
                     WHEN LEFT(a.SOName, 3) IN (N'201') THEN N'FG'
                     ELSE N''
                END AS AssemblyType,
                IIF(a.ProductsCode LIKE '7%', SUBSTRING(a.ProductsCode, 9, 2), SUBSTRING(a.ProductsCode, 5, 2)) AS SizeDesc,
                a.Area, a.Preparer,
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
                CONVERT(VARCHAR(19), a.CompleteTime, 120) AS CompleteTimeText,
                a.CreateTime
        FROM    dbo.SKDOrderInfo a WITH (NOLOCK)
        LEFT JOIN dbo.SO c WITH (NOLOCK) ON c.SOName = a.SOName
        WHERE   ISNULL(a.ProductsCode, N'') LIKE N'745%'
          AND   a.MainState = '7'
          AND   a.CompleteTime >= @Today
          AND   a.CompleteTime < DATEADD(DAY, 1, @Today)
    ) o;

    SET @Cnt = 0;
    SET @Summary = N'';
    SELECT @Cnt = COUNT(*) FROM #SKDOrder;

    IF @Cnt > 0
    BEGIN
        SELECT @Summary = STUFF((
            SELECT  N'、' + ISNULL(o.OrderNo, N'') + N'（' + ISNULL(o.Customer, N'') + N'）'
            FROM    #SKDOrder o
            ORDER BY o.CreateTime DESC, o.OrderNo
            FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 1, N'');

        SET @Content = N'日期 ' + CONVERT(VARCHAR(10), @Today, 120) + N' 已完成SKD成品订单共 '
                     + CAST(@Cnt AS NVARCHAR(10)) + N' 条：' + @Summary + N'。详见附件。';

        SET @ExcelJson = N'';
        SELECT  @ExcelJson = (
            SELECT  1 AS ExportType,
                    @FileName AS FileName,
                    @Template AS Template,
                    (
                        SELECT  0 AS SheetNO,
                                (
                                    SELECT  o.OrderNo AS '订单号',
                                            o.ProductsCode AS '成品编码',
                                            o.Customer AS '客户',
                                            o.BusinessName AS '业务',
                                            o.AssemblyType AS '组装类型',
                                            o.SizeDesc AS '尺寸',
                                            o.Area AS '国家',
                                            o.Preparer AS '编制人',
                                            o.MainStateDesc AS '订单完成状态',
                                            o.CompleteTimeText AS '时间'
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
    END
    ELSE
    BEGIN
        SET @Content = N'日期 ' + CONVERT(VARCHAR(10), @Today, 120) + N' 已完成SKD成品订单：无。';

        DROP TABLE #SKDOrder;

        EXEC @Rc = dbo.API_SendMail
            @Subject = @Subject,
            @Content = @Content,
            @IsHtml = 'false',
            @FilePath = N'',
            @Receiver = @Receiver,
            @I_ReturnMessage = @Msg OUTPUT;
    END;

    SET @I_ReturnMessage = ISNULL(@Msg, N'');
    IF @Rc = -1
        RETURN -1;

    -- ========== 第二封：ONN / 夏普，检查散件是否包含 515、514 明细 ==========
    IF OBJECT_ID(N'tempdb..#SKDCheck') IS NOT NULL
        DROP TABLE #SKDCheck;

    SELECT  o.OrderNo, o.ProductsCode, o.Customer, o.BusinessName, o.Preparer, o.MainStateDesc,
            o.CompleteTimeText, o.Has515, o.Has514, o.CreateTime
    INTO    #SKDCheck
    FROM (
        SELECT  a.OrderNo, a.ProductsCode, a.Customer, ISNULL(c.SalesName, N'') AS BusinessName, a.Preparer,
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
                              AND   ISNULL(s.ProductsCode, N'') LIKE N'539Q%'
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
                              AND   ISNULL(s.ProductsCode, N'') LIKE N'539Q%'
                              AND   LEFT(LTRIM(RTRIM(ISNULL(si.MtcPartNo, N''))), 3) = N'514'
                        ) THEN N'是' ELSE N'否'
                END AS Has514,
                CONVERT(VARCHAR(19), a.CompleteTime, 120) AS CompleteTimeText,
                a.CreateTime
        FROM    dbo.SKDOrderInfo a WITH (NOLOCK)
        LEFT JOIN dbo.SO c WITH (NOLOCK) ON c.SOName = a.SOName
        WHERE   ISNULL(a.ProductsCode, N'') LIKE N'745%'
          AND   a.MainState = '7'
          AND   a.CompleteTime >= @Today
          AND   a.CompleteTime < DATEADD(DAY, 1, @Today)
          AND   ( a.Customer = N'ONN' OR UPPER(ISNULL(a.Customer, N'')) LIKE N'%SHARP%' )
    ) o;

    SET @Cnt = 0;
    SET @Summary = N'';
    SELECT @Cnt = COUNT(*) FROM #SKDCheck;

    IF @Cnt > 0
    BEGIN
        SELECT @Summary = STUFF((
            SELECT  N'、' + ISNULL(o.OrderNo, N'') + N'（' + ISNULL(o.Customer, N'')
                  + N'，515：' + ISNULL(o.Has515, N'') + N'，514：' + ISNULL(o.Has514, N'') + N'）'
            FROM    #SKDCheck o
            ORDER BY o.CreateTime DESC, o.OrderNo
            FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 1, N'');

        SET @ContentCheck = N'日期 ' + CONVERT(VARCHAR(10), @Today, 120) + N' ONN/夏普成品订单共 '
                          + CAST(@Cnt AS NVARCHAR(10)) + N' 条：' + @Summary + N'。详见附件。';

        SET @ExcelJson = N'';
        SELECT  @ExcelJson = (
            SELECT  1 AS ExportType,
                    @FileNameCheck AS FileName,
                    @TemplateCheck AS Template,
                    (
                        SELECT  0 AS SheetNO,
                                (
                                    SELECT  o.OrderNo AS '订单号',
                                            o.ProductsCode AS '成品编码',
                                            o.Customer AS '客户',
                                            o.BusinessName AS '业务',
                                            o.Preparer AS '编制人',
                                            o.MainStateDesc AS '订单状态',
                                            o.CompleteTimeText AS '时间',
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
    END
    ELSE
    BEGIN
        SET @ContentCheck = N'日期 ' + CONVERT(VARCHAR(10), @Today, 120) + N' ONN/夏普成品订单：无。';

        DROP TABLE #SKDCheck;

        EXEC @Rc = dbo.API_SendMail
            @Subject = @SubjectCheck,
            @Content = @ContentCheck,
            @IsHtml = 'false',
            @FilePath = N'',
            @Receiver = @Receiver,
            @I_ReturnMessage = @Msg2 OUTPUT;
    END;

    IF ISNULL(@Msg2, N'') <> N''
        SET @I_ReturnMessage = ISNULL(@I_ReturnMessage, N'') + N'; ' + @Msg2;
    IF @Rc = -1
        RETURN -1;

    RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        IF OBJECT_ID(N'tempdb..#SKDOrder') IS NOT NULL DROP TABLE #SKDOrder;
        IF OBJECT_ID(N'tempdb..#SKDCheck') IS NOT NULL DROP TABLE #SKDCheck;

        INSERT INTO dbo.SqlProcedureIssueLog (
            ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId
        )
        VALUES (
            N'Auto_SKDOrderCompletedSendMail', N'SQL_EXCEPTION', N'CATCH',
            N'SKD成品订单完成邮件异常', @ErrNum, @ErrLine, @ErrMsg, N''
        );

        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;
