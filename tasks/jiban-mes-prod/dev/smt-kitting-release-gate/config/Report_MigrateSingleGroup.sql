-- =============================================
-- Description:	SMT 套料检查报表 —— 3 个页签合并成 1 个页签（2026-12-03 客户口径）
-- Remark:		三个查询用的查询条件其实是同一套，没必要分三个组。
--				合并后：1 个页签「套料核对记录」+ 4 个按钮（核对流水 / 未闭环NG / 按班汇总 / 按班推送），
--				条件统一 6 个（开始日期、结束日期、班次、机台编号、工单号、核对结论），
--				各按钮只取自己过程声明过的参数（MainViewParameter 仍是子集）。
--				幂等：可重复跑。第一次装（还没有旧组）会直接跳过，等模板建新结构。
-- =============================================

DECLARE @MtdId CHAR(12) = '';
DECLARE @GrpId CHAR(12) = '';
DECLARE @Old1 CHAR(12) = '';
DECLARE @Old2 CHAR(12) = '';

SET @MtdId = '';
SELECT TOP 1 @MtdId = m.MetadataId
FROM dbo.SysMetadata m WITH (NOLOCK)
WHERE m.MetadataName = 'SMTKittingAuditReport';
IF ISNULL(@MtdId, '') = ''
BEGIN
    PRINT N'提示：没有报表元对象 SMTKittingAuditReport，跳过合并（首次安装由模板建新结构）';
    RETURN;
END;

-- 保留组：原来是「核对流水」，改名成「套料核对记录」
-- 目标组：合并后叫「套料核对记录」；没合并过时旧名叫「核对流水」
DECLARE @NeedMerge BIT = 0;

SET @GrpId = '';
SELECT TOP 1 @GrpId = g.MetadataFieldGroupId
FROM dbo.SysMetadataFieldGroup g WITH (NOLOCK)
WHERE g.MetadataId = @MtdId AND g.FieldGroupName = N'套料核对记录';
IF ISNULL(@GrpId, '') = ''
BEGIN
    SELECT TOP 1 @GrpId = g.MetadataFieldGroupId
    FROM dbo.SysMetadataFieldGroup g WITH (NOLOCK)
    WHERE g.MetadataId = @MtdId AND g.FieldGroupName = N'核对流水';
    IF ISNULL(@GrpId, '') = ''
    BEGIN
        PRINT N'提示：既没有「套料核对记录」也没有「核对流水」，跳过';
        RETURN;
    END;
    SET @NeedMerge = 1;
END;

SET @Old1 = '';
SELECT TOP 1 @Old1 = g.MetadataFieldGroupId
FROM dbo.SysMetadataFieldGroup g WITH (NOLOCK)
WHERE g.MetadataId = @MtdId AND g.FieldGroupName = N'未闭环NG';

SET @Old2 = '';
SELECT TOP 1 @Old2 = g.MetadataFieldGroupId
FROM dbo.SysMetadataFieldGroup g WITH (NOLOCK)
WHERE g.MetadataId = @MtdId AND g.FieldGroupName = N'按班汇总';

-- 1. 旧组里的按钮先搬到保留组（再删组，否则按钮会被一起删掉）
IF ISNULL(@Old1, '') <> ''
    UPDATE dbo.SysMetadataMethod SET MetadataFieldGroupId = @GrpId
    WHERE RTRIM(MetadataFieldGroupId) = RTRIM(@Old1);
IF ISNULL(@Old2, '') <> ''
    UPDATE dbo.SysMetadataMethod SET MetadataFieldGroupId = @GrpId
    WHERE RTRIM(MetadataFieldGroupId) = RTRIM(@Old2);

-- 2. 旧组里的查询条件行删掉（保留组本来就 6 个全套，重复留着会重名）
IF ISNULL(@Old1, '') <> ''
    DELETE FROM dbo.SysMetadataQuery WHERE RTRIM(MetadataFieldGroupId) = RTRIM(@Old1);
IF ISNULL(@Old2, '') <> ''
    DELETE FROM dbo.SysMetadataQuery WHERE RTRIM(MetadataFieldGroupId) = RTRIM(@Old2);

-- 3. 删掉旧组
IF ISNULL(@Old1, '') <> ''
    DELETE FROM dbo.SysMetadataFieldGroup WHERE MetadataFieldGroupId = @Old1;
IF ISNULL(@Old2, '') <> ''
    DELETE FROM dbo.SysMetadataFieldGroup WHERE MetadataFieldGroupId = @Old2;

-- 4. 保留组改名 + 序号归 01
UPDATE dbo.SysMetadataFieldGroup
SET    FieldGroupName = N'套料核对记录',
       FieldGroupSequence = '01'
WHERE  MetadataFieldGroupId = @GrpId;

-- 5. 按钮顺序重排（合并前每组各自从 01 开始）
UPDATE dbo.SysMetadataMethod SET MethodSequence = '01' WHERE RTRIM(MetadataFieldGroupId) = RTRIM(@GrpId) AND MethodName = N'核对流水';
UPDATE dbo.SysMetadataMethod SET MethodSequence = '02' WHERE RTRIM(MetadataFieldGroupId) = RTRIM(@GrpId) AND MethodName = N'未闭环NG';
UPDATE dbo.SysMetadataMethod SET MethodSequence = '03' WHERE RTRIM(MetadataFieldGroupId) = RTRIM(@GrpId) AND MethodName = N'按班汇总';
UPDATE dbo.SysMetadataMethod SET MethodSequence = '04' WHERE RTRIM(MetadataFieldGroupId) = RTRIM(@GrpId) AND MethodName = N'按班推送';

-- 6. 2026-12-03 客户决定不做企微推送 → 删掉「按班推送」按钮和它的文案
--    注意：推送**过程** PDA_SMTKittingShiftPushDoMethod 要留着 ——
--    核对过程 PDA_SMTKittingAudit 结束时会调它（靠 SysParameter 的 SMTKittingPushEnabled 开关控制，默认 0 = 不推）。
--    开关行也保留，方便以后要推送时打开。
DELETE FROM dbo.SysMetadataMethod
WHERE  RTRIM(MetadataFieldGroupId) = RTRIM(@GrpId)
AND    MethodName = N'按班推送';

DELETE FROM dbo.SysText
WHERE  TextOwner = '[Public Text]'
AND    TextModule = N'按班推送';

-- 7. 自查
SELECT g.MetadataFieldGroupId, g.FieldGroupSequence, g.FieldGroupName,
       (SELECT COUNT(*) FROM dbo.SysMetadataQuery q WHERE RTRIM(q.MetadataFieldGroupId) = RTRIM(g.MetadataFieldGroupId)) AS CondCount,
       (SELECT COUNT(*) FROM dbo.SysMetadataMethod mm WHERE RTRIM(mm.MetadataFieldGroupId) = RTRIM(g.MetadataFieldGroupId)) AS MethodCount
FROM   dbo.SysMetadataFieldGroup g
WHERE  g.MetadataId = @MtdId;
GO
