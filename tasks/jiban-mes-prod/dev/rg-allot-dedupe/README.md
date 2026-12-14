# 瑞谷调拨单重复创建 → 来料点收报「批号所在的送货单未定义」

2026-12-12 · 基板正式 `jiban-mes-prod`（172.16.9.111 / OrBitXIZC）

## 现象

PDA「VEDD 来料点收」扫描批号 `RSZD06300000477816/17`（调拨单 `DB2612110006`）：

```
批号所在的送货单未定义!rszd06300000477817
```

出处：`PDA_DeliveryReceiveWMS` 第 812 行（批号分支）/ 690 行（箱号分支）——

```sql
IF EXISTS (SELECT 1 FROM dbo.VendorDeliveryItem a
           JOIN dbo.VendorDeliveryItemLot b ON b.VendorDeliveryItemId = a.VendorDeliveryItemId
           WHERE b.LotSN = @BoxOrLotSN AND ISNULL(a.vendordeliveryresid,'') = '')
```

`runmonitor`、`VDRSItemLotLog` 里都有本次扫描记录（用户 `SUR1000004LY`），确认页面连的是基板库；总装库里的同名单据只是同步副本。

## 根因

1. `PDA_DeliveryOrederMark` 在 11:01:31 被连续触发两次，两次都通过 `NOT EXISTS`，各调用一次 `Sync_CopyProductAllotData`；
2. `Sync_CopyProductAllotData` 无锁、无唯一约束，两次执行各生成一个头：
   - `VDD10001N09O`（先，后来挂上送货单定义 `VDRS00008KNY`）
   - `VDD10001N09P`（后，无定义）
3. 后一次执行还会「按 LotSN 删除已有批号再重插」，把已挂在 O 行下的两个批号挪到了 P 行；
4. 「送货单定义」流程 `UPDATE VendorDelivery SET Status='10' WHERE VendorDeliveryId=@VendorDeliveryId`，只取一条头（O），只回写 O 的 `VendorDeliveryItem`，于是 O 有定义没批号、P 有批号没定义，点收必然报「未定义」。

10 月以来基板同名单号重复 11 个（3 个三重），均为同一模式。

## 数据修复（已执行，见 `fix-data.sql`）

- 两个批号改挂到 O 行 `VDI10026UYZG`，补 `VendorDeliveryResid/VendorDeliveryResItemid = VDRS00008KNY / VDRI0000LFQM`；
- 重复头 P（`VDD10001N09P`）及其行 `DeleteFlag='X'` 作废。

修复后：`DB2612110006` 只剩一个有效头 O，行上有定义、2 个批号（2500+2226=4726，与定义数量一致），可正常点收。

## 过程修改（`Sync_CopyProductAllotData`）

已发布到基板正式，sha256 `e631e1887af67cafd8fc1de1074bd1dda0e680634b9a8195d976c37e5c3e56ed`。

1. **批号不再搬移**：去掉「按 LotSN 删除已有批号」和备份插入；批号插入改为 `NOT EXISTS` 只补插库中不存在的（已作废 `DeleteFlag='X'/'1'` 的允许重插）。
2. **并发去重**：头插入时间记入 `@CreateDate`；全部插入完成后检查同单号是否存在更早的有效头（`CreateDate` 更早，或同时间 ID 更小），若是则删除本次自己建的头/行/批号并返回「已存在，本次重复同步已回退」。
3. 未使用事务或锁（按现场要求）；由于每条 INSERT 自动提交，后完成的执行一定能看到先完成的头，最迟者自删，保证只留一条。

## 回滚

- 旧版过程：`Sync_CopyProductAllotData.rollback.sql`（按修改点逆向还原，语义一致，仅个别空白字符与原始拉取文件不同）。
- 上线版：`Sync_CopyProductAllotData.dedupe.sql`。
- 回滚方式：管理员档用 `procedure_update(name='Sync_CopyProductAllotData', sql_file='tasks/jiban-mes-prod/dev/rg-allot-dedupe/Sync_CopyProductAllotData.rollback.sql')`。

## 待办 / 验证

- [x] 数据修复 + 重复头作废
- [x] 过程去重上线
- [ ] 现场用 `VDRS00008KNY` 复扫两个批号，确认能点收
- [ ] 观察后续 `DB%` 调拨单是否还会出现双头

## 现场跟踪（2026-12-12 16:2x）

- 最后一条扫描记录仍是 11:02:55 的报错，之后现场没有复扫。
- 16:0x 之后，旧的送货单定义 `VDRS00008KNY` 及其定义行被撤销/删除：`VendorDeliveryRes`、`Vendordeliveryresitem` 已无记录，头 O 状态回 `00`，行和批号的 `VendorDeliveryResid` 被清空。当前该调拨单处于「未定义」状态。
- 修复成果仍在：`DB2612110006` 只有一个有效头 `VDD10001N09O`，两个批号挂在该头的行 `VDI10026UYZG` 上（`IsReceiveScan=0`）。
- 下一步：现场在「送货单定义」重新扫 `@@2DB2612110006` 生成点收单，再扫两个批号；预期可正常点收。
- 去重逻辑尚未被触发：11:10 之后没有新的 `DB%` 调拨单，`VendorDelivery` 无新增双头。
- [x] 总装库同步副本同样处理（2026-12-12）：两个批号 `TDIL001APK5A/B` 改挂到 `THD10001N09O` 的 `TDI10026UYZG`，重复头 `THD10001N09P` 及其行作废；总装库没有对应的 `VendorDeliveryRes` 定义，行上 `vendordeliveryresid` 保持为空
