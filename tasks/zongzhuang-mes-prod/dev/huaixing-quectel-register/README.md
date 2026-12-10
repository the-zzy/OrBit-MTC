# 需求10 · 怀兴（移远）3 台新设备登记进总装 TPDD 台账

目标库：总装 MES 正式 `zongzhuang-mes-prod`（OrBitXIZC @ 172.16.8.31）
状态：**已上线**（2026-12-10，发布编号 `ddf7c0dea7be4ddf9c5ad1a53e7d95b9`，released），发布后只读核对通过

## 登记内容

| SN（= deviceKey） | DeviceName | Floor | LocationNo | Location | Platform | SupplierDeviceType |
|---|---|---:|---:|---|---|---|
| 2CC68283E7CB | HD-9W_E7CB | -1 | 3 | 光学模组仓3 | quectel | HD-9W |
| 2CC68283E7D5 | HD-9W_E7D5 | -1 | 4 | 光学模组仓4 | quectel | HD-9W |
| 2CC68283E684 | HD-9W_E684 | -1 | 5 | 光学模组仓5 | quectel | HD-9W |

## 槽位口径（用户口径：负一楼右边三个）

看板 `dbo.WebAPI_THKanbanFlash` 负一层设计格 `n = 5`，`bid = pos<=2 ? n-pos+1 : pos-2`：

| LocationNo | bid | @Slot 坐标 x | 位置 |
|---:|---:|---:|---|
| 1（已占 光学模组仓1） | 5 | 296.9 | 左 |
| 2（已占 光学模组仓2） | 4 | 346.0 | 左 |
| **3** | 1 | 789.5 | **右** |
| **4** | 2 | 838.6 | **右** |
| **5** | 3 | 887.7 | **右** |

⇒ 负一层右侧三格 = LocationNo 3/4/5，与现有两台不冲突。
（负一层另有一行 `C0022020767B` TH4xW，`IsActivity=0`、`LocationNo=NULL`，不占槽位。）

## 为什么不用改拉取过程

三台都是 `productKey = p11zM5`（HD-9W兆驰），与 `SysParameter [TH Monitor QuecProductKey] = p11zM5` 一致。
`dbo.APIBP_QuectelEnvPull` 按台账 `Platform='quectel' AND IsActivity=1 AND IsCancel=0` 取设备、
统一用这一个 productKey 去网关取数 ⇒ 登记后下一轮编排即可拉到数。
（WT308W `p11xUW` 那 4 台才需要改过程，本批不涉及。）

## 交付文件

| 文件 | 作用 |
|---|---|
| `sql/01-register-3-quectel-devices.sql` | 登记脚本：3 行 INSERT，按 SN `NOT EXISTS` 幂等，`SysPKId` 走 `SysGetObjectPKId` 取号 |
| `sql/01-register-3-quectel-devices-rollback.sql` | 回滚：按 3 个固定 SN + `Platform='quectel'` 精确删除（不动已写入的历史数据） |

语法验证：`validate_sql_parse`（`zongzhuang-mes-test`）**通过**。

## 发布前基线（2026-12-10 只读核对）

- 负一层现有 3 行：`3C1ACCF238E9`(pos 1)、`3C1ACCF238D6`(pos 2)、`C0022020767B`(pos NULL，停用)
- 三个 SN 在台账里都不存在
- 码表父节点 `URC1000003T0` 下已有 `HD-9W`，本批不动码表
- `TemperatureDeviceData` 里 `2CC68283%` 零行

## 发布记录

| 时间 | 库 | 发布编号 | 状态 |
|---|---|---|---|
| 2026-12-10 14:22 | 总装正式 `zongzhuang-mes-prod` | `ddf7c0dea7be4ddf9c5ad1a53e7d95b9` | released |

发布后核对（`Floor = -1` 共 6 行）：

| SN | DeviceName | LocationNo | Location | Platform | SysPKId |
|---|---|---:|---|---|---|
| 3C1ACCF238E9 | HD-9W_38E9 | 1 | 光学模组仓1 | quectel | TEMP000000RY |
| 3C1ACCF238D6 | HD-9W_38D6 | 2 | 光学模组仓2 | quectel | TEMP000000RX |
| **2CC68283E7CB** | HD-9W_E7CB | **3** | 光学模组仓3 | quectel | TEMP000000S9 |
| **2CC68283E7D5** | HD-9W_E7D5 | **4** | 光学模组仓4 | quectel | TEMP000000SA |
| **2CC68283E684** | HD-9W_E684 | **5** | 光学模组仓5 | quectel | TEMP000000SB |
| C0022020767B | TH4xW | NULL | -1 层右侧 | 1weilian | TEMP000000S0（停用，不占槽） |

三行 `IsActivity=1`、`IsCancel=0`、`SupplierDeviceType='HD-9W'`，既有行未动。

## 历史数据补齐（2026-12-10）

`sql/02-backfill-3-devices-history.sql`，发布编号 `10806a1edd2a41e6ae746d936e34be44`（released）。

**为什么要补**：`APIBP_QuectelEnvPull` 落库时按 `[TH Monitor QuecWindowMinutes]`（1440 = 24 小时）过滤
`s.RecordDate >= @BeginTime`，窗口**不可入参覆盖**、只读 SysParameter。
平台侧实测（12-10 14:25）：E7CB 21 条、E7D5 6 条全在 24 小时内；**E684 27 条里有 5 条超过 24 小时**
（最早 12-08 16:22），默认窗口拉不到。

**怎么补**：脚本读出窗口原值 → 临时改成 4320（72 小时）→ 逐台 `EXEC APIBP_QuectelEnvPull @I_DeviceKey=...`
（只拉这 3 台，不动既有 38D6/38E9）→ **恢复窗口原值** → 末尾 SELECT 核对。
过程任何失败都是 `RETURN -1` 不 RAISERROR，不会中断本批，恢复步骤一定执行。

**发布后核对**：

| SN | 行数 | 最早 RecordDate | 最晚 RecordDate |
|---|---:|---|---|
| 2CC68283E684 | 27 | 2026-12-08 16:22:11 | 2026-12-10 14:24:50 |
| 2CC68283E7CB | 21 | 2026-12-10 11:21:54 | 2026-12-10 14:25:06 |
| 2CC68283E7D5 | 6 | 2026-12-10 10:57:17 | 2026-12-10 11:14:40 |

合计 54 行，与平台侧条数（27 / 21 / 6）**完全一致**；温湿度解析正常（如 E684 首条 27.2℃ / 66.4%）。
`[TH Monitor QuecWindowMinutes]` 已恢复为 **1440**。
`TemperatureDeviceDataWarn` 这 3 台 0 行（无告警状态变化）。

回滚：`sql/02-backfill-3-devices-history-rollback.sql`（按 3 个 SN 删这两张表的行；这 3 台本批之前是 0 行）。

## 第二批：登记剩余 9 台 + 看板 3/4/5 楼扩到 6 格（2026-12-10）

发布编号 `b7a64d36bd7941748905f99485da3a5d`（released）。客户设备清单（`MTC-C-1001~1009`）对应的 9 台
全部登记进总装台账；口径：**A1/A2/A3 在右、A4/A5/A6 在左**，房间名去掉楼层，两个 A1 统一叫「A1 仓库」（2026-12-10 06 号脚本由「仓库A1」改名，与 A2 上料组 / A3 恒温房 / A4 仓库办公区 格式一致）。

| 楼层 | 槽位 | 房间 | deviceKey | 资产号 |
|---:|---:|---|---|---|
| 3 | 5 | A1 仓库 | 2CC68283E5FD | MTC-C-1003 |
| 3 | 6 | A2 上料组 | 2CC68283E96F | MTC-C-1006 |
| 4 | 3 | A4 仓库办公区 | 2CC68283E73F | MTC-C-1008 |
| 4 | 5 | A1 仓库 | 2CC68283E5F9 | MTC-C-1002 |
| 4 | 6 | A2 上料组 | 2CC68283E9FF | MTC-C-1005 |
| 5 | 3 | A4 仓库办公区 | 2CC68283E65C | MTC-C-1007 |
| 5 | 5 | A2 仓库办公区 | 2CC68283EC9F | MTC-C-1001 |
| 5 | 6 | A2 上料组 | 2CC68283E689 | MTC-C-1004 |
| 7 | 2 | A3 恒温房 | 2CC68283E664 | MTC-C-1009 |

同时把 3 台现有 TV 仓库（`C002202076A0` / `C0022020768F` / `C00220207679`）的 `LocationNo` 由 **3 改为 4**
—— 扩到 6 格后 pos3 变成左翼，挪到 pos4 才能保持在右边，也给 A4 腾出左翼位置。

### 看板扩格（`sql/04-WebAPI_THKanbanFlash-floor6.sql`）

3/4/5 楼由 4 格（2 右 + 2 左）扩到 **6 格（3 右 + 3 左）**，五处改动：
挂点上限 `LocationNo BETWEEN 1 AND n`、房间台账 design n、`@Slot` 锚点表（各 4 行 → 各 6 行）、
`__RC__` 设计格数组、`__STAT__` 方块场设计格数。其余楼层（-2/-1/1/2/7）与前端骨架不动。

槽位与左右翼的换算（n=6）：`bid = pos<=3 ? 6-pos+1 : pos-3`
⇒ **pos 1/2/3 = 左翼（bid 6/5/4），pos 4/5/6 = 右翼（bid 1/2/3）**。

`@Slot` 新坐标按前端 `room()` 公式重算（与既有锚点同一口径：锚点 = 方块顶面质心 + (0, 7.1)）：

| 楼层 | 右翼 bid1/2/3（x） | 左翼 bid4/5/6（x） |
|---|---|---|
| 3 | 789.5 / 838.6 / 887.7 | 370.6 / 321.5 / 272.4 |
| 4 | 789.5 / 838.6 / 887.7 | 370.6 / 321.5 / 272.4 |
| 5 | 789.5 / 838.6 / 887.7 | 370.6 / 321.5 / 272.4 |

### 发布后核对（只读）

- 3/4/5/7 楼共 **17 行**，槽位无重复：3 楼 1/4/5/6、4 楼 1/2/3/4/5/6、5 楼 1/2/3/4/5/6、7 楼 2
- `WebAPI_THKanbanFlash` `modify_date` = 2026-12-10 15:42，四处标记（`(3,6,272.4,326.9)`、上限 6、`__RC__` 6、`__STAT__` 6）全部命中

### 回滚顺序

**先 `rollback/03-…`（台账），再 `rollback/04-…`（看板）** —— 反了的话，看板回到 4 格会把 pos 5/6 的房间过滤掉。

## 第二批历史数据补齐（2026-12-10）

`sql/05-backfill-9-devices-history.sql`，发布编号 `ad943a57f27e49c0b3ba36e74bab630a`（released）。

第二批 9 台 15:42 登记后，15:50 / 16:10 两轮常态编排已把 24 小时内的数据拉进来，
但 `APIBP_QuectelEnvPull` 的窗口（`[TH Monitor QuecWindowMinutes]`=1440）**不可入参覆盖**，
超过 24 小时的记录拉不到。脚本临时把窗口放大到 4320（72 小时）逐台补拉，再恢复原值。

**发布后核对**：

| SN | 补前 | 补后 | 最早 RecordDate |
|---|---:|---:|---|
| 2CC68283E5F9 | 18 | **20** | 2026-12-09 14:32:18 |
| 2CC68283E5FD | 12 | **15** | 2026-12-09 13:57:17 |
| 2CC68283E65C | 2 | **5** | 2026-12-09 14:35:31 |
| 2CC68283E664 | 2 | **4** | 2026-12-09 15:15:22 |
| 2CC68283E689 | 4 | **6** | 2026-12-09 14:22:49 |
| 2CC68283E96F | 2 | **4** | 2026-12-09 14:41:20 |
| 2CC68283E9FF | 3 | **5** | 2026-12-09 14:43:59 |
| 2CC68283EC9F | 163 | **166** | 2026-12-09 11:29:18 |
| 2CC68283E73F | 0 | 0 | —（平台侧无数据，无可补） |

合计新增 **19 行**，与平台侧实测的「超过 24 小时」条数（2+3+2+2+3+3+2+2）一致；
`[TH Monitor QuecWindowMinutes]` 已恢复为 **1440**。

回滚：`rollback/05-backfill-9-devices-history-rollback.sql`（按 9 个 SN 删两张表的行；
⚠️ 会连常态编排写入的行一起删，无法只删补拉部分）。

## 第三批：-1 楼改 2 左 + 4 右（看板骨架改造）· 2026-12-10

**目标**：消掉 -1 楼左翼那格空房间。根因是看板骨架里左右翼格数写死为
`floor(n/2)` / `n - floor(n/2)`，做不出「2 左 + 4 右」（左=2 只可能是 n=4/5，那时右只有 2/3）。
本次把**左翼格数改成独立数据位 `__LC__`**（0 = 回退 `floor(n/2)`，其余楼层行为不变），
只把 -1 楼设成 `n=6 / 左 2 / 右 4`。

### 改动内容

| 文件 | 类别 | 内容 |
|---|---|---|
| `sql/15-reslot-floor-1-leftcount.sql` | 表-修改 | -1 楼右翼四台槽位顺延：E954 pos 7→6、E684 6→5、E7D5 5→4、E7CB 4→3；左翼两台不动 |
| `sql/13-WebAPI_THKanbanFlash-leftcount.sql` | 存储过程-修改 | 总装看板：骨架加 `LEFT_COUNTS=__LC__`、K/D 加 `__LC__`（`[0,2,0,0,0,0,0,0]`）、bid 换算改按 lc、-1 楼 n 7→6、@Slot -1 楼 7 行→6 行、`__RC__`/`__STAT__` -1 楼 7→6 且 p 换算按 lc |
| `tasks/jiban-mes-prod/dev/th-3d-kanban-plcm/sql/07-…`、`08-…` | 存储过程-修改 | 基板 Flash / All 同样五处（跨实例读总装 -1 楼，必须同步） |

### -1 楼新的槽位与锚点（n=6，lc=2）

`bid = pos<=lc ? n-pos+1 : pos-lc` ⇒ pos1/2 = 左翼（bid 6/5），pos3/4/5/6 = 右翼（bid 1/2/3/4）

| pos | bid | 房间 | @Slot 锚点 |
|---:|---:|---|---|
| 1 | 6 | 光学模组仓1 | (-1,6,296.9,560.8) |
| 2 | 5 | 光学模组仓2 | (-1,5,346.0,575.7) |
| 3 | 1 | 光学模切车间 | (-1,1,764.9,590.7) |
| 4 | 2 | 光学原材仓 | (-1,2,814.0,575.7) |
| 5 | 3 | 光学印刷车间 | (-1,3,863.1,560.8) |
| 6 | 4 | TV成品滑道线 | (-1,4,912.2,545.8) |

### 已做的验证（发布前）

1. **骨架编解码 round-trip**：补丁后的 JS 重新 LZ 压缩后，用前端同款解码器解回来与补丁后原文**逐字符一致**；
   新 blob 15395 字符（原 15345）。
2. **`node --check`**：补丁后的骨架语法通过。
3. **桩函数实跑**：从补丁后的骨架里抽出 `room()` 与楼层循环实跑，确认 -1 楼 6 块 = 右 4 + 左 2，
   方块原点 x/y 与上表 @Slot 锚点（`x-9.675` / `x+9.725`、`y+18.75`）**完全对得上**；
   其它楼层块数不变（2/3/12/6/6/6/2）。
4. **测试库编译校验**：`scripts/proc_sql.ps1 -Env zongzhuang-mes-test -Action put -DryRun` 通过
   （第一次发布失败就是漏改 `WITH FL(idx, floorv, design)` 的列清单，报 8158；已修）。

### ⚠️ 发布状态：未确认

- 第一次发布（编号 `2e51545b41a8417e8ee217622f9df6e8`）**失败**：`'FL' has more columns than were specified in the column list`（8158），
  已核对**库内未落地**（-1 楼仍是 pos 4/5/6/7，看板过程未变）。
- 修正后重新发起的发布调用**被中断**，是否已执行未确认 —— **发布前请先核一眼**（见「待确认」）。

## 待确认

1. **房间名**：用的是「光学模组仓3/4/5」（沿用现有 1/2 的命名），如与现场不符需改 `Location`（改台账即可，不用重发脚本）。
2. **数据是否进来**：等下一轮 `APIBP_QuectelEnvPull` 编排后查 `TemperatureDeviceData` 里 `2CC68283%` 是否有行。
3. 其余 8 台新设备（`E664`/`E9FF`/`E96F`/`E65C`/`E5F9`/`E689`/`E5FD`/`EC9F`）与 WT308W 4 台是否登记、装在哪 —— 待定。
