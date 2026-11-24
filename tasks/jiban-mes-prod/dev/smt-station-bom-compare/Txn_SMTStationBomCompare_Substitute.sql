-- =============================================
-- Author:      <Agent>
-- Create date: <2026-11-23>
-- Description: SMT料站表BOM对比 · 新网格「替代料使用情况」
--              工单内同一归一化键（剥开头连续字母）下原始料号 >= 2 的行
--              业务口径：不判断 DeleteFlag（2026-11-23 master 定）
-- 绑定方法：GridSubstitute / GridSubstituteClear（隐藏方法，客户端脚本触发）
-- 输出列：POSNR / MaterialCode / SubNeedQty / SubBomQty / SubIssuedQty
-- =============================================
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

IF OBJECT_ID(N'dbo.Txn_SMTStationBomCompare_Substitute', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.Txn_SMTStationBomCompare_Substitute AS BEGIN SET NOCOUNT ON; SELECT CAST(NULL AS NVARCHAR(20)) AS POSNR; END');
GO

ALTER PROCEDURE [dbo].[Txn_SMTStationBomCompare_Substitute]
    -- ========== 标准接口参数（固定，不可修改） ==========
    @I_Sender             NVARCHAR(200) = '',
    @I_ReturnMessage      NVARCHAR(MAX) = '' OUTPUT,
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT,
    @I_LanguageId         CHAR(1) = '1',
    @I_PlugInCommand      VARCHAR(5) = '',
    @I_OrBitUserId        CHAR(12) = '',
    @I_OrBitUserName      NVARCHAR(100) = '',
    @I_ResourceId         CHAR(12) = '',
    @I_ResourceName       NVARCHAR(100) = '',
    @I_PKId               CHAR(12) = '',
    @I_SourcePKId         CHAR(12) = '',
    @I_ParentPKId         CHAR(12) = '',
    @I_Parameter          NVARCHAR(100) = '',

    -- ========== 业务参数 ==========
    @MOName               NVARCHAR(50) = ''    -- 工单号（10 位 / 12 位均可）
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = '';
        SET @I_ExceptionFieldName = '';

        DECLARE @vMONameIn NVARCHAR(50) = LTRIM(RTRIM(ISNULL(@MOName, N'')));
        DECLARE @vMOKey2   NVARCHAR(50) = N'';

        -- ========== 清空按钮：回一行空值，不查任何数据 ==========
        -- 平台经 @I_Sender 传入被调方法名；GridSubstituteClear 命中 => 清网格
        IF UPPER(ISNULL(@I_Sender, N'')) LIKE N'%CLEAR%'
        BEGIN
            SELECT CAST(N'' AS NVARCHAR(10))  AS POSNR,
                   CAST(N'' AS NVARCHAR(100)) AS MaterialCode,
                   CAST(0 AS DECIMAL(18,4))   AS SubNeedQty,
                   CAST(0 AS DECIMAL(18,4))   AS SubBomQty,
                   CAST(0 AS DECIMAL(18,4))   AS SubIssuedQty;

            RETURN 0;
        END;

        -- ========== 未输入工单：回一行空值清网格，不弹错 ==========
        IF @vMONameIn = ''
        BEGIN
            SELECT CAST(N'' AS NVARCHAR(10))  AS POSNR,
                   CAST(N'' AS NVARCHAR(100)) AS MaterialCode,
                   CAST(0 AS DECIMAL(18,4))   AS SubNeedQty,
                   CAST(0 AS DECIMAL(18,4))   AS SubBomQty,
                   CAST(0 AS DECIMAL(18,4))   AS SubIssuedQty;

            RETURN 0;
        END;

        -- ========== 工单号归一化（兼容有/无前导 00） ==========
        IF LEN(@vMONameIn) = 10 AND @vMONameIn NOT LIKE N'%[^0-9]%'
            SET @vMOKey2 = N'00' + @vMONameIn;
        ELSE IF LEN(@vMONameIn) = 12 AND LEFT(@vMONameIn, 2) = N'00'
               AND SUBSTRING(@vMONameIn, 3, 10) NOT LIKE N'%[^0-9]%'
            SET @vMOKey2 = SUBSTRING(@vMONameIn, 3, 10);

        -- ========== 替代料：同归一化键、原始料号 >= 2 ==========
        ;WITH d AS (
            SELECT p.prdname AS RawCode,
                   CONVERT(NVARCHAR(10), mi.POSNR) AS POSNR,
                   CAST(ISNULL(mi.ItemQtyRequired, 0) AS DECIMAL(18,4)) AS NeedQty,
                   CAST(ISNULL(mi.BOMQtyRequired, 0) AS DECIMAL(18,4)) AS BOMQty,
                   CAST(ISNULL(mi.ItemQtyIssued, 0) AS DECIMAL(18,4)) AS IssuedQty,
                   CASE WHEN p.prdname LIKE '[A-Z]%' AND PATINDEX('%[0-9]%', p.prdname) > 1
                        THEN SUBSTRING(p.prdname, PATINDEX('%[0-9]%', p.prdname), LEN(p.prdname))
                        ELSE p.prdname END AS MatchKey
            FROM dbo.MOItem mi WITH(NOLOCK)
            INNER JOIN dbo.Product p WITH(NOLOCK) ON p.ProductId = mi.ProductId
            INNER JOIN dbo.MO m WITH(NOLOCK) ON m.MOId = mi.MOId
            WHERE m.MOName IN (@vMONameIn, NULLIF(@vMOKey2, N''))
              AND mi.ProductId <> m.ProductId
              AND ISNULL(mi.ItemQtyRequired, 0) > 0
        ), g AS (
            SELECT MatchKey,
                   COUNT(DISTINCT RawCode) AS RawCnt
            FROM d
            GROUP BY MatchKey
            HAVING COUNT(DISTINCT RawCode) > 1
        )
        SELECT d.POSNR      AS POSNR,
               d.RawCode    AS MaterialCode,
               d.NeedQty    AS SubNeedQty,
               d.BOMQty     AS SubBomQty,
               d.IssuedQty  AS SubIssuedQty
        FROM d
        INNER JOIN g ON g.MatchKey = d.MatchKey
        ORDER BY d.MatchKey, d.RawCode;

        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum  INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg  NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog (
            ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId
        )
        VALUES (
            'Txn_SMTStationBomCompare_Substitute', N'SQL_EXCEPTION', N'CATCH', N'SMT料站表BOM对比·替代料网格异常',
            @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId
        );

        SET @I_ReturnMessage = 'ServerMessage:' + ERROR_MESSAGE();
        SET @I_ExceptionFieldName = '';

        SELECT CAST(NULL AS NVARCHAR(10))  AS POSNR,
               CAST(NULL AS NVARCHAR(100)) AS MaterialCode,
               CAST(NULL AS DECIMAL(18,4)) AS SubNeedQty,
               CAST(NULL AS DECIMAL(18,4)) AS SubBomQty,
               CAST(NULL AS DECIMAL(18,4)) AS SubIssuedQty
        WHERE 1 = 0;

        RETURN -1;
    END CATCH
END;
GO
