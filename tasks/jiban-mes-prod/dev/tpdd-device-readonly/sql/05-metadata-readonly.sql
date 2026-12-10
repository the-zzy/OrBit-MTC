-- =====================================================================
-- 基板 TPDD 温湿度设备台账 · 05：元数据配置（只读字段 + 去掉删除入口）
-- 目标库：基板 MES 正式 OrBitXIZC（jiban-mes-prod / 172.16.9.111）
--
-- 口径（用户确认）：只允许改「设备名称」「设备简称」；不允许新增、不允许删除。
--
-- 改动：
--   1) SysMetadata.MainDelete 置空 → 客户端不再出删除按钮
--      （过程侧 04-TemperatureDeviceDeleteData.sql 已改成一律拒绝，双保险）
--   2) 五个字段设 IsReadOnly=1、IsMustInput=0：
--        SN                      MDF100000ES3
--        Floor                   MDF100000F7K
--        WarehouseLocationName   MDF100000F7L
--        LocationNo              MDF100000F9H
--        SupplierDeviceType      MDF100000F9I
--      （IsMustInput 一并置 0：只读字段不该再被客户端做必填校验，避免空值行存不了）
--   3) 可改字段保持 IsReadOnly=0、IsMustInput=1：
--        DeviceName              MDF100000ES4
--        DeviceShortName         MDF100000F9G
--
-- 幂等：按主键更新，重复执行结果一致；不新增任何行。
-- 回滚：rollback/05-metadata-readonly-rollback.sql
-- =====================================================================
SET NOCOUNT ON;

UPDATE dbo.SysMetadata
SET    MainDelete = ''
WHERE  MetadataId = 'MTD1000002D5'
  AND  RTRIM(ISNULL(MainDelete, '')) = 'TemperatureDeviceDeleteData';

UPDATE dbo.SysMetadataField
SET    IsReadOnly  = 1,
       IsMustInput = 0
WHERE  MetadataFieldGroupId = 'MFG1000002UF'
  AND  MetadataFieldId IN ('MDF100000ES3', 'MDF100000F7K', 'MDF100000F7L',
                           'MDF100000F9H', 'MDF100000F9I');

-- 核对：应返回 7 行，其中 5 行 IsReadOnly=1、2 行 IsReadOnly=0
SELECT f.MetadataFieldId, f.FieldName, f.IsReadOnly, f.IsMustInput
FROM   dbo.SysMetadataField f
WHERE  f.MetadataFieldGroupId = 'MFG1000002UF'
ORDER  BY f.MetadataFieldId;

SELECT MetadataId, MetadataName, RTRIM(ISNULL(MainDelete, '')) AS MainDelete
FROM   dbo.SysMetadata
WHERE  MetadataId = 'MTD1000002D5';
