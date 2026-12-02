-- 计划 CH0001202609280012 车牌更正：粤BB18338 → 粤BPV833
-- 目标库：光元 WMS 正式（172.16.9.244 / OrBitXIZC）
-- 影响行：DeliveryOrderVehicleExt.DOVE000000ZT（交货单 2609290021-01 / SAP 3080054629）
-- 执行时间：2026-12-01，单行更新，已提交

UPDATE dbo.DeliveryOrderVehicleExt
   SET VehiclePlateNo = N'粤BPV833'
 WHERE RTRIM(CustomsPlanNo) = 'CH0001202609280012';

-- 回读核对
SELECT RTRIM(b.MESDOName)   AS MESDO,
       RTRIM(b.DeliveryOrderName) AS SAPDO,
       RTRIM(a.CustomsPlanNo) AS PlanNo,
       RTRIM(a.VehiclePlateNo) AS Plate,
       a.FactoryInTime,
       a.FactoryOutTime
  FROM dbo.DeliveryOrderVehicleExt a
  JOIN dbo.DeliveryOrder b ON a.DeliveryOrderId = b.DeliveryOrderId
 WHERE RTRIM(a.CustomsPlanNo) = 'CH0001202609280012';
