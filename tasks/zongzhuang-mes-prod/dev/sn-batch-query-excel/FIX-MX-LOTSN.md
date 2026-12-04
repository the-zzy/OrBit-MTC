# 墨西哥/越南查不到整机批号 —— 根因与修复（2026-12-04）

## 现象

客户端勾了「墨西哥TV」，整机批号（如 `LMTC19BC3504257`）仍然出「未查到」；同一个 Excel 里的板 SN（如 `515C55860M67002X`）正常命中。

## 根因

**远端过程 `SnBatchQuery_Remote` 只有通道 B（采集项 SN），没有通道 A（整机批号）。**

深圳本地分支两条通道都有：

- 通道 A：`Lot.LotSN = @SN AND LotStatus = '1'`
- 通道 B：`DataChainAssembly.CollectSN = @SN` 或 `LIKE '@SN/%'`，限定采集项名

越南 / 墨西哥走 `OPENQUERY(链路, 'EXEC …SnBatchQuery_Remote …')`，远端那份脚本只写了通道 B。
所以整机批号在深圳查得到、在越南/墨西哥查不到。

排除项（都查过）：

| 怀疑 | 结论 |
|---|---|
| 勾选没生效 | 页面件 `SnBatchChkMX` 是 B 型、默认 `0`；`SnBatchRunQuery` 的 `TxnParameter` 三个勾选值都传了 |
| 跨站总闸没开 | `[SN Batch Query Sites]` = `深圳,越南,墨西哥` |
| 链接服务器不在 | `sys.servers` 有 `10.250.9.38`、`10.254.2.39` |
| 上一轮优化改坏 | 板 SN 走墨西哥照常命中（1.77 秒），11:06 之后日志 0 条 |
| 远端 7357 | 不是，日志无新记录 |

实证（总装正式库直连，只勾墨西哥）：

| SN | 修复前 | 墨西哥库实际 |
|---|---|---|
| `515C55860M67002X` | 命中 | — |
| `LMTC19BC3504257` | 未查到 | `Lot.LotSN` 有，`LotStatus='1'`，`LOT2004AVW2X` |
| `LMTC19BC3305650` | 未查到 | `Lot.LotSN` 有，`LotStatus='1'`，`LOT2004AU808` |

## 改了什么

`proc/SnBatchQuery_Remote.sql`：两条通道合成**一条**动态 SQL，`UNION ALL` 后按输入 SN 分组取一个批号。

- 通道 A 的排序键前缀 `N'0'`，通道 B 前缀 `N'1'` → 同一个 SN 两条都命中时取通道 A 的批号，**一个 SN 仍只锁一个批号**（首发即止口径不变）。
- 通道 B 内部仍按「采集值前缀 = 输入 SN」分组、`MIN(时间23位 + LotId12位)` 取最早一条。
- 唯一出口仍是文件末尾那个 SELECT（7357 的修法没动）。

## 踩到的坑：11514（动态 SQL 的元数据探测）

第一次改成了两条 `EXEC sys.sp_executesql`，深圳侧 `OPENQUERY` 立刻整站报：

```
11514 无法确定元数据，因为过程“SnBatchQuery_Remote”中的语句“EXEC sys.sp_executesql @Sql”包含动态 SQL。
      请考虑使用 WITH RESULT SETS 子句显式描述结果集。
```

第二次改成一条、但写成裸 `EXEC sys.sp_executesql @Sql, N'@Item …'`（动态 SQL 里自己 `INSERT INTO @HitLot`）——**还是 11514**。

**能用的写法只有原来那种**：动态 SQL 本身是 `SELECT`，外面包一层

```sql
INSERT INTO @HitLot (InputSN, LotId)
EXEC sys.sp_executesql @Sql, N'@Item NVARCHAR(100)', @Item = @ItemName;
```

`INSERT … EXEC` 会把动态 SQL 的结果集吃掉，OPENQUERY 侧不需要描述它。**以后改远端过程，动态 SQL 一律保持这个形状。**

> 排查时还撞到过 3930「当前事务不能提交…」：那是测试脚本用了隐式事务，事务被远端错误拖成不可提交，
> 内层 CATCH 写日志也跟着回滚，所以 `SqlProcedureIssueLog` 里当时看不到真错误。
> **验证这类问题时用 autocommit 连接**，否则真错误号会被吞掉。

## 部署

| 环境 | 结果 |
|---|---|
| mexico-mes-prod | DryRun 2 批 ok → `committed`（中间版本 2 次，最终版 1 次） |
| vietnam-mes-prod | `committed`（同一份脚本） |

回退：`proc/backup/SnBatchQuery_Remote.{vietnam,mexico}-mes-prod.old.sql` 用 `scripts/sql_put.py` 重发。

## 回归（总装正式库，autocommit 直连，2026-12-04）

| 用例 | 结果 |
|---|---|
| 只勾墨西哥：板 SN + 2 条整机批号 | **3 条全部命中**，订单号/数量/线体/批号都有值，0.78 秒 |
| 三站全勾：深圳 + 墨西哥 + 越南各 1 条 + 1 条不存在 + 1 条重复 SN | 4 行齐全，站点标签正确，重复 SN 只出一行，`NOTEXIST0001` 为「未查到」，2.95 秒 —— 首发即止没被破坏 |
| 只勾越南：越南板 SN + 墨西哥整机批号 | 越南命中；墨西哥那条「未查到」（没勾墨西哥，符合预期），0.59 秒 |
| 只勾深圳：深圳板 SN + 墨西哥整机批号 | 深圳命中；另一条「未查到」，0.57 秒 |

`SqlProcedureIssueLog` 在最终版部署后**无新记录**（最新两条 12:31、12:32 的 11514 是中间版本留下的）。

## 待确认

1. ~~越南的整机批号口径没单独验~~ —— ✅ **2026-12-04 已验**：`sample_lot_300_明细.xlsx` 里越南 100 个整机批号，只勾越南、分 2 批（每批 50）跑，**100/100 命中**，3.11 秒，日志无新记录。
2. ~~客户端实测~~ —— ✅ 2026-12-04 用户实测通过，服务端零报错。
3. ~~远端过程归属~~ —— **已确认（2026-12-04）：三个库都由 OrBit 侧维护，不分地区**，`SnBatchQuery_Remote` 长期留在越南/墨西哥库。
4. ~~测试库 `zongzhuang-mes-test` 未同步~~ —— ✅ 2026-12-04 已同步（过程 / 页面件 / ObjectScript），总闸 `深圳`，勾选框与总闸取交集后不发跨库 SQL。
