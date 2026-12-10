# TPDD 温湿度明细：新增尘埃粒子列为空、温湿度历史不再进新行

排查日期：2026-12-09 · 环境：总装 MES 正式 `zongzhuang-mes-prod`（OrBitXIZC @ 172.16.8.31）
现象来源：MES 客户端「温湿度数据查询(TPDD)」→ 温湿度历史数据 + 温湿度明细默认组

## 结论（两条独立原因）

### 1. 新增的尘埃粒子列（PM2.5 / PM10 / PM100 / 甲醛 / TVOC / CO2 / 氨气 / 光照 / 压力 / PH）永远是空

`dbo.TemperatureDeviceData` 有这些列（`pm25, pm10, pm100, formaldehyde, tvoc, carbonDioxide, ammonia, light, pressure, ph`），
但两个落库过程都把这 10 列 **写死 NULL**：

| 过程 | 落库范围 | 这 10 列 | modify_date |
|---|---|---|---|
| `dbo.APIBP_PLCEnvPull` | 只读 `PLC_ReadAndWriteItem.AddressRW IN ('D12','D14')` | `NULL, NULL, ...`（10 个 NULL） | 2026-12-08 16:31 |
| `dbo.APIBP_1weilianHistoryPull` | 易维联历史接口 | `NULL, NULL, ...`（10 个 NULL） | 2026-11-03 11:45 |

实测全表 `pm25` 非空行数 = 0（所有 SN 一致）。

PLC 侧的尘埃粒子点位是存在的，地址区 `尘埃粒子A区`、地址 `D2`，读数有值，只是没被取：

| 设备 | D2 读数 | 点位最后更新时间 |
|---|---:|---|
| 3007667 | 3360 | 2026-09-30 08:00 |
| SZ4F1M | 303267 | 2026-03-16 18:17 |
| SZ4F8-1M | 3984 | 2026-11-25 19:00 |
| SZ5F1M | 237 | 2026-12-05 13:59 |
| SZ5F7M | 58797 | 2025-12-05 10:23 |

且五台 `D2` 的 `IsWritePLC_ReadAndWriteItemLog` 全为 0 ⇒ 无历史日志行。

### 2. 温湿度历史不再进新行（不是采集服务停摆，是这五台设备本身不通）

**采集服务在跑**：全库 ModbusAll 设备里 `YN00000`(10.254.13.53)、`JB2#`(172.16.21.15) 的
`PLC_ReadAndWrite.UpdateTime` 与点位 UpdateTime 都更新到 **2026-12-09 15:00:51**（每分钟一轮）；
Mitsubishi 设备（Y5/L1/Z307-PLC）也更新到 15:00:34。⇒ 采集程序、数据库、写入机制都正常。

**停的是这五台 PLCM 设备所在的 IP**（ModbusAll，端口 502，按 IP 分组统计近 2 天有更新的设备数）：

| IP | 设备 | 近 2 天有更新 |
|---|---|---:|
| 10.254.13.53 | YN00000 | 1 |
| 172.16.21.15 | JB2# | 1 |
| 172.16.61.52 | 3007667 | **0** |
| 172.16.63.10 | SZ4F1M | **0** |
| 172.16.63.4 | SZ4F8-2M | **0** |
| 172.16.64.22 | SZ4F8-1M | **0** |
| 172.16.66.10 | SZ5F1M | **0** |
| 172.16.66.15 | SZ5F7M | **0** |
| 10.254.11.40 / .50 | VN1F1M / VN1F2M | **0** |

停更的是**五台 PLCM 设备本体**（设备离线/网络不通），不是 MES 侧的采集程序。

`APIBP_PLCEnvPull` 是被 `dbo.Interface_PLC_ValueSetAndGet`（modify_date 2026-12-08 16:56，已挂上调用，
新增段标记 `<<PLCM-PLUGIN-INSERT-END>>`）在 PLC 回传时驱动的，没有独立调度。
设备不回传 ⇒ 过程不被调 ⇒ 不产生新行。

即便跑了也只会有一行：落库幂等键是 `(sn, RecordDate)`，`RecordDate` 取点位 `UpdateTime`；
五台点位 UpdateTime 全部停在陈旧值，重复跑会被去重掉。

`TemperatureDeviceData` 按设备实测：

| SN | 平台 | 行数 | RecordDate 范围 | 最后 CreateTime |
|---|---|---:|---|---|
| SZ5F1M | PLC | 1 | 2026-12-05 13:59 | 2026-12-08 16:35 |
| SZ4F8-1M | PLC | 6613 | 2026-10-29 ~ 2026-11-25 | 2026-12-08 17:21 |
| 3007667 / SZ4F1M / SZ5F7M | PLC | 各 1 | 陈旧单点 | 2026-12-08 16:35 |
| 3C1ACCF238D6 / 3C1ACCF238E9 | quectel | 2080 / 2121 | ~2026-12-09 14:47 | 2026-12-09 14:50 |
| C00220207679 / 8F / A0 | 1weilian | 1571 / 1007 / 1007 | 停在 2026-11-09 | 2026-11-09 14:51 |

⇒ 只有 quectel（怀兴 HD-9W）两台在持续进新行；PLC 五台靠回传驱动，链路已停；1weilian 三台从 2026-11-09 起断。

## 口径

- 插件历史表：`dbo.TemperatureDeviceData`，唯一索引 `(sn, RecordDate)`，`RecordDate` = 采集时刻，`CreateTime` = 落库时刻。
- `APIBP_PLCEnvPull` 实时值直接取点位 `ReadValue`；历史值取 `PLC_ReadAndWriteItemLog`（值 ÷10，写入前 ×10 还原）。
- 客户端明细默认组字段来自 `dbo.TemperatureDeviceDataItemMainView`（直接查 `TemperatureDeviceData`），没有二次加工。

## 看板（3D 楼宇）接入情况：已接入，2026-12-08 台账上线即生效，看板过程未改

`dbo.WebAPI_THKanbanFlash`（modify_date 2026-11-05，本轮未改）挂点逻辑只看台账 `Floor + LocationNo`：

- 挂点范围：`Floor IN (-2,-1,1,3,4,5,7)`，`LocationNo` 上限按楼层 3/4/5 → 4。
- 五台 PLCM 台账行（2026-12-08 15:56 上线）实测都能进挂点：

| 楼层 | pos | SN | 房间名 | 台账 CreateDate |
|---:|---:|---|---|---|
| 3 | 1 | 3007667 | TV总装 三楼1线 Z301 | 2026-12-08 15:56 |
| 4 | 1 | SZ4F1M | TV总装 四楼11线 Z411 | 2026-12-08 15:56 |
| 4 | 2 | SZ4F8-1M | TV总线 四楼8线 Z408 | 2026-12-08 15:56 |
| 5 | 1 | SZ5F1M | TV总装 五楼8线 Z508 | 2026-12-08 15:56 |
| 5 | 2 | SZ5F7M | TV总装 五楼7线 Z507 | 2026-12-08 15:56 |

（同层 `pos` 不冲突：1weilian 三台在 3/4/5 层都是 pos=3。）

⇒ **设备已挂上看板，不需要改看板代码**。但画面上现在看不到有效数据：

| 指标 | 口径（看板过程内） | 五台 PLCM 实测 |
|---|---|---|
| 房间实时读数 | `TemperatureDeviceData` 每 SN 最新一条；`RecordDate` 非今天 → 状态 `noday`（灰） | 五台最新分别是 2026-12-05 / 11-25 / 09-30 / 03-16 / 2025-12-05 ⇒ 全部 `noday` |
| 当月趋势 | `RecordDate >= 月初 且 < 明天` | 本月只有 SZ5F1M 一条（12-05），其余四台 0 行 |
| 今日曲线 | `RecordDate >= 今天` | 五台均 0 行 |
| 告警 | `TemperatureDeviceDataWarn` | 只有 SZ4F8-1M 有 68 条，最后 2026-11-23；其余四台 0 |

⇒ 看板结构上已就绪，等设备恢复回传后自动出数；当前只有陈旧单点。

## 基板侧同一个看板（`jiban-mes-prod.dbo.WebAPI_THKanbanFlash`）

逐行对比两库同名过程（`var/procs/{jiban,zongzhuang}-mes-prod/WebAPI_THKanbanFlash.sql`，同为 2026-11-05 18:52 发布），
**只有两处数据源互换，其余完全一致**：

| 位置 | 基板版 | 总装版 |
|---|---|---|
| 房间台账·二层 | 本库 `dbo.TemperatureDevice`（src='JB'） | 跨实例 `[172.16.9.111].OrBitXIZC`（src='JB'） |
| 房间台账·其余楼层 | 跨实例 `[172.16.8.31].OrBitXIZC`（src='TV'） | 本库 `dbo.TemperatureDevice`（src='TV'） |
| 最新一条读数 | 同上互换（`dbo` ↔ 跨实例） | 同上互换 |
| 当月趋势 | `INNER JOIN 本库` / `INNER REMOTE JOIN 172.16.8.31` | `INNER REMOTE JOIN 172.16.9.111` / `INNER JOIN 本库` |

⇒ **2026-12-09 的改名不需要在基板侧再改**：基板版房间台账的 TV 段直接跨库读总装台账，
实测从基板库查 `[172.16.8.31].OrBitXIZC.dbo.TemperatureDevice` 已返回「尘埃粒子1~5」，看板标签自动跟着变。

### 基板侧真正可微调的一处：二层槽位上限 12，第 13 个点挂不上（**2026-12-09 已改**）

- 过程里 floor=2 固定 `LocationNo BETWEEN 1 AND 12`，且 `CASE WHEN 2 THEN 12`（设计格 12 个）。
- 基板台账 floor=2 现有 **13 个启用点**（LocationNo 1~13），第 13 个是 `C00220207ACB 基板IQC`（2026-11-06 新增）。
- **已处理**：2026-12-09 基板正式 `WebAPI_THKanbanFlash`（`f6704fd6a8ed4e498466b0eca62f7dc8`）与
  `WebAPI_THKanbanAll`（`e7969a8182384343a687f5617758c634`）、总装正式 `WebAPI_THKanbanFlash`
  （`14d84bc4874341a4a20542be63a8a009`）三处同步改为二层上限 13、bid 换算给多出的点单独占号、
  `__STAT__` 只统计设计格数以内的房间。交付说明见
  `tasks/jiban-mes-prod/dev/th-3d-kanban-plcm/README.md`。
- 该设备有数据（2335 行，最新 2026-12-09 15:17），原先被上限挡在看板外，2026-12-09 已放开。
- 总装版读基板二层用的是同一套上限 ⇒ 两边已同步改完（见上）。

## 待确认 / 未完成

1. 现场：五台 PLCM 设备本体离线 / 网络不通（IP 172.16.61.52 / 63.10 / 63.4 / 64.22 / 66.10 / 66.15），需现场确认供电与网线。恢复后 APIBP_PLCEnvPull 才会有新行。
2. `D2` 尘埃粒子是否要接进插件表（需求：`pm25/pm10/pm100` 有值）？需要定：D2 单值如何映射三个 PM 列；是否开 `IsWritePLC_ReadAndWriteItemLog`（当前五台全 0，且历史值 ×10 还原规则对 PM 是否成立）。
3. `APIBP_1weilianHistoryPull` 的 10 个 NULL 列是否要一起补（易维联接口本身是否返这些字段）。
4. 需求 1 的开关脚本 `sql/01-enable-th-history-log.sql` 仍未发布（见 th-3d-kanban-plcm/plan.md「需求 1」）。
5. 1weilian 三台设备 2026-11-09 起断流原因未查（网关侧/编排）。
6. 看板改动的画面效果未做视觉验收（只核了过程定义与数量口径）；第 13 个点只进右表列表，不占二层 3D 方块格。

## 回滚

本次只读排查，无写库动作，无需回滚。
