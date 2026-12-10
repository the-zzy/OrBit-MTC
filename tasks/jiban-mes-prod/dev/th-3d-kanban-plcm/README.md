# 基板 3D 温湿度看板：二层第 13 个点挂不上（与总装看板同步改动）

目标环境：基板正式 `jiban-mes-prod`（OrBitXIZC @ 172.16.9.111）
关联总装任务：`tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/`

## 一句话

总装正式库也有一个一模一样的 3D 温湿度看板 `dbo.WebAPI_THKanbanFlash`（两边除取数源外同一份代码）。
本轮把两边的看板**改到完全一致**：基板二层的第 13 个监测点（`C00220207ACB 基板IQC`）现在也能上板，
其余 12 间的布局、坐标、方块状态数组一字未动。

## 为什么是 13

- 基板台账 `dbo.TemperatureDevice` 里 `Floor = 2` 现有 **13 个启用点**（LocationNo 1~13），
  第 13 个 `C00220207ACB 基板IQC` 是 2026-11-06 新增的，有数据（2335 行，最新 2026-12-09 15:17）。
- 看板过程里二层固定 `LocationNo BETWEEN 1 AND 12`、设计格数 `n = 12` ⇒ 第 13 个点被挂在门外，
  两边看板都看不到它。

## 改动（两边同一份，共四处）

| # | 位置 | 改动 | 作用 |
|---|---|---|---|
| 1 | 房间台账·二层 | `LocationNo BETWEEN 1 AND 12` → `13` | 第 13 个点进入挂点候选 |
| 2 | 挂点过滤 | `q.pos BETWEEN 1 AND q.n` → 允许二层 `pos = n + 1` | 多出来的点不占设计格 |
| 3 | bid 换算 | 新增 `v.pos > v.n THEN v.n + 1` 分支 | 第 13 个点单独占 bid=13，**既有 12 间的映射一字未改、不撞号** |
| 4 | `__STAT__` 方块配色 | `JOIN RM rm` 加 `AND rm.localn <= b.b` | 二层 3D 方块状态数组长度与今天一致，不多画格子 |

前端骨架（LZ 压缩的 43 KB echart）**未动**；`__SC__` 3D 楼宇锚点、`__RO__` 右表气泡坐标、
`__C1__` 右表都按原有规则自动容纳新房间。

## 一致性保证

- 三份过程（基板 Flash、基板 All、总装 Flash）改完后**除取数源互换外逐行相同**，
  已用本地快照归一化后 diff 校验（`var/procs/{jiban,zongzhuang}-mes-prod/`）。
- 总装库的 `dbo.WebAPI_THKanbanAll` 是**同义词** → `[172.16.9.111].OrBitXIZC.dbo.WebAPI_THKanbanAll`，
  所以改基板的 All 即等于改总装的 All 入口。
- 总装侧过程本体在总装库自己维护，取数源相反（本库 ↔ 跨实例），改动逐字相同。

## 发布记录

| 时间 | 库 | 过程 | 发布编号 | 状态 |
|---|---|---|---|---|
| 2026-12-09 16:08 | 基板正式 | `dbo.WebAPI_THKanbanFlash` | `f6704fd6a8ed4e498466b0eca62f7dc8` | released |
| 2026-12-09 16:10 | 基板正式 | `dbo.WebAPI_THKanbanAll` | `e7969a8182384343a687f5617758c634` | released |
| 2026-12-09 16:08 | 总装正式 | `dbo.WebAPI_THKanbanFlash` | `14d84bc4874341a4a20542be63a8a009` | released |

发布后核对（查 `sys.objects` + `sys.sql_modules`）：
三处 `modify_date` 均为 2026-12-09 16:08~16:10，且定义里
`BETWEEN 1 AND 13`、`v.pos > v.n THEN v.n + 1`、`rm.localn <= b.b` 三处标记全部命中。

## 交付文件

| 文件 | 作用 |
|---|---|
| `sql/01-WebAPI_THKanbanFlash-floor2-13.sql` | 基板 Flash 改动脚本（发布用） |
| `sql/02-WebAPI_THKanbanAll-floor2-13.sql` | 基板 All 改动脚本（发布用，同时覆盖总装 All 同义词入口） |
| `sql/01-WebAPI_THKanbanFlash-floor2-13-rollback.sql` | 回滚：= 现网原文改 ALTER |
| `sql/02-WebAPI_THKanbanAll-floor2-13-rollback.sql` | 回滚：= 现网原文改 ALTER |

总装侧同名文件在 `tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/sql/04-WebAPI_THKanbanFlash-floor2-13*.sql`。

## 2026-12-10：3/4/5 楼由 4 格扩到 6 格（与总装侧同步）

发布编号 `d36ec0c0bc154623b33c34bf882d372d`（released），基板正式 `jiban-mes-prod`：
`WebAPI_THKanbanFlash`（`sql/03-…`）、`WebAPI_THKanbanAll`（`sql/04-…`）。

**为什么要改**：这两个过程跨实例读**总装**台账的 -2/-1/1/3/4/5/7 楼。总装侧已把 3/4/5 楼扩到 6 格
（`tasks/zongzhuang-mes-prod/dev/huaixing-quectel-register/sql/04-…`，编号 `b7a64d36bd7941748905f99485da3a5d`）
并登记了 pos 5/6 的 9 台怀兴新设备；基板侧不同步的话，这两个入口会把 pos 5/6 的房间过滤掉。
总装库的 `WebAPI_THKanbanAll` 是同义词 → 本库同名过程，改本库即同时生效。

**五处改动**（与总装版逐字相同，只有取数源不同）：房间台账 design n、挂点上限、`@Slot` 锚点表（各 4 行→6 行）、
`__RC__` 设计格数组、`__STAT__` 方块场设计格数，3/4/5 楼一律 4 → 6。
基板自己的二层（floor=2，上限 13）与 -2/-1/1/7 楼不动，前端骨架不动。

**核对**：两个过程 `modify_date` = 2026-12-10 16:09，四处标记（`(3,6,272.4,326.9)`、上限 6、`__RC__` 6、`__STAT__` 6）
全部命中，二层上限 13 保持不变。

**回滚**：`rollback/03-…`、`rollback/04-…`（= 现网原文改 ALTER）。
⚠️ 顺序：先回滚总装台账（`03-register-9-quectel-devices-rollback.sql`），再回滚看板。

## 待确认 / 未完成

1. **画面效果没做视觉验收**：只核了过程定义与数量口径，没在客户端确认第 13 个点的气泡位置。
   现场刷看板时留意右表气泡是否重叠。
2. 二层 3D 方块仍只有 12 个（设计格数没动）⇒ 第 13 个点**只出现在右表列表，不占 3D 楼层格**；
   若要在楼体上也画出来，需要改前端骨架（LZ 压缩段）与 `__SC__` 锚点，属另一单。
3. 看板的温湿度历史仍无新数据（采集链路未恢复），详见
   `tasks/zongzhuang-mes-prod/ops/plc-dust-history-missing/README.md`。
