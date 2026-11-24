-- =============================================
-- 回退：SMT料站表BOM对比 · 移除「替代料使用情况」网格
-- 只撤页面件；存储过程按需另行 DROP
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

DELETE FROM dbo.MESTxnObjectMethod
WHERE MESTxnObjectId = @ObjId
  AND MESTxnObjectMethodName IN (N'GridSubstitute', N'GridSubstituteClear');

DELETE FROM dbo.MESTxnObjectParameter
WHERE MESTxnObjectId = @ObjId
  AND TxnParameterName = N'SubstituteList';

DELETE FROM dbo.SysText
WHERE TextOwner = N'[Public Text]'
  AND TextModule IN (N'SubstituteList', N'SubNeedQty', N'SubBomQty', N'SubIssuedQty');

PRINT N'>> 已移除 SubstituteList 网格、两个隐藏方法与 4 条翻译';
