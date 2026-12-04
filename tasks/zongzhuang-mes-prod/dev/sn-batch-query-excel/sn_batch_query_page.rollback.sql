/* ============================================================
 * 需求3：SN 批量查询 MES 并回填 Excel —— 页面件回退脚本
 * 库：总装 MES 正式（OrBitXIZC @ 172.16.8.31）
 *
 * 只删本功能自己新增/改动的行：
 *   MESTxnObjectMethod（4 个方法）→ MESTxnObjectParameter（5 个参数）
 *   → MESTxnObject（对象体）→ SysPlugIn（插件行）→ SysParameter（参数映射）
 *   → SysText（本次新增的文案）
 * 不动任何既有对象与既有翻译。
 * ============================================================ */

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @ObjId CHAR(12);
DECLARE @ParameterName NVARCHAR(200) = N'[MESTXN:SnBatchQuery][N]';

SELECT @ObjId = MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = N'SnBatchQuery';

PRINT N'>> 回退对象：SnBatchQuery（' + ISNULL(@ObjId, N'<未找到>') + N'）';

/* ---------- 1. 方法 ---------- */
IF @ObjId IS NOT NULL
BEGIN
    DELETE FROM dbo.MESTxnObjectMethod
    WHERE MESTxnObjectId = @ObjId
      AND MESTxnObjectMethodName IN (N'SnBatchSelectExcel', N'SnBatchRunQuery', N'SnBatchExportExcel', N'SnBatchClearQuery');
    PRINT N'>> 已删方法行';
END;

/* ---------- 2. 参数与网格 ---------- */
IF @ObjId IS NOT NULL
BEGIN
    DELETE FROM dbo.MESTxnObjectParameter
    WHERE MESTxnObjectId = @ObjId
      AND TxnParameterName IN (N'SnBatchExcelPath', N'SnBatchSnList', N'SnBatchSiteFilter',
                                N'SnBatchResultList', N'SnBatchColIndex',
                                N'SnBatchChkSZ', N'SnBatchChkMX', N'SnBatchChkVN',
                                N'SnBatchSnChunk', N'SnBatchRunToken', N'SnBatchProgress');
    PRINT N'>> 已删参数/网格行';
END;

/* ---------- 3. 对象体 ---------- */
IF @ObjId IS NOT NULL
BEGIN
    DELETE FROM dbo.MESTxnObject WHERE MESTxnObjectId = @ObjId;
    PRINT N'>> 已删对象体';
END;

/* ---------- 4. 插件行 ---------- */
DELETE FROM dbo.SysPlugIn WHERE PluginParameter = @ParameterName;
PRINT N'>> 已删插件行';

/* ---------- 5. 参数映射 ---------- */
DELETE FROM dbo.SysParameter WHERE ParameterName = @ParameterName;
PRINT N'>> 已删 SysParameter 映射';

/* 站点清单参数（本次新增） */
DELETE FROM dbo.SysParameter WHERE ParameterName = N'[SN Batch Query Sites]';
PRINT N'>> 已删 SysParameter 站点清单';

/* 批次大小参数（本次新增） */
DELETE FROM dbo.SysParameter WHERE ParameterName = N'[SN Batch Query Batch Size]';
PRINT N'>> 已删 SysParameter 批次大小';

/* ---------- 6. SysText（只删本次新增的） ---------- */
DELETE FROM dbo.SysText
WHERE TextOwner = N'[Public Text]'
  AND TextModule IN (N'SnBatchQuery', N'SnBatchExcelPath', N'SnBatchSnList', N'SnBatchSiteFilter',
                     N'SnBatchResultList', N'SnBatchColIndex',
                     N'SnBatchSelectExcel', N'SnBatchRunQuery', N'SnBatchExportExcel', N'SnBatchClearQuery',
                     N'SnBatchSN', N'SnBatchOrderNo', N'SnBatchOrderQty', N'SnBatchLine',
                     N'SnBatchTime', N'SnBatchSite', N'SnBatchStatus');
PRINT N'>> 已删本次新增的 SysText 文案';

/* ---------- 7. 存储过程（本次新建的） ---------- */
IF OBJECT_ID(N'dbo.SnBatchQueryDoMethod', N'P') IS NOT NULL
BEGIN
    DROP PROCEDURE dbo.SnBatchQueryDoMethod;
    PRINT N'>> 已删过程 SnBatchQueryDoMethod';
END;

IF OBJECT_ID(N'dbo.SnBatchQuery_SiteList', N'P') IS NOT NULL
BEGIN
    DROP PROCEDURE dbo.SnBatchQuery_SiteList;
    PRINT N'>> 已删过程 SnBatchQuery_SiteList';
END;

PRINT N'>> 回退完成';
