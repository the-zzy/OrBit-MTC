-- 需求5：套模、工装数量自动补充及申请
-- 过程：ToolingPrepCheckDoMethod —— 核对某一天 DIP 计划的工装准备情况
-- 目标库：基板 MES 正式 jiban-mes-prod
-- 调用方：静态事务对象 ToolingPrepCheck 的「导入Excel」按钮（客户端拼 EXEC 串执行）
--
-- 口径（2026-12-03 用户确认）：
--   需求套数(工具类型) = Σ over 当天计划的(品号 × 线体)组合 [ 该品号挂的工具类别组 → 组内该类型的 NeedQty ]
--     组内 NeedQty 语义 = 「一个产品用这套组合时，这类工装需要几套」
--   现有可用(工具类型) = SUM(ToolManage.qty) WHERE ToolStatus='1'，按 ToolTypeId 汇总（全厂池化，台账不按线体细分）
--   缺口 = 需求 − 可用
--
-- 输出：单个结果集，RowType 区分三类行，客户端据此拆到两个网格
--   'SUM'    按工具类型汇总（是否满足、差多少）
--   'DETAIL' 品号级明细（差在哪个品号）
--   'MISS'   当天有计划但没挂工具类别组的品号
--
-- 前置：ToolGroupItem 表已加 NeedQty 列（改动 1，见 change-plan.md）

IF OBJECT_ID(N'dbo.ToolingPrepCheckDoMethod', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.ToolingPrepCheckDoMethod AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[ToolingPrepCheckDoMethod]
    @I_ReturnMessage NVARCHAR(MAX) = N'' OUTPUT,
    @I_OrBitUserId    NVARCHAR(12)  = N'',
    @I_ResourceId     NVARCHAR(12)  = N'',
    @PlanDate         DATE          = NULL
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = N'';

        IF @PlanDate IS NULL
            SET @PlanDate = CONVERT(date, GETDATE());

        /* ---------- 1. 当天计划的 (品号 × 线体) 组合 ---------- */
        DECLARE @PlanPairs TABLE
        (
            ProductId CHAR(12) NOT NULL,
            ModelName NVARCHAR(50) NOT NULL,
            WorkcenterName NVARCHAR(50) NOT NULL
        );

        INSERT INTO @PlanPairs (ProductId, ModelName, WorkcenterName)
        SELECT d.ProductId,
               MAX(ISNULL(NULLIF(d.ModelName, N''), ISNULL(p.prdname, N''))),
               ISNULL(d.WorkcenterName, N'')
        FROM dbo.DIPPlan d WITH(NOLOCK)
        LEFT JOIN dbo.Product p WITH(NOLOCK)
               ON p.ProductId = d.ProductId
        WHERE d.PlanDate = @PlanDate
          AND d.IsCancel = 0
          AND LTRIM(ISNULL(d.ProductId, N'')) <> N''
        GROUP BY d.ProductId, d.WorkcenterName;

        /* 当天涉及的去重品号（用于「未挂组合」判定） */
        DECLARE @PlanModels TABLE
        (
            ProductId CHAR(12) NOT NULL PRIMARY KEY,
            ModelName NVARCHAR(50) NOT NULL
        );

        INSERT INTO @PlanModels (ProductId, ModelName)
        SELECT ProductId, MAX(ModelName)
        FROM @PlanPairs
        GROUP BY ProductId;

        /* ---------- 2. 需求：品号 → 工具类别组 → 组内各类型数量 ---------- */
        DECLARE @Need TABLE
        (
            ToolTypeId VARCHAR(12) NOT NULL,
            ToolGroupId VARCHAR(12) NOT NULL,
            ProductId CHAR(12) NOT NULL,
            ModelName NVARCHAR(50) NOT NULL,
            WorkcenterName NVARCHAR(50) NOT NULL,
            NeedQty INT NOT NULL
        );

        INSERT INTO @Need (ToolTypeId, ToolGroupId, ProductId, ModelName, WorkcenterName, NeedQty)
        SELECT gi.ToolTypeid,
               gi.ToolGroupId,
               pp.ProductId,
               pp.ModelName,
               pp.WorkcenterName,
               ISNULL(gi.NeedQty, 0)
        FROM @PlanPairs pp
        INNER JOIN dbo.Product p WITH(NOLOCK)
                ON p.ProductId = pp.ProductId
        INNER JOIN dbo.ToolGroupItem gi WITH(NOLOCK)
                ON gi.ToolGroupId = p.ToolGroupid
        WHERE LTRIM(ISNULL(p.ToolGroupid, N'')) <> N''
          AND LTRIM(ISNULL(gi.ToolTypeid, N'')) <> N'';

        /* ---------- 3. 现有可用：按工具类型聚合（全厂池化） ----------
           ToolManage.ToolTypeId 是 char(12)，ToolGroupItem.ToolTypeid 是 varchar(12)，
           统一 CAST 成 varchar(12) 再 join，避免两边类型不一致 */
        DECLARE @Avail TABLE
        (
            ToolTypeId VARCHAR(12) NOT NULL PRIMARY KEY,
            AvailableQty DECIMAL(18,2) NOT NULL,
            ToolCount INT NOT NULL
        );

        INSERT INTO @Avail (ToolTypeId, AvailableQty, ToolCount)
        SELECT CONVERT(VARCHAR(12), t.ToolTypeId),
               SUM(ISNULL(t.qty, 1)),
               COUNT(*)
        FROM dbo.ToolManage t WITH(NOLOCK)
        WHERE t.ToolStatus = '1'
          AND LTRIM(ISNULL(t.ToolTypeId, N'')) <> N''
          AND ISNULL(t.DeleteFlag, N'') <> '1'
        GROUP BY CONVERT(VARCHAR(12), t.ToolTypeId);

        /* ---------- 单结果集：SUM + DETAIL + MISS ---------- */
        SELECT
            RowType,
            ToolTypeId,
            ToolTypeName,
            ToolGroupName,
            ModelName,
            ProductId,
            WorkcenterName,
            PlanModelCnt,
            NeedQty,
            AvailableQty,
            ShortageQty,
            IsSatisfied,
            IssueDesc
        FROM
        (
            /* 按工具类型汇总
               ⚠️ 需求必须**跨组合合并**后再与该类型的可用总量比。
                  同一工具类型可能出现在多个组合里（如套模在夹具1/2/5组都有），
                  若按「类型×组合」拆行，每行都拿全类型可用数去比，会低估需求。
                  组合维度在 DETAIL 行里体现。 */
            SELECT
                N'SUM' AS RowType,
                n.ToolTypeId,
                ISNULL(uc.UserCodeName, N'')      AS ToolTypeName,
                N''                                AS ToolGroupName,
                N''                                AS ModelName,
                N''                                AS ProductId,
                N''                                AS WorkcenterName,
                COUNT(DISTINCT n.ProductId)       AS PlanModelCnt,
                SUM(n.NeedQty)                    AS NeedQty,
                CAST(ISNULL(a.AvailableQty, 0) AS DECIMAL(18,2)) AS AvailableQty,
                CAST(SUM(n.NeedQty) - ISNULL(a.AvailableQty, 0) AS DECIMAL(18,2)) AS ShortageQty,
                CASE WHEN SUM(n.NeedQty) - ISNULL(a.AvailableQty, 0) > 0
                     THEN N'不满足' ELSE N'满足' END AS IsSatisfied,
                N''                                AS IssueDesc
            FROM @Need n
            LEFT JOIN @Avail a ON a.ToolTypeId = n.ToolTypeId
            LEFT JOIN dbo.UserCode uc WITH(NOLOCK) ON uc.UserCodeId = n.ToolTypeId
            GROUP BY n.ToolTypeId, uc.UserCodeName, a.AvailableQty

            UNION ALL

            /* 品号级明细：IsSatisfied 是该工具类型整体的判定 */
            SELECT
                N'DETAIL' AS RowType,
                n.ToolTypeId,
                ISNULL(uc.UserCodeName, N'')      AS ToolTypeName,
                ISNULL(g.GroupName, N'')          AS ToolGroupName,
                n.ModelName,
                n.ProductId,
                n.WorkcenterName,
                CAST(1 AS INT)                    AS PlanModelCnt,
                CAST(n.NeedQty AS INT)            AS NeedQty,
                CAST(ISNULL(a.AvailableQty, 0) AS DECIMAL(18,2)) AS AvailableQty,
                CAST(NULL AS DECIMAL(18,2))       AS ShortageQty,
                CASE WHEN SUM(n.NeedQty) OVER (PARTITION BY n.ToolTypeId) > ISNULL(a.AvailableQty, 0)
                     THEN N'不满足' ELSE N'满足' END AS IsSatisfied,
                N''                                AS IssueDesc
            FROM @Need n
            LEFT JOIN @Avail a ON a.ToolTypeId = n.ToolTypeId
            LEFT JOIN dbo.UserCode uc WITH(NOLOCK) ON uc.UserCodeId = n.ToolTypeId
            LEFT JOIN (SELECT DISTINCT ToolGroupId, GroupName FROM dbo.ToolGroup WITH(NOLOCK)) g
                   ON g.ToolGroupId = n.ToolGroupId

            UNION ALL

            /* 当天有计划但没挂工具类别组的品号 */
            SELECT
                N'MISS'   AS RowType,
                N''       AS ToolTypeId,
                N''       AS ToolTypeName,
                N''       AS ToolGroupName,
                pm.ModelName,
                pm.ProductId,
                N''       AS WorkcenterName,
                CAST(0 AS INT)                    AS PlanModelCnt,
                CAST(0 AS INT)                    AS NeedQty,
                CAST(0 AS DECIMAL(18,2))          AS AvailableQty,
                CAST(0 AS DECIMAL(18,2))          AS ShortageQty,
                N''                                AS IsSatisfied,
                N'未挂工具类别组'                  AS IssueDesc
            FROM @PlanModels pm
            WHERE NOT EXISTS (
                SELECT 1 FROM @Need n WHERE n.ProductId = pm.ProductId
            )
        ) r
        ORDER BY RowType, ToolTypeId, ModelName, WorkcenterName;

        SET @I_ReturnMessage = N'ServerMessage:核对完成，计划日期 ' + CONVERT(NVARCHAR(10), @PlanDate, 23)
                             + N'，涉及品号 ' + CAST((SELECT COUNT(*) FROM @PlanModels) AS NVARCHAR(20))
                             + N' 个，品号×线体组合 ' + CAST((SELECT COUNT(*) FROM @PlanPairs) AS NVARCHAR(20))
                             + N' 个，工装类型 ' + CAST((SELECT COUNT(DISTINCT ToolTypeId) FROM @Need) AS NVARCHAR(20))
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
GO
