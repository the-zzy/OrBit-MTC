-- =============================================
-- Description:	SMT 套料检查 —— 在 QUMR「上料记录查询」的「套料/物料核对记录查询」页签加 1 个按钮
-- Remark:		客户口径（2026-12-03）：这个需求归 QUMR，**只新增一个按钮**，不另开一堆按钮。
--              按钮名沿用客户端手工加的那个「新套料记录管控查询」。
--              目标定位：元对象 MetadataName='MOLotOnRecordQuery'（QUMR 插件 SPI100000182）
--                         页签组 FieldGroupName='Query_NestingRecord Group'（界面中文「套料/物料核对记录查询」）
--              条件复用该页签已有的 DateFrom / DateTo / MOName，不新增条件字段。
--              取数过程 = 薄包装 Query_SMTKittingAuditDoMethod（内部转调 PDA_SMTKittingLogQueryDoMethod）。
--              幂等：按方法名判断存在与否；占位符由 config/gen_config.py 按目标库实时计算。
-- =============================================

DECLARE @MtdId CHAR(12) = '';
DECLARE @GrpId CHAR(12) = '';

SET @MtdId = '';
SELECT TOP 1 @MtdId = m.MetadataId
FROM dbo.SysMetadata m WITH (NOLOCK)
WHERE m.MetadataName = 'MOLotOnRecordQuery';
IF ISNULL(@MtdId, '') = ''
BEGIN
    RAISERROR(N'找不到元对象 MOLotOnRecordQuery（QUMR 插件「上料记录查询」）', 16, 1);
    RETURN;
END;

SET @GrpId = '';
SELECT TOP 1 @GrpId = g.MetadataFieldGroupId
FROM dbo.SysMetadataFieldGroup g WITH (NOLOCK)
WHERE g.MetadataId = @MtdId
AND   g.FieldGroupName = 'Query_NestingRecord Group';
IF ISNULL(@GrpId, '') = ''
BEGIN
    RAISERROR(N'找不到页签组 Query_NestingRecord Group（套料/物料核对记录查询）', 16, 1);
    RETURN;
END;

------------------------------------------------------------
-- 按钮：新套料记录管控查询
------------------------------------------------------------
IF NOT EXISTS ( SELECT 1 FROM dbo.SysMetadataMethod m WITH (NOLOCK)
                WHERE m.MetadataFieldGroupId = @GrpId
                AND   m.MethodName = N'新套料记录管控查询' )
BEGIN
    INSERT INTO dbo.SysMetadataMethod
        (MetadataMethodId, MetadataFieldGroupId, MethodSequence, MethodName, SQLDoMethod,
         MainViewParameter, IsAcceptMainViewAsParameter, IsAutoRunQuery, IsBeforeRunningConfirm,
         PromptMessage, IsRefreshTreeView, IsRunSubQuery, SubQuerySQLMethod, SubQueryParameter,
         QuerySummaryField, QueryMargedField, IsShowRowIndex, IsPrintMethod, IsPreview,
         IsShowDataSetWindow, AccessCode, DialogParameter, UDialogParameter, Protected, CreateDate)
    VALUES
        ('SMM10000037B', @GrpId, '04', N'新套料记录管控查询', 'Query_SMTKittingAuditDoMethod',
         'DateFrom,DateTo,MOName', 1, 0, 0,
         '', 0, 0, '', '',
         '', '', 0, 0, 1,
         0, '', '', '', 0, GETDATE());
END;

------------------------------------------------------------
-- 文案（按钮文字走 SysText.Text2）
------------------------------------------------------------
IF NOT EXISTS ( SELECT 1 FROM dbo.SysText t WITH (NOLOCK)
                WHERE t.TextOwner = '[Public Text]' AND t.TextModule = N'新套料记录管控查询' )
BEGIN
    INSERT INTO dbo.SysText
        (SysTextId, TextOwner, TextModule, Text1, Text2, Text3, CreateDate, Protected)
    VALUES
        ('STX10000D9OI', '[Public Text]', N'新套料记录管控查询',
         N'SMT Kitting Control Query', N'新套料记录管控查询', N'新套料記錄管控查詢', GETDATE(), 0);
END;

------------------------------------------------------------
-- 装完自查
------------------------------------------------------------
SELECT  g.FieldGroupName, mm.MethodSequence, mm.MethodName, mm.SQLDoMethod, mm.MainViewParameter
FROM   dbo.SysMetadataMethod mm WITH (NOLOCK)
JOIN   dbo.SysMetadataFieldGroup g ON RTRIM(g.MetadataFieldGroupId) = RTRIM(mm.MetadataFieldGroupId)
WHERE  RTRIM(mm.MetadataFieldGroupId) = RTRIM(@GrpId)
ORDER BY mm.MethodSequence;
