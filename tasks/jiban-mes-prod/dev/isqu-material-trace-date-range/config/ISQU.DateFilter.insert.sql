/* ISQU 物料追溯查询 - 增加「开始时间 / 结束时间」查询条件
   目标库：jiban-mes-prod（深圳基板 MES 正式，OrBitXIZC @ 172.16.9.111）

   改动内容：
     1) SysMetadataQuery：给元字段组 MFG1000000N0（AssyIssueQuery Default2 Group）
        加两个查询条件 StartDate / EndDate（DataType='D'）。
     2) SysMetadataMethod：把该组两个方法的 MainViewParameter 追加 StartDate,EndDate，
        顺序与过程参数一致（参数按名传入，名字必须对得上）。
     3) 界面标题：StartDate / EndDate 复用 [Public Text] 已有翻译
        （StartDate=开始日期，EndDate=结束日期），无需新增 SysText 行。

   幂等：全部按 字段组 + 字段名 判断，重跑不产生重复行。 */

-- 1) 查询条件：开始时间
INSERT INTO dbo.SysMetadataQuery (
    MetadataFieldGroupId, FieldName, DataType, FieldSequence,
    LinkToValueListField, IsValueListUsage, ControlLine, ValueList,
    IsReadOnly, IsHidden, IsShowTime, IsOpenFile, CreateDate)
SELECT 'MFG1000000N0', 'StartDate', 'D', '07',
       '', 0, NULL, '',
       0, 0, 0, 0, GETDATE()
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.SysMetadataQuery
    WHERE MetadataFieldGroupId = 'MFG1000000N0' AND FieldName = 'StartDate');

-- 2) 查询条件：结束时间
INSERT INTO dbo.SysMetadataQuery (
    MetadataFieldGroupId, FieldName, DataType, FieldSequence,
    LinkToValueListField, IsValueListUsage, ControlLine, ValueList,
    IsReadOnly, IsHidden, IsShowTime, IsOpenFile, CreateDate)
SELECT 'MFG1000000N0', 'EndDate', 'D', '08',
       '', 0, NULL, '',
       0, 0, 0, 0, GETDATE()
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.SysMetadataQuery
    WHERE MetadataFieldGroupId = 'MFG1000000N0' AND FieldName = 'EndDate');

-- 3) 两个按钮的 MainViewParameter 追加 StartDate,EndDate
UPDATE dbo.SysMetadataMethod
SET    MainViewParameter = 'MLotSN,ProductId,DateCode,VendorId,ProductName,ProductionLotNO,StartDate,EndDate'
WHERE  MetadataMethodId IN ('SMM1000000BW', 'SMM1000002DP')   -- MaterialAssIssueQuery / MaterialBackDetailQuery
  AND  ISNULL(MainViewParameter, '') <> 'MLotSN,ProductId,DateCode,VendorId,ProductName,ProductionLotNO,StartDate,EndDate';
