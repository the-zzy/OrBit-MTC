-- =============================================
-- Author:      <Agent>
-- Create date: <2026-11-24>
-- Description: SMT料站表BOM对比 · 补齐 SubstituteList 网格与两个方法的 NULL 列
--              新插入的行只写了部分列，其余列是 NULL；
--              ControlLine 一并补 10（网格必填，同对象其余网格均为 10）；
--              同对象既有网格（SummaryPanel / MOBomDiffList）与既有方法（GridSummary 等）
--              这些列全部为 0 / ''，此处对齐，避免客户端读到 NULL。
-- 幂等：可重复执行。
-- =============================================
SET NOCOUNT ON;

DECLARE @ObjId CHAR(12);

SELECT @ObjId = MESTxnObjectId
FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = N'SMTStationBomCompare';

IF ISNULL(@ObjId, '') = ''
BEGIN
    RAISERROR(N'找不到事务对象 SMTStationBomCompare，未执行', 16, 1);
    RETURN;
END;

-- ========== 1) 网格参数 SubstituteList：补齐 NULL 列 ==========
UPDATE dbo.MESTxnObjectParameter
SET    ControlLine           = 10,
       IsShowTime            = 0,
       IsSaveValueToLocal    = 0,
       IsMustBeUpper         = 0,
       IsValidation          = 0,
       MustValueMoreThan     = 0,
       MustValueLessThan     = 0,
       MustLengthMoreThan    = 0,
       MustLengthLessThan    = 0,
       MustIncludedChar      = N'',
       RegularExpression     = N'',
       AccessCode            = N'',
       DefaultChart          = N'',
       HiddenCondition       = N''
WHERE  MESTxnObjectId = @ObjId
  AND  TxnParameterName = N'SubstituteList';

PRINT N'>> 网格参数 SubstituteList 的 NULL 列已补齐';

-- ========== 2) 方法 GridSubstitute / GridSubstituteClear：补齐 NULL 列 ==========
UPDATE dbo.MESTxnObjectMethod
SET    IsBeforeRunningConfirm = 0,
       IsResetWhenDone        = 0,
       IsAutoRunWhenTabActive = 0,
       IsPlaySound            = 0,
       PromptMessage          = N'',
       AccessCode             = N'',
       LabelFileSP            = N'',
       LabelFileName          = N'',
       IsPreview              = 0,
       IsShowDataSetWindow    = 0
WHERE  MESTxnObjectId = @ObjId
  AND  MESTxnObjectMethodName IN (N'GridSubstitute', N'GridSubstituteClear');

PRINT N'>> 方法 GridSubstitute / GridSubstituteClear 的 NULL 列已补齐';

-- ========== 3) 核对：与既有网格/方法对比，不应再有 NULL ==========
SELECT p.TxnParameterName AS 字段,
       CASE WHEN p.IsValueListUsage IS NULL OR p.ControlLine IS NULL OR p.ValueList IS NULL
                 OR p.LinkToValueListParameter IS NULL OR p.IsReadOnly IS NULL OR p.IsHidden IS NULL
                 OR p.HiddenCondition IS NULL OR p.IsGrid IS NULL OR p.IsShowTime IS NULL
                 OR p.IsSaveValueToLocal IS NULL OR p.IsMustInput IS NULL OR p.IsMustBeUpper IS NULL
                 OR p.IsValidation IS NULL OR p.MustValueMoreThan IS NULL OR p.MustValueLessThan IS NULL
                 OR p.MustLengthMoreThan IS NULL OR p.MustLengthLessThan IS NULL
                 OR p.MustIncludedChar IS NULL OR p.RegularExpression IS NULL
                 OR p.AccessCode IS NULL OR p.UIStyleLabel IS NULL OR p.UIStyleControl IS NULL
                 OR p.DefaultValue IS NULL OR p.DefaultChart IS NULL
            THEN N'仍有NULL' ELSE N'ok' END AS 参数列
FROM   dbo.MESTxnObjectParameter p WITH(NOLOCK)
WHERE  p.MESTxnObjectId = @ObjId
  AND  p.TxnParameterName IN (N'SubstituteList', N'SummaryPanel', N'MOBomDiffList')
ORDER  BY p.TxnParameterName;

SELECT m.MESTxnObjectMethodName AS 方法,
       CASE WHEN m.SQLDoTxn IS NULL OR m.TxnParameter IS NULL OR m.IsHidden IS NULL
                 OR m.RefreshGridParameter IS NULL OR m.IsBeforeRunningConfirm IS NULL
                 OR m.IsResetWhenDone IS NULL OR m.IsAutoRunWhenTabActive IS NULL
                 OR m.IsPlaySound IS NULL OR m.PromptMessage IS NULL OR m.AccessCode IS NULL
                 OR m.LabelFileSP IS NULL OR m.LabelFileName IS NULL OR m.UIStyle IS NULL
                 OR m.IsPreview IS NULL OR m.IsShowDataSetWindow IS NULL OR m.ButtonPicture IS NULL
            THEN N'仍有NULL' ELSE N'ok' END AS 方法列
FROM   dbo.MESTxnObjectMethod m WITH(NOLOCK)
WHERE  m.MESTxnObjectId = @ObjId
  AND  m.MESTxnObjectMethodName IN (N'GridSubstitute', N'GridSubstituteClear', N'GridSummary', N'GridSummaryClear')
ORDER  BY m.MethodSequence;
