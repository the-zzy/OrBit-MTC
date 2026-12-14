# 炉后自动检查 B 面重复扫描 — 观察记录

- 库：jiban-mes-prod（基板正式，OrBitXIZC）
- 对象：`DSSS` → `DC StoveStation AutoScan`（MTO10000013I，炉后自动检查），B 面，过程 `dbo.Txn_AOIAutoScanBSide`
- 防重上线：2026-12-11 09:06:50，发布编号 `f6014be8ad1a41f1aa99e5061549eab6`
- 决定（用户 2026-12-11）：**先观察，不清理历史重复行**，清理 SQL 暂不出。

## 判定口径

同一批号 + 同一面别 + 同一规格（`LotSN` + `Side` + `SpecificationId`）出现多行 = 重复。
规格不同是不同工序（炉前 `SPE10000025P` → 炉后目检 `SPE10000019B`），不算重复。

## 基线（2026-12-11 09:17）

| 项 | 值 |
|---|---|
| 上线后（09:06:50 起）新写入 | 47 行 / 5 张工单，**重复 0** |
| 历史重复（近 24 小时、B 面） | 1,355 行 / 219 个键 |
| 单个键最多被扫 | 122 次 |

历史重复最多的几个键（都在上线前）：

| 批号 | 工单 | 次数 | 时间段 |
|---|---|---|---|
| 1011270116-00473 ~ -00476（4 块板） | 001011270116 | 各 121–122 | 12-10 17:31:43 → 17:54:37 |
| 1011283220-05359 | 001011283220 | 37 | 12-10 11:48:49 → 13:15:34 |
| 1011283220-04755 | 001011283220 | 36 | 12-10 09:35:12 → 10:37:15 |
| 1011270116-05435 / -05440 | 001011270116 | 28 / 27 | 12-11 06:30:32 → 07:03:14 |

- `-00473` ~ `-00476` 四块板的首次、末次时间戳完全相同 → 每次都是整托一起提交，23 分钟内 121 轮，约每 11 秒一轮。
- 这与 AOI 侧对同一托反复出结果文件吻合；客户端每拿到一个文件就把整托重报一遍。

## 观察什么

1. 上线后还有没有新的重复键（按上面的口径）。
2. 如果有，看相邻两次的间隔：
   - 间隔 ≥ 5 秒：判重本该拦住，说明有漏，要查。
   - 间隔只有 1–5 秒甚至更短：是两次调用并发重叠，判重是 `NOLOCK` 读，互相看不到对方的行 → 需要加 `sp_getapplock` 会话锁（键取 `MOId + Side`）。
3. 页面「完成数量」是否稳定（已按批号去重，不受重复行影响）。

## 复查用只读 SQL

上线后有没有新重复（把时间换成要看的起点）：

```sql
SELECT TOP 20 LotSN, Side, SpecificationId, COUNT(*) AS ScanCnt,
       MIN(CreateDate) AS FirstScan, MAX(CreateDate) AS LastScan
FROM   DCBotMinScan
WHERE  CreateDate > '2026-12-11 09:06:50'
GROUP BY LotSN, Side, SpecificationId
HAVING COUNT(*) > 1
ORDER BY COUNT(*) DESC;
```

新重复的间隔分布（判断是不是并发重叠）：

```sql
SELECT CASE WHEN GapSec IS NULL THEN '0-首次'
            WHEN GapSec < 1 THEN '1-小于1秒'
            WHEN GapSec < 5 THEN '2-1到5秒'
            WHEN GapSec < 30 THEN '3-5到30秒'
            ELSE '4-大于30秒' END AS GapBucket,
       COUNT(*) AS Cnt
FROM ( SELECT LotSN, CreateDate,
              DATEDIFF(SECOND, LAG(CreateDate) OVER (PARTITION BY LotSN ORDER BY CreateDate), CreateDate) AS GapSec
       FROM   DCBotMinScan
       WHERE  CreateDate > '2026-12-11 09:06:50' AND Side = 'B' ) AS x
GROUP BY CASE WHEN GapSec IS NULL THEN '0-首次'
              WHEN GapSec < 1 THEN '1-小于1秒'
              WHEN GapSec < 5 THEN '2-1到5秒'
              WHEN GapSec < 30 THEN '3-5到30秒'
              ELSE '4-大于30秒' END
ORDER BY GapBucket;
```

两条都走 `IX_DCBotMinScan_CreateDate`，只读。

## 清理（暂缓）

- 范围备选：近 24 小时 10 张工单约 1,355 行；或近 30 天 B 面空规格约 3.5 万行。
- 做法：按「批号 + 面别 + 规格」留最早一行，其余按主键 `DCBotMinScanId` 删，配套回滚 INSERT（与 2026-12-10 那次清理相同）。
- 页面完成数量已按批号去重，清不清历史行页面显示都一样。
