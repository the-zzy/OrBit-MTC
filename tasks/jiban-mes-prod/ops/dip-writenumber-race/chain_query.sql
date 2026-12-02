-- ============================================================
-- 基板 MES 正式库：DIP 写号漏过站 / 下线连续过站 数据链查询
-- 环境：jiban-mes-prod (172.16.9.111 / OrBitXIZC)
-- 生成：2026-12-01
--
-- 索引纪律（务必遵守，否则会全表扫描拖垮正式库）：
--   * DataChain     有 idex_datachainlotid(LotId)        → 按 LotId 查
--   * DataChainMove 有 IX_DataChainMoveLotid(LotId)      → 按 LotId 查
--   * DataChainMove **没有 DataChainId 索引**，用 DataChainId 去 join 会全扫 4 亿行
--     → 必须从 DataChainMove 走 LotId，再回 join DataChain（DataChain 主键就是 DataChainId，能走 seek）
--   * 禁止 SELECT *、禁止裸 TOP
-- ============================================================


-- ============================================================
-- 【Q1】单个批号的完整数据链（最常用，改 @LotSN 即可）
-- ============================================================
DECLARE @LotSN NVARCHAR(50) = '515C55864M72/1011224435-04216';

SELECT  dc.DataChainId ,
        dc.CreateDate ,
        dc.TxnCode ,
        RTRIM(dc.WorkflowStepId) AS 数据链工序 ,
        RTRIM(dc.PluginId) AS 插件 ,
        RTRIM(dc.UserId) AS 用户 ,
        RTRIM(dc.WorkcenterId) AS 线体 ,
        dc.SpecificationId
FROM    dbo.Lot l
        INNER JOIN dbo.DataChain dc ON dc.LotId = l.LotId
WHERE   l.LotSN = @LotSN
ORDER BY dc.CreateDate , dc.DataChainId;


-- ============================================================
-- 【Q2】移站对照：移站表 vs 数据链工序（判断写号是否漏过站）
--   判定列 = '★不符' 表示 DataChain 说走到 A，移站表说走到 B
-- ============================================================
DECLARE @LotSN2 NVARCHAR(50) = '515C55864M72/1011224435-04216';

SELECT  dm.CreateDate AS 移站时间 ,
        RTRIM(dm.WorkflowStepId) AS 移站从 ,
        RTRIM(dm.ToWorkflowStepId) AS 移站到 ,
        RTRIM(dc.WorkflowStepId) AS 数据链工序 ,
        RTRIM(dc.PluginId) AS 插件 ,
        RTRIM(dm.UserId) AS 用户 ,
        dm.MoveInDate AS 进站时间 ,
        dm.IsNonStdMove AS 非标移动 ,
        CASE
            WHEN RTRIM(dc.WorkflowStepId) <> RTRIM(dm.ToWorkflowStepId) THEN '★不符'
            ELSE ''
        END AS 判定
FROM    dbo.Lot l
        INNER JOIN dbo.DataChainMove dm ON dm.LotId = l.LotId
        INNER JOIN dbo.DataChain dc ON dc.DataChainId = dm.DataChainId
WHERE   l.LotSN = @LotSN2
ORDER BY dm.CreateDate , dm.DataChainMoveId;


-- ============================================================
-- 【Q3】炉后目检扫描记录（看是不是两个工号扫了同一块板）
-- ============================================================
DECLARE @LotSN3 NVARCHAR(50) = '515C55864M72/1011224435-04216';

SELECT  s.CreateDate ,
        s.DCStoveStationScanId ,
        s.LotSN ,
        s.Side ,
        s.Operator AS 工号 ,
        RTRIM(s.UserId) AS 登录账号 ,
        RTRIM(s.WorkcenterId) AS 线体 ,
        RTRIM(s.DataChainId) AS 关联数据链 ,
        RTRIM(s.SpecificationId) AS 规程 ,
        s.MakeupNumber
FROM    dbo.Lot l
        INNER JOIN dbo.DCStoveStationScan s ON s.LotId = l.LotId
WHERE   l.LotSN = @LotSN3
ORDER BY s.CreateDate , s.DCStoveStationScanId;


-- ============================================================
-- 【Q4】问题批号清单（工单 MOD10000JS52，67 条）
--   特征：移站表记 494 → 495，数据链却记 49C（写号）
--   全部集中在 2026-11-23
-- ============================================================
WITH mv AS (
    SELECT  dm.LotId ,
            RTRIM(dm.WorkflowStepId) AS from_step ,
            RTRIM(dm.ToWorkflowStepId) AS to_step ,
            RTRIM(dc.WorkflowStepId) AS dc_step ,
            dc.CreateDate ,
            RTRIM(dc.PluginId) AS plugin
    FROM    dbo.DataChainMove dm
            INNER JOIN dbo.DataChain dc ON dc.DataChainId = dm.DataChainId
    WHERE   dm.LotId IN ( SELECT LotId
                          FROM   dbo.DCStoveStationScan WITH ( INDEX ( IX_MOId_Side ) )
                          WHERE  MOId = 'MOD10000JS52' )
            AND dm.IsNonStdMove = 0
)
SELECT  l.LotSN ,
        m.from_step AS 移站从 ,
        m.to_step AS 移站到 ,
        m.dc_step AS 数据链工序 ,
        m.plugin AS 插件 ,
        m.CreateDate AS 移站时间
FROM    mv m
        INNER JOIN dbo.Lot l ON l.LotId = m.LotId
WHERE   m.dc_step <> m.to_step
ORDER BY m.CreateDate , l.LotSN;


-- ============================================================
-- 【Q5】任意批号通用检测：列出该工单下所有"移站目标 ≠ 数据链工序"的板
--   换 @MOId 即可复用到其他工单
-- ============================================================
DECLARE @MOId CHAR(12) = 'MOD10000JS52';

WITH mv AS (
    SELECT  dm.LotId ,
            RTRIM(dm.WorkflowStepId) AS from_step ,
            RTRIM(dm.ToWorkflowStepId) AS to_step ,
            RTRIM(dc.WorkflowStepId) AS dc_step ,
            dc.CreateDate
    FROM    dbo.DataChainMove dm
            INNER JOIN dbo.DataChain dc ON dc.DataChainId = dm.DataChainId
    WHERE   dm.LotId IN ( SELECT LotId
                          FROM   dbo.DCStoveStationScan WITH ( INDEX ( IX_MOId_Side ) )
                          WHERE  MOId = @MOId )
            AND dm.IsNonStdMove = 0
)
SELECT  COUNT(*) AS 移站总数 ,
        SUM(CASE WHEN dc_step <> to_step THEN 1 ELSE 0 END) AS 目标不符 ,
        COUNT(DISTINCT CASE WHEN dc_step <> to_step THEN LotId END) AS 受影响板数
FROM    mv;


-- ============================================================
-- 附：工步名称对照（把 WFS 编号翻译成人话）
-- ============================================================
SELECT  WorkflowStepId , WorkflowStepName , WorkflowId , SpecificationId
FROM    dbo.WorkflowStep
WHERE   WorkflowStepId IN ( 'WFS100000494' ,   -- SMT 炉后目检 1.0
                            'WFS10000049C' ,   -- DIP 写号 1.0
                            'WFS100000495' ,   -- DIP 下线 1.0
                            'WFS100000498' ,   -- 单板维修 1.0
                            'WFS1000004J6' )   -- 手压测试
ORDER BY WorkflowStepId;
