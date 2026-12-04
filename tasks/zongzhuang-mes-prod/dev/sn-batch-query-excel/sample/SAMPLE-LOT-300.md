# 三地各 100 个批号取样（未完成）

目标：给 SN 批量查询工具做跨站实测用，300 行 Excel（深圳 → 墨西哥 → 越南，各 100 个真实批号）。

状态：**取样 SQL 已确定，脚本未落盘、Excel 未生成**（本轮写脚本时被中断）。

## 取样口径

- 源表：`dbo.TVAssembleOffline`（整机下线记录），三地都有、都在用。
- 过滤：`CreateDate >= DATEADD(day,-1,GETDATE())`、`IsCancel = 0`、`LotSN <> ''`。
- 取法：`TOP 100 LotSN` + `GROUP BY LotSN` + `ORDER BY MAX(CreateDate) DESC`，`OPTION (MAXDOP 1)`，先 `SET LOCK_TIMEOUT 5000`。
- 输出列：批号（文本格式，保留前导零）、站点、最近下线时间。

```sql
SELECT TOP 100 LotSN, MAX(CreateDate) AS LastDate
FROM dbo.TVAssembleOffline
WHERE CreateDate >= DATEADD(day, -1, GETDATE())
  AND IsCancel = 0
  AND LotSN <> ''
GROUP BY LotSN
ORDER BY MAX(CreateDate) DESC
OPTION (MAXDOP 1);
```

## 已核实的事实

| 库 | 服务器 | TVAssembleOffline 行数 / 体积 | 最近 1 天行数 | 最新数据时间 |
|---|---|---:|---:|---|
| 总装正式 `zongzhuang-mes-prod` | MTCS8030 / OrBitXIZC | 6372 万 / 10 GB（P1） | 38877 | 2026-12-04 10:59 |
| 墨西哥正式 `mexico-mes-prod` | MX9037 / TV | 110 万 / 183 MB（P2） | 14077 | 2026-12-03 19:01 |
| 越南正式 `vietnam-mes-prod` | VNS2037 / OrBitXIZC | 748 万 / 1.2 GB（P2） | 3452 | 2026-12-04 09:59 |

三地表结构一致（`TVAssembleOfflineId / LotId / LotSN / ProductId / ResourceId / WorkcenterId / UserId / PersonNumber / OfflineType / OfflineSpecificationId / IsCancel / CreateDate`），都有 `IX_TVAssembleOffline_CreateDate` 和 `IX_TVAssembleOffline_LotSN`；墨西哥多一列 `OrderAdditionInfoId`。

## 排除掉的候选源

| 候选 | 为什么不能用 |
|---|---|
| 查询元对象 `ASQU`（采集项查询） | 过程 `DataChainAssemblyQueryDoMethod` 必须传 `@LotSN` 或 `@CollectSN` 之一，两个都空直接不查，**无法枚举批号** |
| `dbo.AssembleOffline` | 三地数据完全一样，最新只到 2018-01-18，是废弃老表 |
| `dbo.BoxInfo` | 只有深圳有数据（最近 30 天 4536 行），墨西哥、越南为空 |
| `dbo.Lot` / `DataChainAssembly` 等 | P0 表，规则禁止无等值条件直查，不能用来"随便取 100 个" |

## 待确认 / 未完成

1. **Excel 未生成** —— 下一轮按上面 SQL 跑一次即可，脚本用 `.venv/Scripts/python.exe -I`，凭据走 `scripts/secret_env.py`。
2. **批号能否被工具命中未验证** —— 工具通道 A 要求 `Lot.LotSN = 输入 AND LotStatus = '1'`，取样只保证批号在下线记录里存在，没验证批在 `Lot` 里是有效状态。抽到的批号若查不到，先看是不是已取消/已结批。
3. **跨站总闸仍是 `深圳`** —— 测跨站要先把 `[SN Batch Query Sites]` 改成 `深圳,越南,墨西哥`。
4. **是否需要去重** —— 三地批号理论上不重叠，未核对；若要验证"跳过已命中"，需确认无跨站重复批号。
