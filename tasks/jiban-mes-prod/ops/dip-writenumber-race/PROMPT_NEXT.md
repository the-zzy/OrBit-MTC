# 新窗口提示词：还原 11-23 10:41–10:50 那 9 分钟

> 复制下面整段代码块到新会话即可。

---

```text
在基板 MES 正式库（MCP: jiban-mes-prod / OrBitXIZC @ 172.16.9.111）做只读排查。
不改任何过程、数据、配置。目标：还原 2026-11-23 10:41:40–10:50:50 这 9 分钟里，
炉后目检到底发生了什么特定操作，导致 66 块板的移站记录被写错。

## 已知事实（已验证，不要重新推导）

工单 MOD10000JS52 / 批次 515C55864M72 / 订单 1011224435
流程 WKF10000011H：WFS100000494(炉后目检) → WFS10000049C(DIP写号) → WFS100000495(DIP下线)

1. 67 块板移站错乱：DataChain 记 49C，DataChainMove.ToWorkflowStepId 记 495
2. 67 块全部在 2026-11-23，其中 66 块在 10:41:50–10:50:50
3. 67 块全部是拼板数 4（MakeupNumber=4）；同工单拼板数 4 共 6654 块，占 1%
4. 179 块被打成双份（DataChain 的 DC/MOVE 行各 2 条），168 块集中在同一 9 分钟窗口
   窗口外（09 点 1 块、11 点 2 块、15 点 1 块、16 点 4 块、17 点 2 块、18 点 1 块）几乎不错乱
5. MES 账号 SUR1000005AL（SC1239「炉后目检」，绑定线体 WKC1000001MI/S39）11 月被 4 个工号共用：
   2075615 鄢正梅 124852 次、2137606 孔令恒 15338 次、2054836 1110 次、2014597 653 次
6. 11-23 08:00–19:00 两个工号同时在 S39 作业；其他日期双工号同板 = 0
7. 炉后过站过程是 dbo.Txn_DCStoveStationScan（SysPlugIn DSSS → [MESTXN:DC StoveStation Scan] → MESTxnObjectMethod.SQLDoTxn）
8. 扫 [Submit] 时逐板校验整段跳过：L131 `IF @I_Sender='SubmitKey' SET @LotSN='SUBMIT'` → L271 `IF @LotSN <> 'SUBMIT'` 不成立
9. 移站错乱成因：TxnBase_LotMove 在 L249 `UPDATE Lot` 后于 L268 回读 Lot 填 DataChainMove.ToWorkflowStepId，
   而 DataChain 行用内存值 @RealWorkflowStepId；两端取自不同快照

## 已推翻（别再走这些路）

- "操作员一秒内误点两次"：同一毫秒出现两个不同工号，是两个人/两台终端共用登录
- "双扫是异常"：那 9 分钟是常态，但只有 66 块错乱
- "局部变量跨请求继承"：不存在，每次 EXEC 独立栈帧
- "循环导致重复"：@TempLotSN 去重 + Lot.LotSN 唯一约束，一次执行一块板只出一条

## 待验证假设（按可能性排序）

H1 10:41 起有人在第二台终端同时操作同一拼板（一人扫、一人提交，或两人并行）
H2 操作员第一台提交无响应后换机重做（补提）
H3 某个终端软件/扫描枪连发（驱动重复触发）
H4 10:41 前后有配置变更（拼板数、流程、权限）
H5 换了工单/线体，新工单流程触发不同分支

## 判别方法（核心）

看每块板两次 LotStepBackflush 的间隔（该插入在游标循环第一行、无条件执行，是最可靠的执行痕迹）：

  10–30ms 且稳定循环  → 程序/终端双发（H3）
  200ms–数秒且不规律  → 人工换机重做（H2）
  两个工号在同一块板交替出现 → 两人并行（H1）

## 起步查询（直接跑）

-- ① 9 分钟逐块操作序列，看两个工号如何交替
SELECT s.LotSN, s.CreateDate, s.Operator, RTRIM(s.DataChainId) AS 链, s.MakeupNumber
FROM dbo.DCStoveStationScan s WITH (INDEX(IX_CreateDate))
WHERE s.CreateDate >= '2026-11-23 10:41:00' AND s.CreateDate < '2026-11-23 10:52:00'
  AND s.WorkcenterId = 'WKC1000001MI'
ORDER BY s.CreateDate;

-- ② 同期 backflush，看每次循环的起止
SELECT b.LotSN, b.CreateDate, RTRIM(b.WorkcenterId) AS 线体
FROM dbo.LotStepBackflush b WITH (INDEX(IX_CreateDate))
WHERE b.CreateDate >= '2026-11-23 10:41:00' AND b.CreateDate < '2026-11-23 10:52:00'
  AND b.WorkcenterId = 'WKC1000001MI'
ORDER BY b.CreateDate;

-- ③ 两个工号在 9 分钟内的秒级交替
SELECT s.Operator, COUNT(*) AS 扫描数, MIN(s.CreateDate) AS 最早, MAX(s.CreateDate) AS 最晚
FROM dbo.DCStoveStationScan s WITH (INDEX(IX_CreateDate))
WHERE s.CreateDate >= '2026-11-23 10:41:00' AND s.CreateDate < '2026-11-23 10:52:00'
  AND s.WorkcenterId = 'WKC1000001MI'
GROUP BY s.Operator;

-- ④ 配置变更检查
SELECT 'SysUser' AS 表名, ModifyDate FROM dbo.SysUser WHERE UserId='SUR1000005AL'
UNION ALL
SELECT 'MESTxnObjectSpecification', MAX(ModifyDate) FROM dbo.MESTxnObjectSpecification WHERE MESTxnObjectId='MTO10000004C';

## 约束

- 正式库只读，不改过程、数据、配置
- P0 大表纪律：DataChain(9.7亿) / DataChainMove(4.1亿) / Lot(1.5亿) / LotStepBackflush(2亿)
  - DataChainMove 的 IX_DataChainMoveLotid 在 LotId 上；**没有 DataChainId 索引**，按 DataChainId join 会全扫
    → 必须 LotId → DataChainMove → DataChain(主键 seek)
  - 时间范围查询走 IX_CreateDate，优先加 WorkcenterId 收窄
- 大结果落 var/*.json 再本地筛，不要灌进对话
- Python 一律 .venv/Scripts/python.exe -I

## 未闭合的三个现象（顺带留意，别当作前提）

1. 每块板 2 条 DC 链行，其 DataChainId 在任何扫描行里都找不到（04215 的 APTLQT 完全孤立）
2. 扫描行的 DataChainId 逐块错位一块（04216 记 04215 的、04217 记 04216 的），第一块为空
3. LotStepBackflush 每板 2 条（8 条），但扫描行只有 5 条
4. DCStoveStationScan 有 16 个过程会写入，尚未逐一排查

## 参考文件（仓库内）

tasks/jiban-mes-prod/ops/dip-writenumber-race/HANDOFF.md     完整交接
tasks/jiban-mes-prod/ops/dip-writenumber-race/chain_query.sql 数据链查询
var/procs/jiban-mes-prod/Txn_DCStoveStationScan.sql           炉后目检过程（1091 行）
var/procs/jiban-mes-prod/TxnBase_LotMove.sql                  过站本体（498 行）

## 交付要求

每步给「查询 → 结果 → 结论」；先验证 H1/H2/H3 哪个成立，再往下推。
结论要明确区分：已验证 / 推断 / 仍需现场确认。
```
