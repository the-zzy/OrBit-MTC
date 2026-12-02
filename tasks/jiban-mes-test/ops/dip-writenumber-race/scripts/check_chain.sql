-- ============================================================
-- DIP 写号漏过站 / 下线连续过站 —— 单板链完整性校验
-- 用法：把 @LotId 换成试验料 LotId（如 'LOT1006PKA4R'）
-- 环境：jiban-mes-test（192.168.0.21 / JIBAN）
-- 纪律：所有查询带 LotId 等值条件走索引 seek，禁止裸 TOP / SELECT *
-- ============================================================

DECLARE @LotId CHAR(12) = 'LOT1006PKA4R';

-- ---------- 1. 批号当前状态 ----------
SELECT LotId, LotSN, MOId, WorkflowId, WorkflowStepId, NextWorkflowStepId,
       SpecificationId, LotStatus, LatestMoveDate
FROM dbo.Lot
WHERE LotId = @LotId;

-- ---------- 2. 数据链 vs 移站链（竞态现场） ----------
-- 判读要点：
--   * dc_step 与 move_to 不一致  → 回读串号（L268 回读到对方事务的值）
--   * 没有 WFS10000049C          → 写号漏过站
--   * move_to='WFS100000495' 出现多次 → 下线连续过站
SELECT dc.DataChainId, dc.TxnCode, dc.WorkflowStepId AS dc_step,
       RTRIM(dc.PluginId) AS plugin, dc.UserId, dc.WorkcenterId,
       dc.CreateDate AS dc_time,
       dm.DataChainMoveId, dm.WorkflowStepId AS move_from, dm.ToWorkflowStepId AS move_to,
       dm.IsNonStdMove, dm.CreateDate AS move_time,
       CASE
           WHEN dm.DataChainMoveId IS NULL THEN '缺移站记录'
           WHEN dm.ToWorkflowStepId <> dc.WorkflowStepId THEN '★串号: 移站目标与数据链工序不一致'
           ELSE 'ok'
       END AS verdict
FROM dbo.DataChain dc
LEFT JOIN dbo.DataChainMove dm ON dm.DataChainId = dc.DataChainId
WHERE dc.LotId = @LotId
ORDER BY dc.CreateDate, dc.DataChainId;

-- ---------- 3. 各工序出现次数（找连续过站） ----------
SELECT dc.WorkflowStepId, dc.TxnCode, COUNT(*) AS cnt,
       MIN(dc.CreateDate) AS first_time, MAX(dc.CreateDate) AS last_time
FROM dbo.DataChain dc
WHERE dc.LotId = @LotId
GROUP BY dc.WorkflowStepId, dc.TxnCode
ORDER BY first_time;

-- ---------- 4. 移站记录逐条 ----------
SELECT dm.DataChainMoveId, dm.WorkflowStepId AS move_from, dm.ToWorkflowStepId AS move_to,
       dm.IsNonStdMove, dm.UserId, dm.ResourceId, dm.MoveInDate, dm.CreateDate AS move_time
FROM dbo.DataChainMove dm
WHERE dm.LotId = @LotId
ORDER BY dm.CreateDate, dm.DataChainMoveId;

-- ---------- 5. 炉后目检扫描记录（并发双插检测） ----------
-- 预期：同 LotSN + 同 Side 出现多行 = 双扫防线被绕过
SELECT DCStoveStationScanId, LotSN, Side, SpecificationId, WorkflowStepId,
       Operator, UserId, WorkcenterId, CreateDate
FROM dbo.DCStoveStationScan
WHERE LotId = @LotId
ORDER BY CreateDate, DCStoveStationScanId;

-- ---------- 6. MAC 是否真的写过（DIPOrderSetItem.UseDate = 实际写号时间） ----------
SELECT DIPOrderSetItemId, OrderFieldSettingId, LotSN, LotId, IsUse, UseDate
FROM dbo.DIPOrderSetItem
WHERE LotId = @LotId
ORDER BY UseDate;
