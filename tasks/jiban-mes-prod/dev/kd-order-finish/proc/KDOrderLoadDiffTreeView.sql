-- 基板正式。散件订单（KDOrderInfo）子页「配载差异」列表。
-- 只读基板本地包装数和配载快照，不跨总装。
-- @I_ParentPKId 是散件订单 KDOrderInfoId。没选订单就不取数。
-- 该单包装数不等于配载数时，按货柜行显示。没有配载行时用订单主键顶一行。

IF OBJECT_ID(N'dbo.KDOrderLoadDiffTreeView', N'P') IS NOT NULL
    DROP PROCEDURE dbo.KDOrderLoadDiffTreeView;
GO

CREATE PROCEDURE [dbo].[KDOrderLoadDiffTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,
    @I_LanguageId CHAR(1) = '1',
    @I_PlugInCommand VARCHAR(5) = '',
    @I_FiltCondition NVARCHAR(MAX) = '',
    @I_OrBitUserId CHAR(12) = '',
    @I_OrBitUserName NVARCHAR(100) = '',
    @I_ResourceId CHAR(12) = '',
    @I_ResourceName NVARCHAR(100) = '',
    @I_PKId CHAR(12) = '',
    @I_ParentPKId CHAR(12) = '',
    @I_Parameter NVARCHAR(100) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    BEGIN TRY
        IF OBJECT_ID(N'tempdb..#Scope') IS NOT NULL DROP TABLE #Scope;
        IF OBJECT_ID(N'tempdb..#Qty') IS NOT NULL DROP TABLE #Qty;

        IF ISNULL(@I_ParentPKId, '') = ''
        BEGIN
            SELECT CONVERT(CHAR(12), '') AS KDOrderLoadDiffId,
                   CONVERT(NVARCHAR(100), N'') AS OrderName,
                   CONVERT(VARCHAR(30), '') AS CkdContainer,
                   CONVERT(DECIMAL(18, 4), 0) AS CkdLineQty,
                   CONVERT(DECIMAL(18, 4), 0) AS CkdPackQty,
                   CONVERT(DECIMAL(18, 4), 0) AS CkdLoadedQty,
                   CONVERT(DECIMAL(18, 4), 0) AS CkdDiffQty,
                   CONVERT(NVARCHAR(10), N'') AS CkdFinish
            WHERE 1 = 0;

            SET @I_ReturnMessage = N'ServerMessage:获取数据成功';
            RETURN 0;
        END

        CREATE TABLE #Scope
        (
            KDOrderInfoId CHAR(12) NOT NULL PRIMARY KEY
        );

        INSERT INTO #Scope (KDOrderInfoId)
        SELECT o.KDOrderInfoId
        FROM dbo.KDOrderInfo AS o
        WHERE o.KDOrderInfoId = @I_ParentPKId
          AND o.OrderType IN ('8', '9', '10')
          AND ISNULL(o.IsCancel, 0) = 0;

        CREATE TABLE #Qty
        (
            KDOrderInfoId CHAR(12) NOT NULL PRIMARY KEY,
            PackQty DECIMAL(18, 4) NOT NULL,
            LoadedQty DECIMAL(18, 4) NOT NULL
        );

        INSERT INTO #Qty (KDOrderInfoId, PackQty, LoadedQty)
        SELECT s.KDOrderInfoId,
               CONVERT(DECIMAL(18, 4), ISNULL(p.PackQty, 0)),
               CONVERT(DECIMAL(18, 4), ISNULL(l.LoadedQty, 0))
        FROM #Scope AS s
        LEFT JOIN (
            SELECT i.KDOrderInfoId,
                   SUM(ISNULL(m.IssuedQty, 0)) AS PackQty
            FROM #Scope AS o
            INNER JOIN dbo.KDOrderItem AS i ON i.KDOrderInfoId = o.KDOrderInfoId
            INNER JOIN dbo.KDMOItem AS m ON m.KDOrderItemId = i.KDOrderItemId
            GROUP BY i.KDOrderInfoId
        ) AS p ON p.KDOrderInfoId = s.KDOrderInfoId
        LEFT JOIN (
            SELECT t.KDOrderInfoId,
                   SUM(ISNULL(t.RealQty, 0)) AS LoadedQty
            FROM #Scope AS o
            INNER JOIN dbo.KDOrderLoadedItem AS t ON t.KDOrderInfoId = o.KDOrderInfoId
            GROUP BY t.KDOrderInfoId
        ) AS l ON l.KDOrderInfoId = s.KDOrderInfoId
        WHERE CONVERT(DECIMAL(18, 4), ISNULL(p.PackQty, 0))
              <> CONVERT(DECIMAL(18, 4), ISNULL(l.LoadedQty, 0));

        SELECT d.KDOrderLoadDiffId,
               d.OrderName,
               d.CkdContainer,
               d.CkdLineQty,
               d.CkdPackQty,
               d.CkdLoadedQty,
               d.CkdDiffQty,
               d.CkdFinish
        FROM (
            SELECT t.KDBoxItemId AS KDOrderLoadDiffId,
                   CONVERT(NVARCHAR(100), o.OrderName) AS OrderName,
                   CONVERT(VARCHAR(30), ISNULL(t.Container, '')) AS CkdContainer,
                   CONVERT(DECIMAL(18, 4), ISNULL(t.RealQty, 0)) AS CkdLineQty,
                   q.PackQty AS CkdPackQty,
                   q.LoadedQty AS CkdLoadedQty,
                   CONVERT(DECIMAL(18, 4), q.PackQty - q.LoadedQty) AS CkdDiffQty,
                   CASE
                       WHEN ISNULL(o.IsManualFinish, 0) = 1 THEN N'已完成'
                       ELSE N'未完成'
                   END AS CkdFinish
            FROM #Qty AS q
            INNER JOIN dbo.KDOrderInfo AS o ON o.KDOrderInfoId = q.KDOrderInfoId
            INNER JOIN dbo.KDOrderLoadedItem AS t ON t.KDOrderInfoId = q.KDOrderInfoId
            WHERE ISNULL(@I_PKId, '') = ''
               OR t.KDBoxItemId = @I_PKId

            UNION ALL

            SELECT q.KDOrderInfoId AS KDOrderLoadDiffId,
                   CONVERT(NVARCHAR(100), o.OrderName) AS OrderName,
                   CONVERT(VARCHAR(30), '') AS CkdContainer,
                   CONVERT(DECIMAL(18, 4), 0) AS CkdLineQty,
                   q.PackQty AS CkdPackQty,
                   q.LoadedQty AS CkdLoadedQty,
                   CONVERT(DECIMAL(18, 4), q.PackQty - q.LoadedQty) AS CkdDiffQty,
                   CASE
                       WHEN ISNULL(o.IsManualFinish, 0) = 1 THEN N'已完成'
                       ELSE N'未完成'
                   END AS CkdFinish
            FROM #Qty AS q
            INNER JOIN dbo.KDOrderInfo AS o ON o.KDOrderInfoId = q.KDOrderInfoId
            WHERE NOT EXISTS (
                    SELECT 1
                    FROM dbo.KDOrderLoadedItem AS t
                    WHERE t.KDOrderInfoId = q.KDOrderInfoId
                )
              AND (
                    ISNULL(@I_PKId, '') = ''
                    OR q.KDOrderInfoId = @I_PKId
                )
        ) AS d
        ORDER BY d.OrderName, d.CkdContainer;

        SET @I_ReturnMessage = N'ServerMessage:获取数据成功';
        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog (
            ProcName, IssueType, StepCode, Message,
            ErrNumber, ErrLine, ErrMessage, OrBitUserId, CreateDate
        )
        VALUES (
            N'KDOrderLoadDiffTreeView', N'SQL_EXCEPTION', N'CATCH',
            N'配载差异列表异常',
            @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId, GETDATE()
        );

        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END
GO
