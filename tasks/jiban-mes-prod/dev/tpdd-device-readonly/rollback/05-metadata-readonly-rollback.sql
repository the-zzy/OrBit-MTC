-- =====================================================================
-- 基板 TPDD 温湿度设备台账 · 05 回滚：恢复元数据配置
-- 目标库：基板 MES 正式 OrBitXIZC（jiban-mes-prod / 172.16.9.111）
--
-- 恢复发布前的取值（2026-12-10 只读核对）：
--   SysMetadata.MainDelete = 'TemperatureDeviceDeleteData'
--   7 个字段全部 IsReadOnly = 0、IsMustInput = 1
-- =====================================================================
SET NOCOUNT ON;

UPDATE dbo.SysMetadata
SET    MainDelete = 'TemperatureDeviceDeleteData'
WHERE  MetadataId = 'MTD1000002D5';

UPDATE dbo.SysMetadataField
SET    IsReadOnly  = 0,
       IsMustInput = 1
WHERE  MetadataFieldGroupId = 'MFG1000002UF'
  AND  MetadataFieldId IN ('MDF100000ES3', 'MDF100000ES4', 'MDF100000F7K', 'MDF100000F7L',
                           'MDF100000F9G', 'MDF100000F9H', 'MDF100000F9I');
