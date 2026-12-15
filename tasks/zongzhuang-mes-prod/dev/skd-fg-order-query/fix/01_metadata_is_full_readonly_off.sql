-- =============================================
-- Description:	SKD成品订单查询 —— 元对象 IsFullReadOnly 改为 0
-- Remark:		与库中其他查询报表（PWUQ/SKDQ/SKDOP）一致，否则左侧查询条件全部只读。
-- =============================================
UPDATE dbo.SysMetadata
SET    IsFullReadOnly = 0
WHERE  MetadataId = 'MTD1000002H3';

SELECT MetadataId, MetadataName, IsFullReadOnly
FROM dbo.SysMetadata
WHERE MetadataId = 'MTD1000002H3';
GO
