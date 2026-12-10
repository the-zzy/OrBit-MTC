
CREATE PROCEDURE [dbo].[ToolingPrepCheckDoMethod]
    @I_Sender            NVARCHAR(200) = '',   -- 客户端执行按钮（= 被点的方法名）
    @I_ReturnMessage      NVARCHAR(MAX) = '' OUTPUT,
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT,
    @I_LanguageId         CHAR(1) = '1',
    @I_PlugInCommand      VARCHAR(5) = '',
    @I_OrBitUserId        CHAR(12) = '',
    @I_OrBitUserName      NVARCHAR(100) = '',
    @I_ResourceId         CHAR(12) = '',
    @I_ResourceName       NVARCHAR(100) = '',
    @I_PKid               CHAR(12) = '',
    @I_SourcePKId         CHAR(12) = '',
    @I_ParentPKId         CHAR(12) = '',
    @I_Parameter          NVARCHAR(100) = '',
    @PlanDate             NVARCHAR(20) = '',   -- 业务参数：空 = 按天汇总；有值 = 该天明细
    @From                 DATE          = NULL, -- 汇总窗口起始日（含）；空 = 不限
    @Days                 INT           = 7     -- 汇总窗口天数（含起始日）
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = N'';
        SET @I_ExceptionFieldName = N'';

        /* ⚠️ TRY_CONVERT(DATE, N'') 返回 1900-01-01 而不是 NULL（2026-12-04 实测），
           必须显式判空，否则空日期会走进明细分支。 */
        DECLARE @d DATE = NULL;
        IF LTRIM(ISNULL(@PlanDate, N'')) <> N''
        BEGIN
            SET @d = TRY_CONVERT(DATE, @PlanDate);
            IF @d IS NULL
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:计划日期格式不对，应为 yyyy-MM-dd';
                RETURN -1;
            END
        END

        /* ---------- 1. 需求明细：日期 × 品号 × 线体 × 工装类型 ---------- */
        DECLARE @Need TABLE
        (
            PlanDate DATE NOT NULL,
            ProductId CHAR(12) NOT NULL,
            ModelName NVARCHAR(50) NOT NULL,
            WorkcenterName NVARCHAR(50) NOT NULL,
            ToolTypeId VARCHAR(12) NOT NULL,
            ToolGroupId VARCHAR(12) NOT NULL,
            NeedQty INT NOT NULL,
            PRIMARY KEY (PlanDate, ProductId, WorkcenterName, ToolTypeId)
        );

        INSERT INTO @Need (PlanDate, ProductId, ModelName, WorkcenterName, ToolTypeId, ToolGroupId, NeedQty)
        SELECT d.PlanDate,
               d.ProductId,
               MAX(ISNULL(NULLIF(d.ModelName, N''), ISNULL(p.prdname, N''))),
               ISNULL(d.WorkcenterName, N''),
               gi.ToolTypeid,
               gi.ToolGroupId,
               ISNULL(gi.NeedQty, 0)
        FROM dbo.DIPPlan d WITH(NOLOCK)
        INNER JOIN dbo.Product p WITH(NOLOCK)
                ON p.ProductId = d.ProductId
        INNER JOIN dbo.ToolGroupItem gi WITH(NOLOCK)
                ON gi.ToolGroupId = p.ToolGroupid
        WHERE d.IsCancel = 0
          AND LTRIM(ISNULL(d.ProductId, N'')) <> N''
          AND LTRIM(ISNULL(gi.ToolTypeid, N'')) <> N''
          AND (@d IS NULL OR d.PlanDate = @d)
          AND (@From IS NULL OR (d.PlanDate >= @From AND d.PlanDate < DATEADD(DAY, @Days, @From)))
        GROUP BY d.PlanDate, d.ProductId, d.WorkcenterName, gi.ToolTypeid, gi.ToolGroupId, gi.NeedQty;

        /* ---------- 2. 现有可用：按工具类型全厂池化 ---------- */
        DECLARE @Avail TABLE
        (
            ToolTypeId VARCHAR(12) NOT NULL PRIMARY KEY,
            AvailableQty DECIMAL(18,2) NOT NULL
        );

        INSERT INTO @Avail (ToolTypeId, AvailableQty)
        SELECT CONVERT(VARCHAR(12), t.ToolTypeId), SUM(ISNULL(t.qty, 1))
        FROM dbo.ToolManage t WITH(NOLOCK)
        WHERE t.ToolStatus = '1'
          AND LTRIM(ISNULL(t.ToolTypeId, N'')) <> N''
          AND ISNULL(t.DeleteFlag, N'') <> '1'
        GROUP BY CONVERT(VARCHAR(12), t.ToolTypeId);

        /* ---------- 3. 按 (日期,工装类型) 汇总并与可用比 ---------- */
        DECLARE @TypeStatus TABLE
        (
            PlanDate DATE NOT NULL,
            ToolTypeId VARCHAR(12) NOT NULL,
            ToolTypeName NVARCHAR(50) NOT NULL,
            NeedQty INT NOT NULL,
            AvailableQty DECIMAL(18,2) NOT NULL,
            ShortageQty INT NOT NULL,
            IsSatisfied NVARCHAR(10) NOT NULL,
            PRIMARY KEY (PlanDate, ToolTypeId)
        );

        INSERT INTO @TypeStatus (PlanDate, ToolTypeId, ToolTypeName, NeedQty, AvailableQty, ShortageQty, IsSatisfied)
        SELECT n.PlanDate,
               n.ToolTypeId,
               ISNULL(uc.UserCodeName, N''),
               SUM(n.NeedQty),
               ISNULL(a.AvailableQty, 0),
               SUM(n.NeedQty) - CAST(ISNULL(a.AvailableQty, 0) AS INT),
               CASE WHEN SUM(n.NeedQty) - CAST(ISNULL(a.AvailableQty, 0) AS INT) > 0 THEN N'不满足' ELSE N'满足' END
        FROM @Need n
        LEFT JOIN @Avail a ON a.ToolTypeId = n.ToolTypeId
        LEFT JOIN dbo.UserCode uc WITH(NOLOCK) ON uc.UserCodeId = n.ToolTypeId
        GROUP BY n.PlanDate, n.ToolTypeId, uc.UserCodeName, a.AvailableQty;

        /* ---------- 4. 输出：按 @PlanDate 有无决定汇总 / 明细 ---------- */
        IF @d IS NULL
        BEGIN
            /* 主网格：一天一行 */
            SELECT
                t.PlanDate AS ToolingPlanDate,
                CAST((SELECT COUNT(*) FROM (SELECT DISTINCT n2.ProductId, n2.WorkcenterName
                                           FROM @Need n2 WHERE n2.PlanDate = t.PlanDate) z) AS INT) AS PairCnt,
                CAST(COUNT(*) AS INT) AS ToolTypeCnt,
                SUM(t.NeedQty) AS NeedQty,
                SUM(CASE WHEN t.ShortageQty > 0 THEN t.ShortageQty ELSE 0 END) AS ShortageQty,
                CASE WHEN SUM(CASE WHEN t.ShortageQty > 0 THEN 1 ELSE 0 END) = 0 THEN N'满足' ELSE N'不满足' END AS IsSatisfied,
                ISNULL(STUFF((SELECT N'、' + t2.ToolTypeName + N'缺' + CAST(t2.ShortageQty AS NVARCHAR(20)) + N'套'
                              FROM @TypeStatus t2
                              WHERE t2.PlanDate = t.PlanDate AND t2.ShortageQty > 0
                              FOR XML PATH('')), 1, 1, N''), N'') AS IssueDesc
            FROM @TypeStatus t
            GROUP BY t.PlanDate
            ORDER BY t.PlanDate;
        END
        ELSE
        BEGIN
            /* 副网格：该天的 品号 × 线体 × 工装类型 明细 */
            SELECT
                n.PlanDate AS ToolingPlanDate,
                n.ModelName AS ToolingModelName,
                n.WorkcenterName,
                ISNULL(uc.UserCodeName, N'') AS ToolTypeName,
                ISNULL(g.GroupName, N'') AS ToolGroupName,
                n.NeedQty,
                CAST(ISNULL(a.AvailableQty, 0) AS DECIMAL(18,2)) AS AvailableQty,
                CAST(CASE WHEN ts.ShortageQty > 0 THEN ts.ShortageQty ELSE 0 END AS INT) AS ShortageQty,
                ts.IsSatisfied,
                N'' AS IssueDesc
            FROM @Need n
            LEFT JOIN @Avail a ON a.ToolTypeId = n.ToolTypeId
            LEFT JOIN dbo.UserCode uc WITH(NOLOCK) ON uc.UserCodeId = n.ToolTypeId
            LEFT JOIN (SELECT DISTINCT ToolGroupId, GroupName FROM dbo.ToolGroup WITH(NOLOCK)) g
                   ON g.ToolGroupId = n.ToolGroupId
            INNER JOIN @TypeStatus ts
                    ON ts.PlanDate = n.PlanDate AND ts.ToolTypeId = n.ToolTypeId
            ORDER BY n.PlanDate, n.WorkcenterName, n.ModelName, n.ToolTypeId;

            /* 当天有计划但没挂工具类别组的品号 */
            SELECT
                d.PlanDate AS ToolingPlanDate,
                MAX(ISNULL(NULLIF(d.ModelName, N''), ISNULL(p.prdname, N''))) AS ToolingModelName,
                ISNULL(d.WorkcenterName, N'') AS WorkcenterName,
                N'' AS ToolTypeName,
                N'' AS ToolGroupName,
                CAST(0 AS INT) AS NeedQty,
                CAST(0 AS DECIMAL(18,2)) AS AvailableQty,
                CAST(0 AS INT) AS ShortageQty,
                N'' AS IsSatisfied,
                N'未挂工具类别组' AS IssueDesc
            FROM dbo.DIPPlan d WITH(NOLOCK)
            INNER JOIN dbo.Product p WITH(NOLOCK) ON p.ProductId = d.ProductId
            WHERE d.IsCancel = 0
              AND d.PlanDate = @d
              AND LTRIM(ISNULL(d.ProductId, N'')) <> N''
              AND LTRIM(ISNULL(p.ToolGroupid, N'')) = N''
            GROUP BY d.PlanDate, d.WorkcenterName, d.ProductId;
        END

        SET @I_ReturnMessage = N'ServerMessage:核对完成'
                             + CASE WHEN @d IS NOT NULL THEN N'，计划日期 ' + CONVERT(NVARCHAR(10), @d, 23)
                                    WHEN @From IS NOT NULL THEN N'（' + CONVERT(NVARCHAR(10), @From, 23) + N' 起 ' + CAST(@Days AS NVARCHAR(10)) + N' 天）'
                                    ELSE N'（全部日期）' END
                             + N'，需求组合 '
                             + CAST((SELECT COUNT(DISTINCT CONVERT(NVARCHAR(30), PlanDate) + N'|' + ProductId + N'|' + WorkcenterName) FROM @Need) AS NVARCHAR(20))
                             + N' 个，工装类型 '
                             + CAST((SELECT COUNT(DISTINCT ToolTypeId) FROM @Need) AS NVARCHAR(20))
                             + N' 类';

        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog
        (
            ProcName, IssueType, StepCode, Message,
            ErrNumber, ErrLine, ErrMessage, OrBitUserId
        )
        VALUES
        (
            N'ToolingPrepCheckDoMethod', N'SQL_EXCEPTION', N'CATCH',
            N'工装准备情况核对异常', @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId
        );

        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;
