-- ============================================================
-- 锡膏流转明细报表（AYSD / SolderPasteDetailQuery）客户端验收问题修复
-- 库：jiban-mes-prod（基板正式，MTCS036）
-- 日期：2026-12-14
-- 依据：客户端截图 + 库内现网行核对
--
-- 修三件事：
--   1. 查询条件不传给取数过程   → SysMetadataMethod.IsAcceptMainViewAsParameter = 1
--   2. 插件无中英文 / 字段组不翻译 → 补 SysText（插件按 PluginId，字段组按组名）
--   3. 查询 0 行                → 取数过程里的「生产服务器请转报表服务器」守卫在
--                                   MTCS036 上直接 RETURN -1（见 proc 修复补丁）
--
-- 幂等：全部按名字判断存在与否，不硬判 ID（ID 段仅用于定位，可核可查）
-- 回滚：SolderPasteDetailReport.fix-2026-12-14.rollback.sql
-- ============================================================

DECLARE @MtdId CHAR(12) = '';
DECLARE @MfgId CHAR(12) = '';
DECLARE @PluginId CHAR(12) = '';

SELECT TOP 1 @MtdId = MetadataId FROM dbo.SysMetadata WHERE MetadataName = N'SolderPasteDetailQuery';
IF ISNULL(@MtdId, '') = '' BEGIN RAISERROR(N'未找到元对象 SolderPasteDetailQuery，终止', 16, 1); RETURN; END;

SELECT TOP 1 @MfgId = MetadataFieldGroupId FROM dbo.SysMetadataFieldGroup WHERE MetadataId = @MtdId;
SELECT TOP 1 @PluginId = PluginId FROM dbo.SysPlugIn WHERE MetadataId = @MtdId AND PluginCommand = N'AYSD';

PRINT N'元对象=' + @MtdId + N' 字段组=' + @MfgId + N' 插件=' + @PluginId;

-- ------------------------------------------------------------
-- 1. 按钮：查询条件要传给取数过程
--    参照对象（QualityReportQuery / SMTCheck 等）都是 1，本次建成了 0
-- ------------------------------------------------------------
UPDATE dbo.SysMetadataMethod
SET    IsAcceptMainViewAsParameter = 1
WHERE  MetadataFieldGroupId = @MfgId
AND    SQLDoMethod = N'SolderPasteDetailQueryDoMethod';

PRINT N'已把 IsAcceptMainViewAsParameter 改为 1';

-- ------------------------------------------------------------
-- 2. SysText
--    2.1 插件主键行：客户端「插件多语言翻译」区只读 TextModule = PluginId 这一行，
--        漏了整片空白（不是 PluginName / PluginDescription / 元对象名）
--    2.2 字段组行：现网有行但 Text2/Text3 是 NULL，所以页签显示英文组名
-- ------------------------------------------------------------
IF ISNULL(@PluginId, '') = '' BEGIN RAISERROR(N'未找到插件 AYSD，终止', 16, 1); RETURN; END;

IF NOT EXISTS (SELECT 1 FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = @PluginId)
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, CreateDate)
    SELECT SUBSTRING(CONVERT(CHAR(36), NEWID(), 0), 1, 12),
           N'[Public Text]', @PluginId, N'',
           N'Solder Paste Detail', N'锡膏流转明细', N'錫膏流轉明細', GETDATE();
ELSE
    UPDATE dbo.SysText
    SET    Text1 = N'Solder Paste Detail',
           Text2 = N'锡膏流转明细',
           Text3 = N'錫膏流轉明細'
    WHERE  TextOwner = N'[Public Text]' AND TextModule = @PluginId;

PRINT N'插件中英文已就绪';

UPDATE dbo.SysText
SET    Text2 = N'锡膏流转明细',
       Text3 = N'錫膏流轉明細',
       Text1 = N'Solder Paste Detail'
WHERE  TextOwner = N'[Public Text]'
AND    TextModule IN (SELECT FieldGroupName FROM dbo.SysMetadataFieldGroup WHERE MetadataId = @MtdId);

PRINT N'字段组中英文已就绪';

-- ------------------------------------------------------------
-- 3. 查询条件标题兜底
--    现网 5 个条件里 4 个有中文行；WorkcenterName 命中的是既有 'workcenterName'
--    （大小写不同，客户端按名字取时可能取不到）→ 补一条同名大小写一致的行
-- ------------------------------------------------------------
DECLARE @q1 CHAR(12) = ''; DECLARE @q2 CHAR(12) = ''; DECLARE @q3 CHAR(12) = '';
DECLARE @q4 CHAR(12) = ''; DECLARE @q5 CHAR(12) = ''; DECLARE @q6 CHAR(12) = ''; DECLARE @q7 CHAR(12) = '';

SELECT TOP 1 @q1 = FieldName FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'AccessoryBarcodeScan';
SELECT TOP 1 @q2 = FieldName FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'ProductName';
SELECT TOP 1 @q3 = FieldName FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'WorkcenterName';
SELECT TOP 1 @q4 = FieldName FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'DateFrom';
SELECT TOP 1 @q5 = FieldName FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = N'DateTo';

IF NOT EXISTS (SELECT 1 FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = N'WorkcenterName')
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, CreateDate)
    VALUES (SUBSTRING(CONVERT(CHAR(36), NEWID(), 0), 1, 12),
            N'[Public Text]', N'WorkcenterName', N'', N'Workcenter', N'线体', N'線體', GETDATE());

PRINT N'查询条件标题已就绪';

-- ------------------------------------------------------------
-- 4. 元对象只读标志
--    参照对象（MTD1000000O9 / MTD1000001SV 等）IsFullReadOnly = 1，本次建成了 0
-- ------------------------------------------------------------
UPDATE dbo.SysMetadata SET IsFullReadOnly = 1 WHERE MetadataId = @MtdId;
PRINT N'元对象 IsFullReadOnly 已改为 1';

PRINT N'完成。剩余的取数过程守卫补丁见 SolderPasteDetailQueryDoMethod.fix-2026-12-14.sql';
