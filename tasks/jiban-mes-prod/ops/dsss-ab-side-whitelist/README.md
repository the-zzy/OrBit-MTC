# DSSS 炉前自动检查：S24 线选 AB 面被拦

日期：2026-11-24。库：jiban-mes-prod（正式）。功能说明见 `tasks/jiban-mes-prod/flow/DSSS/survey.md`。

## 现场现象

基板正式环境，DSSS 炉前自动检查页，条码 `5JB0302083002M01/1011283209-00526`（产品 5JB0302083002M01）报错：

> 只有27-30线可以选择AB面，请重新选择！！

## 结论

不是条码问题，是**面别 AB 的放行名单漏了 S24 线**。

「A/B面」选 `AB` 时，过程按**登录账号**放行，不看线别。白名单写死在 4 个存储过程里，只有 6 个线体账号：`SC1219 SC1220 SC1227 SC1228 SC1229 SC1230`（对应 S19、S20、S27~S30 线）。

S24 线的线体账号是 `SC1224`，不在名单里，所以 S24 线选 AB 面必被拦。

## 证据

条码 → 工单 → 线别（正式库查证）：

| 事实 | 值 | 出处 |
|---|---|---|
| 条码里的工单号 | `1011283209`（工单号后 10 位） | 条码 `1011283209-00526` |
| 工单 | MOName `001011283209`，MOId `MOD10000KI1E`，产品 `5JB0302083002S01`（PRD10000M2BS），ERP 状态「已释放」 | `MO` |
| 上料线别 | `WKC1000001J5` = `S24`（SMT 24线），设备 `S24_01`，站位 56L/56R/77L… | `MOLotOnRecord` |
| 该工单上料的线 | 只有 `WKC1000001J5`（S24）一条，24 条 Side 为空 + 96 条 Side='AB'，11-23 18:57 至 11-24 06:04 | `MOLotOnRecord` 分组 |
| 标识卡打印线 | Moname `1011283209` 的标识卡记录 WorkCenterName = `S24`，11-23 18:40:46 | `SmtProductionMark` |
| 该工单在该线的上料面别 | `Side = 'AB'`（11-24 06:04 等 96 条，近 7 天只有 S24 上 AB 面） | `MOLotOnRecord` |
| 该线的登录账号 | `SC1224`（唯一在职账号） | `SysUser` |
| AB 面放行条件 | `IF @Side = 'AB' AND @I_OrBitUserName NOT IN ('SC1227','SC1228','SC1229','SC1230','SC1219','SC1220')` → 报「只有27-30线可以选择AB面」 | `Txn_AOIAutoScan_before` 第 122 行 |

同一段判断还存在于 `Txn_AOIAutoScan`、`Txn_DCStoveStationScan`、`Txn_AOIAutoScanBSide_before`（最后一个只有 SC1227~SC1230，连 SC1219/SC1220 都没有，名单本身就不一致）。

工序顺序上，这条判断在过程最前面（条码存在性、工单释放、面别上料记录等校验之前），所以扫什么条码都先撞它。

## 现场操作步骤（不改库）

1. 让 S24 线确认自己用的登录账号是不是 `SC1224`。是 `SC1224` 就必然报这条错。
2. 临时绕法（不推荐、需要生产负责人确认）：改用 `A` 面扫，炉后页再补 B 面 —— 但 S24 上料记录面别是 `AB`，选 `A` 会撞「面别[A]不存在对应的上料记录」，所以这条路走不通。
3. 实际只能走第 4 条：加白名单。

## 修复建议（已按现场要求实施）

改动见 `tasks/jiban-mes-prod/dev/dsss-ab-side-whitelist/`。**最终只改了炉前一个过程**：

- `Txn_AOIAutoScan_before`（炉前自动检查，线上报错的那个）：AB 面账号卡控整段注释掉，原判断以注释保留在原位。
- `Txn_AOIAutoScan`（炉后自动检查）、`Txn_DCStoveStationScan`（炉后目检）：**未改动**，已按上线前原定义恢复，白名单和旧文案都回到原样。
- `Txn_AOIAutoScanBSide_before` 里的同名判断是死代码（前面 `@Side <> 'B'` 已经 return），不动。

2026-11-24 10:15 上正式库。回退用同目录 `Txn_AOIAutoScan_before.rollback.sql`（把 `CREATE` 改成 `ALTER` 再 put）。

长期看，若别处还要放行，更稳的做法是把判断从「登录账号名单」改成「线别」：`@WorkcenterName IN (...)`，线别从 `SysUser.WorkcenterId` 取，账号换人不用再改过程。

## 未闭环

白名单放开后，过程下一步会走 `Lot.LotSN = '1011283209-00526'` 的存在性校验。`Lot` 是 P0 表（1.47 亿行 / 58 GB），本次没有授权直查，**条码在 `Lot` 里到底以什么形态存在（短码 `1011283209-00526` 还是长码 `5JB0302083002M01/1011283209-00526`）还没验证**。如果放开白名单后改报「产品条码 [xxx] 不存在11!」，就是这里。

核对方式（需要逐条授权）：

```sql
SELECT TOP 5 LotId, LotSN, MOId, ProductId, LotStatus, SpecificationId, CreateDate
FROM dbo.Lot WITH (NOLOCK)
WHERE LotSN = '1011283209-00526';
```

`Lot.LotSN` 上有索引 `IX_Lot_V2024_LotSN`，等值条件走 Index Seek，只取 5 行。
