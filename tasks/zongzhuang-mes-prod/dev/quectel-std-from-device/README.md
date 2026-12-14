# 总装移远（quectel）温湿度：标准值改取设备设定，不再写死

目标库：总装 MES 正式 OrBitXIZC（`zongzhuang-mes-prod` / 172.16.8.31）
对象：`dbo.APIBP_QuectelEnvPull`（现网 modify_date 2026-12-10 19:10:16，定义长度 26579）
来源需求：上一轮《温湿度设备数据准确性核查》里"1 取设备设定的，没有写死"

## 一句话

`APIBP_QuectelEnvPull` 落库时把 `StdTemperature` / `StdHumidity` 写死成 `'18-28℃'` / `'40-70%'`，
而设备（移远 App）每一帧都会上报自己设的上下限。改成从帧里取，取不到才回落到写死值。

## 关键事实：dmData 的 id 映射（实测，非猜测）

用 `probe_dmdata.py` 直连怀兴/移远网关，取设备 `2CC68283E7CB`（光学模切车间）最近 3 帧，
与用户 App 截图（温度上限 25 / 下限 19 / 湿度上限 75 / 下限 45 / 报警开关开 / 报警类型无告警 / 上报时间 10 min）逐项对上：

| dmData id | 帧里的值 | 含义 | 对照 |
|---|---|---|---|
| 1 | 19.1 / 19.2 / 19.4 | 温度（℃） | 实测温度 |
| 2 | 71.4 / 71.3 / 70.5 | 湿度（%RH） | 实测湿度 |
| 4 | 0 | 未知（状态/信号） | — |
| **8** | **25** | **温度上限（℃）** | App「温度上限 25」✔ |
| **9** | **19** | **温度下限（℃）** | App「温度下限 19」✔ |
| **10** | **75** | **湿度上限（%RH）** | App「湿度上限 75」✔ |
| **11** | **45** | **湿度下限（%RH）** | App「湿度下限 45」✔ |
| 12 | True | 温湿度报警开关 | App「开」✔ |
| 13 | 2 | 温度报警类型（2=无告警） | App「无告警」✔（过程已用） |
| 15 | 2 | 湿度报警类型（2=无告警） | App「无告警」✔（过程已用） |
| 16 | 10 | 温度上报时间（min） | App「10 min」✔ |
| 29 | 10 | 另一路上报间隔（min） | — |
| 8002 | 毫秒时间戳 | 设备侧时间 | — |

**结论：设备端上下限每一帧都带着，改成取设备值不需要额外接口、不需要新建配置表。**

## 改法（三处，过程内）

1. **`@Src` 表加 4 列**：`TempHi NVARCHAR(20), TempLo NVARCHAR(20), HumHi NVARCHAR(20), HumLo NVARCHAR(20)`。
2. **帧解析加 4 个取值**（在 `INSERT INTO @Src (...)` 的 SELECT 里，与现有 id=1/2/13/15 同写法）：
   `JSON_VALUE(x.[value], '$.id') = '8' / '9' / '10' / '11'`。
3. **落库时拼标准值**：把现在硬写的 `N'18-28℃'`、`N'40-70%'` 换成按帧值拼：
   - 四个值齐全 → `下限-上限℃` / `下限-上限%`
   - 缺失（老型号/帧里没带）→ 回落到原写死值 `18-28℃` / `40-70%`，**看板行为不变**
   - 数值格式：`25` / `25.0` / `25.00` 统一成 `25` / `25.0`（整数去尾零）

### 格式与解析兼容性（已核对）

- 看板 `dbo.WebAPI_THKanbanFlash` 解析 `StdTemperature`：先找 `~`，没有再找 `-`；
  `T_lo = LEFT(x, sep-1)`、`T_hi = SUBSTRING(x, sep+1, 20)` 去掉 `℃`。
  ⇒ 写成 `19-25℃` / `45-75%` 可直接被解析，与现在的 `18-28℃` 格式一致。
- **下限为负的边界**：`19-25℃` 这种写法遇到负下限（如 `-10-25℃`）会被看板的 `CHARINDEX('-')` 从左边切错。
  处理：下限 < 0 时改用 `~` 分隔（`-10~25℃`），看板优先认 `~`，能正确解析。
  → 分隔符规则：**下限 ≥ 0 用 `-`，下限 < 0 用 `~`**。

## 落地状态

| 项 | 状态 |
|---|---|
| dmData id 映射 | ✅ 实测确认（`probe_dmdata.py`） |
| 现网正文 | ✅ 已拉到 `current/APIBP_QuectelEnvPull.prod.sql`（长度 26579，modify_date 2026-12-10 19:10:16）。<br>注：仓库 `sql/17-quectel-pull-skip-empty.sql`（正文 25796）与 `var/procs` 快照（26172）与现网**正文一致、只是头部注释与 CREATE/ALTER 不同**，逐行 diff 只差注释块 |
| 发布脚本 | ✅ `deploy/APIBP_QuectelEnvPull.std-from-device.sql`（ALTER 全量，30689 字符） |
| 回滚脚本 | ✅ `rollback/APIBP_QuectelEnvPull.std-from-device.rollback.sql`（= 现网原文改 ALTER） |
| 语法校验 | ✅ 改动后定义在本机开发库 `orbit_jiban_local` 成功执行（`CREATE OR ALTER` 装上，再 `ALTER` 更新一次） |
| 逻辑校验 | ✅ 在总装正式库跑了只读 SELECT 验证拼串规则（见下表） |
| 本机同步 | ✅ 本机库 `orbit_jiban_local` 已载入改动后定义，差异记录 id `afd3c1b8a437416290608cb15e2d8c97`，改动前备份 `tasks/workbench/dev/local-jiban-import/backups/APIBP_QuectelEnvPull-20261211T093232301639Z.sql` |
| 过程档案 | ✅ `library/zongzhuang/_procedures/APIBP_QuectelEnvPull.sql` + `index.json` 已登记（status=待发布） |
| **发布正式库** | ✅ **已发布**：总装正式库 `zongzhuang-mes-prod`，编号 `6c0f1bc971924f0ca79fa1a213ce5570`，status **released**。<br>发布后核对：`APIBP_QuectelEnvPull` modify_date **2026-12-11 17:38:22**、定义长度 **30690**（新版本），新代码标记（id=8 解析、`TempLoTxt`）命中，回落用的 `18-28` 仍在（回落分支保留）。 |
| **基板正式库** | ⚠️ **无可发布项** —— 基板走易维联链路，取不到"设备设定的上下限"（见下节） |

### 逻辑校验结果（正式库只读 SELECT 跑的拼串规则）

| 输入 | 温度标准值 | 湿度标准值 |
|---|---|---|
| 25 / 19 / 75 / 45（实测帧） | `19-25℃` | `45-75%` |
| 25.0 / 19.0 / 75.00 / 45.0 | `19-25℃`（去尾零） | `45-75%` |
| 缺下限 | `18-28℃`（回落） | `45-75%` |
| 全空 | `18-28℃`（回落） | `40-70%`（回落） |
| 下限 -10 | `-10~25℃`（负数用 `~`） | `45-75%` |
| 上限<下限（非法） | `18-28℃`（回落） | `45-75%` |


## 基板正式库为什么没有对应改动（2026-12-11 实测）

基板的温湿度数据**不是**移远链路，取不到设备设定的上下限：

| 项 | 基板 | 总装 |
|---|---|---|
| 取数过程 | `dbo.TemperatureDeviceDataGetRealTime`（2026-02-08）+ `dbo.APIBP_1weilianRealTimePull`（2026-10-28） | `dbo.APIBP_QuectelEnvPull`（移远） |
| 上游 | 易维联 mtInterface `http://172.16.8.220:8021/api/thirdparty/mes/mtInterface/realTime/getRealTime` | 移远 OneNET 风格平台 `iot-api.quectelcn.com` |
| 返回体 | 按字段名：`sn / deviceName / temperature / humidity / status / warning / date / di1 / di2 …`（**实测全字段，无上下限**） | 物模型 `dmData`：`id=1 温度 / 2 湿度 / 8 温度上限 / 9 温度下限 / 10 湿度上限 / 11 湿度下限 / 13,15 报警类型 …` |
| 标准值来源 | 写死 `18-28℃`（冰箱 `2-10℃`）/ `40-70%`（冰箱 `/`） | 本轮已改为取设备设定（已上线） |

基板侧若也要"取设备设定"，缺的是**数据源**：易维联接口不下发上下限。
可选做法（都要先确认）：
1. 向易维联要"设备属性/配置"接口，把上下限取回来；
2. 基板这几个点改用移远设备；
3. 暂时维持写死值，等看板口径调整时再议。

## 待确认 / 未完成

1. **正式库发布已完成**（总装，编号 `6c0f1bc971924f0ca79fa1a213ce5570`，released，已核对现网定义）。
   回滚件：`rollback/APIBP_QuectelEnvPull.std-from-device.rollback.sql`（= 变更前现网原文改 ALTER）。
2. **基板正式库未发布且本轮无可发布项**（易维联接口不下发上下限，见上节）——若要求基板也按设备设定，
   需要先定数据源（易维联配置接口 / 换移远设备 / 维持写死）。
3. **口径待用户拍板**：
   - 设备没报上下限时回落 `18-28℃/40-70%`（本轮实现），还是回落到该房间上次用过的值？
   - 标准值改成设备设定后，看板「预警/合格」判定跟着设备走（如本设备湿度上限 75 → 看板不再报"光学模切车间湿度预警"），**这是预期行为变化**，需现场确认。
3. **顺带未做**：`APIBP_1weilianHistoryPull` 也把标准值写死（`18-28℃`，冰箱 `2-10℃`；湿度 `40-70%`），
   本轮只处理 quectel，易维联侧未动、未核。
4. 上一轮核查里的另外两条（额外帧把行数放大约 40%、设备端 19℃ 贴着实际读数导致告警抖动）本轮未处理。
5. **本机库的落点说明**：`orbit_jiban_local` 是基板的本机开发库，本轮按工具限制把总装这个过程装了进去
   （工具只接受 `tasks/` 或 `library/jiban/` 下的 SQL），差异对照可用；过程档案仍在 `library/zongzhuang/_procedures/`。

## 相关文件

- 探测脚本：`probe_dmdata.py`（`.venv/Scripts/python.exe -I -X utf8 probe_dmdata.py`）
- 准确性核查（上一轮）：`tasks/zongzhuang-mes-prod/ops/th-device-data-accuracy/README.md`
- 看板掉线排查（上一轮）：`tasks/zongzhuang-mes-prod/ops/th-kanban-offline-devices/README.md`
- 设备登记与取数：`tasks/zongzhuang-mes-prod/dev/huaixing-quectel-register/`
