/* ISQU 物料追溯查询「开始时间 / 结束时间」改动回滚
   目标库：jiban-mes-prod

   1) 删掉两个新增查询条件
   2) 还原两个方法的 MainViewParameter
   3) 过程定义回滚：见同目录 proc/MaterialAssIssueQuerydoMethod.rollback.sql */

DELETE FROM dbo.SysMetadataQuery
WHERE MetadataFieldGroupId = 'MFG1000000N0'
  AND FieldName IN ('StartDate', 'EndDate');

UPDATE dbo.SysMetadataMethod
SET    MainViewParameter = 'MLotSN,ProductId,DateCode,VendorId,ProductName,ProductionLotNO'
WHERE  MetadataMethodId IN ('SMM1000000BW', 'SMM1000002DP')
  AND  ISNULL(MainViewParameter, '') <> 'MLotSN,ProductId,DateCode,VendorId,ProductName,ProductionLotNO';
