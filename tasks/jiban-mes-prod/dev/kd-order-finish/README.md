# KDYN 订单完成状态与配载拉取

基板正式库 `jiban-mes-prod` / `OrBitXIZC`，插件 `KDYN`「国外CKD订单」（`Plugin Standard.dll`，元对象 `MTD1000000LI`）。

## 2026-11-20 修复：柜号为空时配载被丢弃

**现象**：`JB2026111319-1` 点「手动同步数据」后，配载数仍为 0。

**原因**：`KDOrderLoadedPull` 远端条件 `ISNULL(c.ContainerSN,'') <> ''` 只取已生成正式柜号的配载。该单货柜 `CIFD00000PUV` 只有预柜号 `40HQCNTR26111900001`、柜号 `40HQCNTR261119/1`，`ContainerSN` 为空串，整单 126 条配载被过滤。

**改动**（`KDOrderLoadedPull_FixEmptyContainerSN.sql`）：

- 去掉 `ContainerSN` 非空过滤，草稿柜/未挂柜号的配载也计入已装柜数量。
- `Container` 字段依次取 `ContainerSN` → `ContainerNumber` → `ContainerPreSN`。
- 增量拉取、`CIT`/`JDB` 前缀清理、`MERGE` 口径不变。

**部署**：已通过 `scripts/proc_sql.ps1` 在正式库执行 `ALTER PROCEDURE`。

**回滚**：`KDOrderLoadedPull.rollback.sql`（部署前定义）。

## 验证

新口径下该单可拉取：

| 项目 | 值 |
|---|---:|
| 配载明细 | 126 行 |
| RealQty 合计 | 28,395,233 |
| 包装数（`KDMOItem.IssuedQty`） | 28,395,233 |

同步后按「包装数 = 配载数 > 0」自动置 `IsManualFinish=1`。同柜订单 `JB2026110914-1`、`JB2026102609-1` 也会一起满足完成条件；其余未完成订单数量仍不等，不受影响。

## 配载差异子页

挂在散件订单 `KDOrderInfo`（`MTD1000000LI`）下，不新建插件。打开一张订单后，`KDOrderLoadDiffTreeView` 用 `@I_ParentPKId` 取这张单。包装数不等于配载数时按货柜行显示；两边相等时列表是空的。不写保存和删除。

脚本在 `proc/`。元对象由同名表 `KDOrderLoadDiff` 走 `SysObjectDoMethod` 生成，字段组 `KDOrderLoadDiff Default Group`。2026-11-27 已挂到基板正式，元对象 `MTD1000002F3`，父级散件订单 `MTD1000000LI`。

## 定时任务（每天 02:00）

编排：`基板_CKD订单配载同步_2612020135.bson`（`configId = ESB_FLOW_261202001`，2026-12-02 领的平台流水号）。调用已有 `KDOrderManualSyncDoMethod`。导入前只需把 SQL 节点的「指定数据源」从 `000037` 改成基板正式。说明见 `变更说明.md`。

收尾（导入 → 改数据源 → 启用 → 验证）见 [完成步骤.md](完成步骤.md)。

## 部署工具

```text
.venv/Scripts/python.exe -I scripts/proc_tool.py get|put --source jiban-mes-prod ...
scripts/proc_sql.ps1 -Env jiban-mes-prod -Action get|put -File <路径> [-DryRun]
```

系统 `python` 是 WindowsApps 别名桩（退出码 49），不要用。
