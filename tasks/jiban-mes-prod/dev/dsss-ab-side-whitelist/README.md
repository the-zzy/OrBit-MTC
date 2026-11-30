# DSSS 炉前 AB 面卡控取消（S24 线放行）

库：jiban-mes-prod（正式）。问题背景见 `tasks/jiban-mes-prod/ops/dsss-ab-side-whitelist/README.md`，功能说明见 `tasks/jiban-mes-prod/flow/DSSS/survey.md`。

**状态：2026-11-24 已上正式库，只改了炉前一个过程。**

| 过程 | 页签 | 最终状态 |
|---|---|---|
| `Txn_AOIAutoScan_before` | 炉前自动检查 | AB 面账号卡控整段注释掉（10:15）；上料记录校验放行 AB（10:50） |
| `Txn_AOIAutoScan` | 炉后自动检查 | 同样两项放行：卡控注释 + 上料放行 AB（11:07） |
| `Txn_DCStoveStationScan` | 炉后目检 | 同样两项放行：卡控注释 + 上料放行 AB（11:07） |

现场可以让 S24 线走 AB 面了。

## 背景

S24 线（账号 `SC1224`）跑双面板，上料面别 `AB`，被炉前过程里的 AB 面账号白名单拦住：

```sql
IF @Side = 'AB' AND @I_OrBitUserName NOT IN ( 'SC1227','SC1228','SC1229','SC1230','SC1219','SC1220' )
    SET @I_ReturnMessage = 'ServerMessage:只有27-30线可以选择AB面，请重新选择！！';
```

名单只有 S19/S20/S27~S30 六个线体账号，按**登录账号**判定、不看线别，报错文案里的「27-30线」本身也已过时。S24 线不在名单里，扫不过去。

## 最终改动（三个过程一致）

每个过程都只动两处：AB 面账号卡控整段注释掉、上料记录校验放行 AB。其余逻辑逐字未动（除 `CREATE PROCEDURE` → `ALTER PROCEDURE`）。

```sql
-- 卡控：注释掉，原判断保留为注释
-- IF @Side = 'AB' AND @I_OrBitUserName NOT IN ( ... )
-- BEGIN
--     SET @I_ReturnMessage = 'ServerMessage:只有27-30线可以选择AB面，请重新选择！';
--     RETURN -1;
-- END;

-- 上料记录：放宽面别比较
WHERE   MOId = @MOId AND WorkcenterId = @WorkcenterId AND ( Side = @Side OR Side = 'AB' ) )
```

炉前那段的注释文案里额外留了「放开后由上料记录面别把关」的说明。

## 上料记录校验放行 AB（10:50）

账号卡控取消后，炉前仍然卡在上料记录：这条线的上料记录全部是 `Side='AB'`，页面默认面别是 `A`，匹配不到。校验本身没删，只把面别比较放宽一行：

```sql
-- 改前
WHERE   MOId = @MOId AND WorkcenterId = @WorkcenterId AND Side = @Side )
-- 改后
WHERE   MOId = @MOId AND WorkcenterId = @WorkcenterId AND ( Side = @Side OR Side = 'AB' ) )
```

效果：选 A / AB / B 都能命中 AB 上料记录；该工单该线**没有任何上料记录**时照样拦住。只改这一行，扣料、过站、钢网计时、写入的 `Side` 值全部不变（仍按页面选的面别写）。

> 注意：这条只影响「能不能扫」，不影响「写什么」。页面选 A 时写进去的 `Side` 还是 A。若现场实际做双面，应该选 AB 扫，这样 `DCStoveStationScan.Side`、扣料口径、PCB 72 小时校验才和上料记录一致。

**炉后两个过程没有保留任何改动**：`Txn_AOIAutoScan`（炉后自动检查）、`Txn_DCStoveStationScan`（炉后目检）已按上线前的原定义恢复，白名单和旧文案都回到原样。中间做过的「加 SC1224 + 换文案」也一并回退了。

`Txn_AOIAutoScanBSide_before`（炉前 B 面）里也有一段同名判断，但第 88 行 `IF @Side <> 'B' RETURN -1;` 已经把非 B 面挡掉，`@Side = 'AB'` 到不了那里，是死代码，**没动**。

## 放开后还剩什么把关

AB 面真正的卡口是**上料记录**，不是账号名单：

```sql
IF NOT EXISTS ( SELECT 1 FROM dbo.MOLotOnRecord
                WHERE MOId = @MOId AND WorkcenterId = @WorkcenterId AND Side = @Side )
    SET @I_ReturnMessage = 'ServerMessage:面别[' + @Side + ']不存在对应的上料记录，请重新选择面别！';
```

没有对应面别的上料记录，选 `AB` 一样扫不过去。2026-11-17 至 11-24 全厂只有 S24 线上过 `AB` 面（`MOLotOnRecord` 里 `Side='AB'` 的 96 条全部属于 `WKC1000001J5`），所以取消账号名单没有放开别的线。

其余校验（工单已释放、拼板数、产品条码存在、条码属于该工单、投入数+已扫数不超需求数）全部照旧。

## 文件

| 文件 | 说明 |
|---|---|
| `Txn_AOIAutoScan_before.sql` | 炉前改后定义（卡控注释 + 上料放行 AB） |
| `Txn_AOIAutoScan.sql` | 炉后自动检查改后定义（同两项） |
| `Txn_DCStoveStationScan.sql` | 炉后目检改后定义（同两项） |
| `Txn_AOIAutoScan_before.rollback.sql` | 上线前原定义，回退炉前用 |
| `Txn_AOIAutoScan.rollback.sql` | 上线前原定义，回退炉后用 |
| `Txn_DCStoveStationScan.rollback.sql` | 上线前原定义，回退炉后用 |
| `Txn_AOIAutoScan.rollback-step4.sql` | 11:07 改前的定义（已恢复原样那版） |
| `Txn_DCStoveStationScan.rollback-step4.sql` | 同上 |
| `Txn_AOIAutoScan_before.rollback-step2.sql` | 10:15 之前那一版（名单含 SC1224 + 新文案），备用 |
| `Txn_AOIAutoScan_before.rollback-step3.sql` | 10:15 那版（白名单已注释、上料校验未放宽），回退 10:50 改动用 |
| `Txn_AOIAutoScan.rollback-step2.sql` | 同上（炉后两过程最终回退到了更早的原定义） |
| `Txn_DCStoveStationScan.rollback-step2.sql` | 同上 |

已用 `put --dry-run` 在正式库验证过，能编译、能回滚，再正式执行。回滚件同样先备份再改。

## 上线 / 回滚

```powershell
# 上线炉前
.venv/Scripts/python.exe -I scripts/proc_tool.py put --source jiban-mes-prod `
  --file tasks/jiban-mes-prod/dev/dsss-ab-side-whitelist/Txn_AOIAutoScan_before.sql `
  --name Txn_AOIAutoScan_before --dry-run

# 回退炉前（把 rollback.sql 里的 CREATE 改成 ALTER 再 put）
```

确认生效：

```sql
SELECT RTRIM(o.name) AS ProcName, o.modify_date,
       CASE WHEN CHARINDEX(CHAR(10)+'    IF @Side = '+CHAR(39)+'AB'+CHAR(39), m.definition) > 0
                 OR CHARINDEX(CHAR(10)+CHAR(9)+'IF @Side = '+CHAR(39)+'AB'+CHAR(39), m.definition) > 0
            THEN '还有生效的 AB 账号卡控' ELSE 'AB 账号卡控已注释' END AS LiveChk
FROM sys.objects o JOIN sys.sql_modules m ON m.object_id = o.object_id
WHERE o.name IN ('Txn_AOIAutoScan_before','Txn_AOIAutoScan','Txn_DCStoveStationScan');
```

## 上线后怎么验

1. S24 线用 `SC1224` 登录，DSSS 炉前自动检查，工单 `1011283209`，面别 `AB`，扫 `1011283209-00526` —— 不应再报「只有27-30线」。
2. 随便找一条没有 AB 上料记录的线，选 `AB` 面扫 —— 应报「面别[AB]不存在对应的上料记录，请重新选择面别！」，确认没有放开成谁都行。
3. 炉后自动检查、炉后目检两个页签同样不再受账号白名单限制，选 A/AB/B 都能命中 AB 上料记录。
4. `A` 面和 `B` 面行为不受影响。

## 遗留

AB 面这道过了之后，过程下一步查 `Lot.LotSN = '1011283209-00526'`。`Lot` 是 P0 表（1.47 亿行 / 58 GB），未授权直查，**条码在 `Lot` 里是短码还是长码 `5JB0302083002M01/1011283209-00526` 还没验证**。若上线后改报「产品条码 [xxx] 不存在11!」，问题在这里，不在本次改动范围。

> 测试库 `jiban-mes-test` 编译不过炉前那个过程：测试库表结构比正式库旧，引用了不存在的列 `Qty`（`Invalid column name 'Qty'`），所以验证只能落在正式库的 dry-run 上。
