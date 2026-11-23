# 总装温湿度接口发布 · 接入易维联数据平台

> 来源：OA 变更单 · 变更主题「总装温湿度接口发布-接入易维联数据平台」· 业务系统变更 · 变更负责人 卓镇宇 · 2026-11-02
> 原卡：`e:/work/15-Tasks/2026-11-02-vendor-api-publish/TASK.md`（状态：进行中；交付实体仍在 `e:/work`，未搬）
> 姊妹卡（未接）：怀兴/移远线 `e:/work/15-Tasks/2026-10-28-huaixing-env-push/TASK.md`；1weilian 拉数主线 `e:/work/15-Tasks/2026-10-28-1weilian-pull/TASK.md`
> **口径（2026-11-23）**：任务业务上已完成。本卡以**库内实际存储过程与对象为准**，文档文字若与库内不一致，一律以库内为准。下方遗留项仅作历史记录，不再跟踪。

## 一句话

把易维联（1weilian）的温湿度历史数据与告警记录两条接口在 RestCloud 网关**注册并发布**，再挂两条 ESB 定时编排（每 10 分钟），让 MES 自动把数据落到 `TemperatureDeviceData` / `TemperatureDeviceDataWarn`。

**库内已落地并在跑**（2026-11-23 实测，数据最新到今天 16:18）。

## 变更单要点（2026-11-02）

- **详细变更计划**：发布 2 条网关 API，新增 2 条 ESB 定时编排（每 10 分钟），将易维联温湿度历史数据与告警记录拉取落库。
  1. API 注册+发布：`POST /thirdparty/mes/ywl/history/getHistoryData`
  2. API 注册+发布：`POST /thirdparty/mes/ywl/warning/getWarningData`
  3. ESB 编排：每 10 分钟调 `APIBP_1weilianHistoryPull` → `TemperatureDeviceData`
  4. ESB 编排：每 10 分钟调 `APIBP_1weilianWarnPull` → `TemperatureDeviceDataWarn`
- **评估变更影响**：新增发布，不影响现有生产业务与既有接口。两条 `mapUrl` 与 MES 现有接口不重名，不改动、不停用任何既有 API 与存储过程。落库按 **SN + 记录时间幂等**，同一条记录不重复写入。
- **B 计划/回退**：按导入顺序倒序停用即可，**不需要回滚数据**：
  1. ESB 编排停用/删除 `ESB_FLOW_261030001`、`ESB_FLOW_261030003`
  2. API 列表停用/删除 `THIRDPARTY_API_261030007`、`THIRDPARTY_API_261020001`
  3. 回退后 **401（已发布）变为 404（未注册）**，即已下线
- **经验总结**：接口发布规划化。

## 涉及环境

| 环境 | 库 / 主机 | 说明 |
|---|---|---|
| 总装正式 | `OrBitXIZC` @ `172.16.8.31`（`MTCS8030`） | 落库侧（过程 + 表 + 参数 + 台账） |
| 网关（正式） | `172.16.8.220:8021` | API 发布；`ESB_FLOW_*` 编排推 `8030` |
| 网关（测试） | `172.16.8.126:8020` / 编排 `8030` | 已验证通 |

## 库内现状（2026-11-23 在总装正式实测）

| 项 | 实测 |
|---|---|
| `APIBP_1weilianHistoryPull` / `APIBP_1weilianWarnPull` | **两个都在** |
| `TemperatureDeviceData` | **17,391 行**，最新 `RecordDate` **2026-11-23 16:18** ⇒ 编排在跑 |
| `TemperatureDeviceDataWarn` | **756 行** |
| `TemperatureDevice`（台账） | 6 行 |
| `SysParameter` 含 `TH Monitor` | **13 行**（易维联 6 键 + 怀兴 7 键） |

## 网关侧对象（不在 MES 库，靠管理端人工操作）

| 对象 | 内容 | 说明 |
|---|---|---|
| `THIRDPARTY_API_261030007` | `/thirdparty/mes/ywl/history/getHistoryData` | 历史拉取主线（realTime 已废弃） |
| `THIRDPARTY_API_261102001` | `/thirdparty/mes/ywl/warning/getWarningData` | 告警记录 |
| `ESB_FLOW_261030001` | 编排 `TV_1weilianHistory.bson` | 每 10 分钟 |
| `ESB_FLOW_261030003` | 编排 `TV_1weilianWarn.bson` | 每 10 分钟 |
| `ESB_FLOW_261030002` | 编排 `_archive/TV_1weilianHistory_v2_2610301725.bson` | 备用，投用前先定一个，其余进 `_archive` |

> ⚠️ **变更单上写的告警 API id 是 `THIRDPARTY_API_261020001`，库里实际用的是 `THIRDPARTY_API_261102001`** —— 变更单是 11-02 写的，之后重出过件（出参规范化，见下）。回退时**按现网 id `261102001`** 停用，别照变更单的号。
> ⛔ 正式网关 `172.16.8.220:8021` 的 service id 与测试网关不同，件需用 `gen/regen_api_with_serviceid.py --service-id <24位hex>` 重出，⛔ 不手改 bson。

## 关键结论（踩过的坑，改这块前先看）

- **发布判据只有两条**：`404` = 没注册 / 没点发布；`401` = **已注册已发布**（缺 `identitytoken`）。⛔ 别把 401 当未发布。
- **`THIRDPARTY_API_*` 推 8020，`ESB_FLOW_*` 必须推 8030** —— 推错 8020 会回「保存成功」但不生效，调度器不执行。
- **`WG_` = API 件（导 API 注册），`TV_` = 编排件（导 8030），混导必败。**
- **API 件 `id` 必须置空**交由平台生成 —— 随机 24 位 hex 会被当成「修改一条不存在的记录」静默丢弃；`categoryId` 必须是目标平台真实存在的分类。
- **ESB 编排没有 HTTP 节点**（只有 `start`/`end`/`sqlExecuterNode`/`router`）⇒ 一个 API 只能代理一个后端 URL，移远两步鉴权必须拆两条。
- **`@I_LookbackDays = 0` 是零宽窗口**（`startDt = EndDt`）⇒ 过程返 0 条，看着像失败。真拉数要传天数：历史 7 天 → 897 条，告警 30/90 天。
- **告警默认回溯 30 天够不到 09-20**（告警距今 44 天）⇒ 默认改 90（正式 `TH03` 已改，测试库当时还是 30）。
- **`TemperatureDevice.Platform` 列必须有**（默认 `'1weilian'`）—— 台账是两家共用，易维联过程全表遍历会把怀兴 deviceKey 带过去 ⇒ 上游 `code≠0` ⇒ 整批 `RETURN -1`。
- **`productKey` 必须代码钉死**（怀兴 AK 是服务商级凭证，可见 78 个产品）⛔ 不许做成参数；`p11wi3` → **`p11zM5`**（2026-11-04 供应商文档更新）。
- **TV 库服务器无公网出口** ⇒ 库侧不可能直连供应商，只能走网关。
- **正式网关 service id 只能从管理端抄** —— 平台配置库不在我们能读的任何通道里（MCP 只连 MES 库、受控写只跑 SQL）。
- **`identitytoken` 缓存 90 分钟 + 专用服务账号**：同账号重登录会让旧 token 立刻失效，多实例并发互踢。
- ⚠️ **`www.1weilian.com:8750` TLS 证书已过期**（`SEC_E_CERT_EXPIRED`），网关现在还能拉（未校验），随时会断 ⇒ **要向 1weilian 提换证**。
- ⚠️ **2026-11-04 出参规范化**：当初拿供应商导出件当底本，出参树整棵没换（缺网关信封 `state`/`errcode`/`transactionId`、`data` 少一层、两条 `dataList` 子字段完全相同、样例三处互相矛盾）。已按已发布件的统一口径重出（`gen/gw_envelope.py` 固化、`gen/regen_wg_output_params.py` 可重跑、`gen/check_wg_format.py` 13 项体检）。
- ⚠️ **重导会覆盖现网配置** ⇒ 导完必须**逐条重新点发布**，否则调用变 404。

## 历史遗留（不再跟踪）

1. **正式网关 service id 未取** —— 两家接口件需重绑正式 id 后重出。
2. **正式网关两条 API 是否已发布**：2026-11-03 实测正式 `8021` 四条全 404；后续 `mtInterface` 段的 `getWarningData` 回 401（早已存在并发布），master 定：**保持 `ywl` 段不动**。
3. **两个 Url 参数仍指向测试网关 `172.16.8.126:8020`**（`[TH Monitor GatewayUrl]` / `[TH Monitor WarningUrl]`）⇒ 正式库在拉的其实是测试网关。
4. **TH05 设备台账**：正式库实际设备清单未确认（测试库 2 台、基板正式 15 台都属别处），master 定「出空表+种子模板后填」；不做不影响发布链路，但两个过程会返回「台账没有启用设备」而 `RETURN -1`。
5. **测试库两个必然失败点未修**：`APIBP_1weilianWarnPull` 裸插 `JSON_VALUE($.deviceName)` 必报 Msg 515（`DeviceName` NOT NULL 而网关不返该字段）；`APIBP_1weilianHistoryPull` 没有 `Platform` 过滤（件 `2026-10-30-tv-1weilian-platform-filter.sql` 未执行）⇒ 一旦把怀兴设备加进台账就会整批挂。修复件已出（`FIX_1weilianWarnPull_DeviceName.sql`、`RUN_1weilian_Pull_TestEnv.sql`），**总装测试无受控写通道，交人工 SSMS**。
6. **确认发布环境口径**：先在测试跑通再迁正式，还是直接上正式 —— 待 master 定。

## 交付物实体位置（未搬入本仓库）

| 内容 | 路径 |
|---|---|
| 权威任务卡 | `e:/work/15-Tasks/2026-11-02-vendor-api-publish/` |
| 网关件（1weilian） | `e:/work/15-Tasks/2026-10-28-1weilian-pull/deliverables/`（`WG_1weilianHistory.bson`、`WG_1weilianWarning.bson`） |
| 编排件 | 同上（`TV_1weilianHistory.bson`、`TV_1weilianWarn.bson`，备用 `_archive/TV_1weilianHistory_v2_2610301725.bson`） |
| 正式库落库件 | `e:/work/10-Projects/szmtc-tv-prod/deliverables/TH01`~`TH06`（手册 `TH00_1weilian_DeployRunbook.md`） |
| 测试侧件 | `e:/work/10-Projects/szmtc-tv-test/deliverables/FIX_1weilianWarnPull_DeviceName.sql`、`RUN_1weilian_Pull_TestEnv.sql` |
| 网关件对照与导入步骤 | `e:/work/15-Tasks/2026-10-28-huaixing-env-push/deliverables/网关API导入清单.md`、`网关件对照表.md`、`网关发布前自检.md` |

## 后续改动怎么落

- 库侧：`zongzhuang-mes-prod` MCP 只有 `query`/`procedure`，写库走一次性直连脚本或 `scripts/proc_sql.ps1 -Env zongzhuang-mes-prod -Action get|put -File <路径> [-DryRun]`。
- 网关侧（8020 / 8021 / 8030）**不在任何 MCP 通道里**，只能人工在管理端导入 + 点发布。
