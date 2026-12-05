-- ============================================================
-- 需求5：工装准备情况核对（静态事务对象 ToolingPrepCheck）—— 回滚脚本
-- 只删本功能自己新增的行；共用文案（FileUrl / SelectFile / LineCount 等）不动
-- ============================================================

DECLARE @ObjId CHAR(12);

SELECT @ObjId = MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = N'ToolingPrepCheck';

IF ISNULL(@ObjId, '') = ''
BEGIN
    PRINT N'>> 事务对象 ToolingPrepCheck 不存在，无需回滚';
END
ELSE
BEGIN
    /* 方法行 */
    DELETE FROM dbo.MESTxnObjectMethod
    WHERE MESTxnObjectId = @ObjId
      AND MESTxnObjectMethodName IN (N'ToolingSelectFile', N'ImportPlan', N'CheckOnly');

    /* 参数行 */
    DELETE FROM dbo.MESTxnObjectParameter
    WHERE MESTxnObjectId = @ObjId
      AND TxnParameterName IN (N'ToolingFileUrl', N'ToolingPlanDate', N'ToolingLineCount', N'XmlData',
                               N'ToolingPrepGrid', N'ToolingDiffGrid');

    /* 本功能专属文案（共用文案不删） */
    DELETE FROM dbo.SysText
    WHERE TextOwner = N'[Public Text]'
      AND TextModule IN (N'ToolingPrepCheck', N'ToolingPlanDate', N'ToolingPrepGrid', N'ToolingDiffGrid',
                         N'ImportPlan', N'CheckOnly', N'ToolingSelectFile');

    /* 对象体 */
    DELETE FROM dbo.MESTxnObject
    WHERE MESTxnObjectId = @ObjId;

    /* 插件行 + 参数映射 */
    DELETE FROM dbo.SysPlugIn WHERE PluginCommand = N'TPCK';
    DELETE FROM dbo.SysParameter WHERE ParameterName = N'[MESTXN:ToolingPrepCheck][N]';

    PRINT N'>> 回滚完成：ToolingPrepCheck 的参数行/方法行/对象体/插件行/参数映射已删除';
END
GO

-- ⚠️ 刻意保留的列名文案（可能被其它界面共用，删了会影响别人）：
--    RowType / ToolTypeId / ToolTypeName / ToolGroupName / ModelName / ProductId /
--    WorkcenterName / PlanModelCnt / NeedQty / AvailableQty / ShortageQty / IsSatisfied / IssueDesc
