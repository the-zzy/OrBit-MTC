-- 计划 CH0001202602040025（SAP 3010480915 / MES 2602040025）进出厂时间更正
-- 目标库：光元 WMS 正式（172.16.9.244 / OrBitXIZC）
-- 影响行：DeliveryOrderVehicleExt.DOVE000000WV
-- 原值：进厂 2026-02-10 12:25:00 / 出厂 2026-02-10 15:36:01
-- 新值：进厂 2026-02-06 09:25:00 / 出厂 2026-02-06 10:36:01
-- 执行时间：2026-11-25，单行更新，已提交

UPDATE dbo.DeliveryOrderVehicleExt
   SET FactoryInTime  = '2026-02-06 09:25:00',
       FactoryOutTime = '2026-02-06 10:36:01'
 WHERE RTRIM(DeliveryOrderVehicleExtId) = 'DOVE000000WV';

-- 回读核对
SELECT RTRIM(DeliveryOrderVehicleExtId) AS ExtId,
       RTRIM(CustomsPlanNo) AS PlanNo,
       FactoryInTime,
       FactoryOutTime
  FROM dbo.DeliveryOrderVehicleExt
 WHERE RTRIM(DeliveryOrderVehicleExtId) = 'DOVE000000WV';
