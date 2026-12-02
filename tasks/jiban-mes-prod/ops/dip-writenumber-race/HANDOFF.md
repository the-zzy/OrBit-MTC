# 交接：DIP 写号漏过站 —— 11-23 10:41–10:50 特定操作还原

> 用途：开新窗口继续分析时的完整上下文 + 新方向。
> 生成：2026-12-02

---

## 一、结论摘要

### 已证实

| # | 结论 | 证据 |
|---|---|---|
| 1 | 67 块板移站记录错乱：`DataChain` 记 `WFS10000049C`（写号），`DataChainMove` 记 `WFS100000495`（下线） | 全量比对工单 `MOD10000JS52` 的 27,509 条移站 |
| 2 | **全部 67 块集中在 2026-11-23，且 66 块在 10:41:50–10:50:50 这 9 分钟内** | 按日期/小时分组，其余日期 0 条 |
| 3 | **全部 67 块拼板数 = 4**，同工单拼板数 4 的 6,654 块中占 1%；拼板数 0 的 88 块一块没坏 | 按 `DCStoveStationScan.MakeupNumber` 分组 |
| 4 | 179 块板被双份处理（DataChain 的 `DC`/`MOVE` 行各 2 条），**168 块集中在同一个 9 分钟窗口** | 按小时分布：09 点 1 块、10 点 168 块、11 点 2 块、15 点 1 块、16 点 4 块、17 点 2 块、18 点 1 块 |
| 5 | MES 账号 `SUR1000005AL`（`SC1239`「炉后目检」，绑定线体 S39/`WKC1000001MI`）2026-11 被 **4 个工号共用** | 2075615 鄢正梅 124,852 次；2137606 孔令恒 15,338 次；2054836 1,110 次；2014597 653 次 |
| 6 | 11-23 **08:00–19:00 两个工号同时在 S39 作业**，其他日期双工号同板 = 0 | 按小时统计 |
| 7 | 炉后过站过程 = `dbo.Txn_DCStoveStationScan` | `SysPlugIn`(DSSS) → `[MESTXN:DC StoveStation Scan]` → `MESTxnObjectMethod.SQLDoTxn` |
| 8 | 扫 [Submit] 时**逐板校验整段跳过** | L131 `IF @I_Sender='SubmitKey' SET @LotSN='SUBMIT'` → L271 `IF @LotSN <> 'SUBMIT'` 不成立 |
| 9 | 移站错乱的代码成因：`TxnBase_LotMove` 在 L249 `UPDATE Lot` 之后于 **L268 回读 Lot** 填 `DataChainMove.ToWorkflowStepId`，而 `DataChain` 行用内存值 | 两条移站的 `from` 取 L63 快照、`to` 取 L268 快照，两端不同时刻 |

### 已推翻

| 旧说法 | 实际情况 |
|---|---|
| "操作员一秒内误点两次" | 同一毫秒出现两个**不同工号**，是两个人/两台终端共用同一登录 |
| "双扫是异常" | 双扫是那 9 分钟的常态（168 块），但只有 66 块错乱 |
| "变量跨请求继承" | **不存在**。局部变量每次 EXEC 独立 |
| "循环导致重复" | 循环内不可能。`@TempLotSN` 去重 + `Lot.LotSN` 唯一约束，一次执行一块板只出一条 |

### 未闭合

1. 每块板 2 条 `DC` 链行，但它们的 `DataChainId` 在任何扫描行里都找不到（04215 的 `APTLQT` 完全孤立）
2. 扫描行的 `DataChainId` 呈**逐块错位一块**（04216 记 04215 的、04217 记 04216 的）
3. 扫描行只有 5 条，但 `LotStepBackflush`（循环第一行、无条件插入）有 8 条 —— 3 次迭代在 backflush 之后没走到扫描插入
4. `DCStoveStationScan` 有 16 个过程会写入，尚未逐一排查

---

## 二、关键数据（可直接复核）

### 时间分布 —— 这是新方向的起点

| 时段 | 双倍板 | 其中错乱 |
|---|---|---|
| 09 | 1 | 0 |
| **10（10:41:40–10:50:50）** | **168** | **66** |
| 11 | 2 | 0 |
| 15 | 1 | 0 |
| 16 | 4 | 1 |
| 17 | 2 | 0 |
| 18 | 1 | 0 |

**9 分钟窗口外，179 块双倍里只有 11 块；错乱只有 1 块。**

### 现场逐条（04215–04218 四块拼板）

| 板 | LotStepBackflush | 扫描行 | DataChain `DC` | DataChain `MOVE` |
|---|---|---|---|---|
| 04215 | .177、.187 | .190、.190（链空） | .207 ×2 | .343、.360 |
| 04216 | .443、.460 | .460 ×1（链=04215 的） | .473 ×2 | .553、.590 |
| 04217 | .643、.663 | .663 ×1（链=04216 的） | .690 ×2 | .800、.830 |
| 04218 | .940、.970 | .970 ×1（链=04217 的） | .987 ×2 | 42.103、42.110 |

### 试验料 / 工单

- 工单 `MOD10000JS52`，批次 `515C55864M72`，订单 `1011224435`
- 流程 `WKF10000011H`：`WFS100000494`(SMT 炉后目检) → `WFS10000049C`(DIP 写号) → `WFS100000495`(DIP 下线) → `WFS1000004J6`(手压测试)
- 错乱板号段：`04185–04418`，另有 `04093/04094/03762/06029`

---

## 三、新方向：这不是概率事件

**9 分钟内集中 168 块双倍、66 块错乱，窗口外几乎为零 —— 说明是某一天某一段时间的某种特定操作，持续 9 分钟后停止，不是长期存在的竞态概率。**

按 168 块 / 9 分钟 ≈ 每 3.2 秒一块；拼板 4 块 → 约 42 次提交、约 17 个拼板受影响。

### 待验证的假设（按可能性排序）

| # | 假设 | 如何证伪 |
|---|---|---|
| H1 | **10:41 起有人在另一台终端同时操作同一拼板**（一人扫、一人提交，或两人并行） | 查那 9 分钟两个工号的操作交替序列；若是交替，H1 成立 |
| H2 | **操作员在第一个终端提交无响应后，换终端重做**（补提） | 查每块板两次 backflush 的间隔是否稳定（人工重做会有 1 秒以上间隔，程序双发在 10–20ms） |
| H3 | 某个终端软件/扫描枪连发（驱动重复触发） | 查两个工号是否同机（`ResourceId` 全空，无法区分；需查客户端日志或 MES 登录会话） |
| H4 | 10:41 前后有配置变更（拼板数、流程、权限） | 查 `MESTxnObjectSpecification`/`WorkflowPath`/`SysUser` 的 `ModifyDate` |
| H5 | 换了线体或工单，新工单的流程触发不同分支 | 查 `MOD10000JS52` 的投产时间与其他工单对比 |

### 建议的查询步骤（新窗口直接跑）

```sql
-- ① 那 9 分钟逐块板的完整操作序列（两个工号如何交替）
SELECT s.LotSN, s.CreateDate, s.Operator, RTRIM(s.DataChainId) AS 链, s.MakeupNumber
FROM dbo.DCStoveStationScan s WITH (INDEX(IX_CreateDate))
WHERE s.CreateDate >= '2026-11-23 10:41:00' AND s.CreateDate < '2026-11-23 10:52:00'
  AND s.WorkcenterId = 'WKC1000001MI'
ORDER BY s.CreateDate;

-- ② 同期 LotStepBackflush，看每次循环的起止（无条件插入，最可靠）
SELECT b.LotSN, b.CreateDate, RTRIM(b.WorkcenterId) AS 线体
FROM dbo.LotStepBackflush b WITH (INDEX(IX_CreateDate))
WHERE b.CreateDate >= '2026-11-23 10:41:00' AND b.CreateDate < '2026-11-23 10:52:00'
  AND b.WorkcenterId = 'WKC1000001MI'
ORDER BY b.CreateDate;

-- ③ 两个工号在整个 9 分钟的秒级交替情况
SELECT s.Operator, COUNT(*) AS 扫描数, MIN(s.CreateDate) AS 最早, MAX(s.CreateDate) AS 最晚
FROM dbo.DCStoveStationScan s WITH (INDEX(IX_CreateDate))
WHERE s.CreateDate >= '2026-11-23 10:41:00' AND s.CreateDate < '2026-11-23 10:52:00'
  AND s.WorkcenterId = 'WKC1000001MI'
GROUP BY s.Operator;

-- ④ 是否有配置变更（10:41 前后）
SELECT 'SysUser' AS 表, ModifyDate FROM dbo.SysUser WHERE UserId='SUR1000005AL'
UNION ALL
SELECT 'MESTxnObjectSpecification', MAX(ModifyDate) FROM dbo.MESTxnObjectSpecification WHERE MESTxnObjectId='MTO10000004C';
```

### 判定标准

- **两次 backflush 间隔 10–30ms 且循环出现** → 程序性双发（H3）
- **两次 backflush 间隔 200ms–数秒且不规律** → 人工重做（H2）
- **两个工号在同一块板上交替出现** → 两个人并行（H1）
- **所有双发都发生在某个工号出现之后** → 那个终端有问题

---

## 四、约束

- 正式库只读，不改任何过程/数据
- `DataChain`/`DataChainMove`/`Lot`/`LotStepBackflush` 都是 P0 大表：
  - `DataChainMove` **没有 `DataChainId` 索引**，按 `DataChainId` join 会全扫 4 亿行 → 必须从 `LotId` 驱动
  - 时间范围查询走 `IX_CreateDate`，但 `DataChainMove` 的 `IX_DataChainMoveData` 是 `(CreateDate)` 单列
- 大结果落 `var/*.json` 再本地筛

---

## 五、相关文件

| 文件 | 内容 |
|---|---|
| `chain_query.sql` | 单批号数据链查询、67 条问题批号清单 |
| `TEST_PLAN.md` | 测试库复现方案 |
| `PROMPT.md` | 测试执行提示词 |
