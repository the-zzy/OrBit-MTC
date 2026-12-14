# 总装 3D 温湿度看板：停用 3 台 1weilian TV 仓库设备（2026-12-11）

目标库：总装 MES 正式 `zongzhuang-mes-prod`（OrBitXIZC @ 172.16.8.31）

## 需求

用户看板上圈了 3 个橙色（掉线）方块，要求「取消激活」。截图提示为「三层 TV3楼仓库 掉线」，
红框圈住的是 3/4/5 楼右翼同一列的三个方块。

## 定位过程

1. 放大截图红框区域，确认是 3 个橙色方块，纵向排列在同一列（3/4/5 楼右翼第 1 格）。
2. 对照现网过程 `dbo.WebAPI_THKanbanFlash`（已拉取到 `var/procs/zongzhuang-mes-prod/WebAPI_THKanbanFlash.sql`）：
   - 挂点条件：`IsActivity = 1 AND IsCancel = 0`，二维读基板库，其余楼层读总装本库；
   - 3/4/5 楼 `n = 6`、`lc = 3`，`bid = pos <= lc ? n - pos + 1 : pos - lc`
     ⇒ `LocationNo = 4` → `bid = 1` = 右翼最内一格（3/4/5 楼三台设备同一列）；
   - 状态 `noday`（掉线，橙 `#fb923c`）= 今天没有数据或温度解析为 NULL。
3. 查台账 `dbo.TemperatureDevice` 全部 25 行，按楼层 + 槽位比对，只有下面 3 行同时满足
   「3/4/5 楼 + LocationNo=4 + 今天无数据 + 橙色」：

| SN | Platform | Floor | LocationNo | Location | 最后一条数据 |
|---|---|---:|---:|---|---|
| C002202076A0 | 1weilian | 3 | 4 | TV3楼仓库 | 2026-11-09 14:49:00 |
| C0022020768F | 1weilian | 4 | 4 | TV4楼仓库 | 2026-11-09 14:44:00 |
| C00220207679 | 1weilian | 5 | 4 | TV5楼仓库 | 2026-11-09 14:40:00 |

三台都是 1weilian（易维联）平台，2026-11-09 起就没再推数，与
[tasks/zongzhuang-mes-prod/ops/th-kanban-offline-devices/README.md](../th-kanban-offline-devices/README.md)
的排查结论一致。

## 变更内容

「取消激活」= 台账 `IsActivity` 置 0（停用，保留记录和历史数据）。只改台账，不动过程、不删数据。

| SN | 变更前 | 变更后 |
|---|---|---|
| C002202076A0 | IsActivity=1, IsCancel=0 | IsActivity=0, IsCancel=0 |
| C0022020768F | IsActivity=1, IsCancel=0 | IsActivity=0, IsCancel=0 |
| C00220207679 | IsActivity=1, IsCancel=0 | IsActivity=0, IsCancel=0 |

`ModifyDate` 一律写 2026-12-11 11:43:11（库内 `GETDATE()` 实测值）。

执行方式：库 MCP `table_update`（单表 3 行 UPDATE，带 `IsActivity=1 AND IsCancel=0` 守卫），每行 affectedRows=1。

## 影响面

1. **看板**（`dbo.WebAPI_THKanbanFlash`）：3 台不再进房间台账，总房间数 37 → 34，掉线 13 → 10；
   3/4/5 楼右翼那三格变灰（设计格 `__RC__` 仍画 6 格，空格状态码 0 = 灰，不塌楼层）。
   首次选中房间索引 `__AI__` 取 `min(4, 房间数-1)`，房间数变小不会越界。
2. **拉数**（`dbo.APIBP_1weilianHistoryPull`）：取数条件同样是 `IsActivity=1 AND IsCancel=0 AND Platform='1weilian'`，
   这三台不再参与易维联拉数；历史明细 `TemperatureDeviceData` 行保留不动。
   注：停用后 `Platform='1weilian' AND IsActivity=1` 的启用设备为 0 台，
   该过程下次编排会走「台账没有 Platform=1weilian 的启用设备，无需拉取」分支并 `RETURN -1`
   （正常提示，不是报错）。
3. **插件台账**（TPDD 温湿度数据查询）：设备列表仍可见这 3 行，IsActivity 显示为停用。

## 回滚

`rollback/restore-tv-warehouses.sql`：把 3 行 `IsActivity` 改回 1（守卫 `IsActivity=0 AND IsCancel=0`）。

## 验证

发布后只读核对（`zongzhuang-mes-prod`）：

| SN | Platform | Floor | LocationNo | Location | IsActivity | IsCancel | ModifyDate |
|---|---|---:|---:|---|---|---|---|
| C002202076A0 | 1weilian | 3 | 4 | TV3楼仓库 | 0 | 0 | 2026-12-11 11:43:11 |
| C0022020768F | 1weilian | 4 | 4 | TV4楼仓库 | 0 | 0 | 2026-12-11 11:43:11 |
| C00220207679 | 1weilian | 5 | 4 | TV5楼仓库 | 0 | 0 | 2026-12-11 11:43:11 |

总装本库设计楼层启用设备数：24 → 21。

## 未做 / 待确认

- 未删历史数据、未动 `TemperatureDeviceData` / `TemperatureDeviceDataWarn`。
- 未验证看板页面刷新后的实际渲染（未开浏览器截图核对），数字为按现网过程口径推算。
- 三台设备的物理拆除/重新上线由现场决定；若后续要恢复，重新激活并确认易维联侧推数恢复。
