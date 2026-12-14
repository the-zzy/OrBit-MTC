# 总装移远温湿度取数：支持多 productKey + 登记 5CBA754DFCB6（2026-12-14）

- 目标库：总装 MES 正式 OrBitXIZC（`zongzhuang-mes-prod` / 172.16.8.31）
- 对象：`dbo.APIBP_QuectelEnvPull` + `dbo.SysParameter` + `dbo.TemperatureDevice`
- 状态：2026-12-14 16:50 已发布正式库（编号 `bf6e80a5efc5462bbf842c82516e6e47`，状态 `released`）；发布后只读复核第 1～4 条通过，第 5 条待现场验收。

## 背景

2026-12-14 平台新增设备 `5CBA754DFCB6`（今天 15:58 创建）挂在 **p11wi3（HD-9W）** 产品节点下，
而过程把 productKey 钉死在 `[TH Monitor QuecProductKey] = p11zM5`（HD-9W兆驰）。
实测定向查：`p11zM5 + 5CBA754DFCB6` 命中 0 台、`p11wi3 + 5CBA754DFCB6` 命中 1 台
⇒ 登记台账也拉不到数。用户口径：**支持多个 key，只要在兆驰账号下即可，兼容现在的情况**。
位置（用户 2026-12-14 截图标注）：**1号楼 3 楼 A4 仓库**，三层左翼最靠电梯的一格。

## 改法（最小兼容）

| # | 位置 | 改动 |
|---|---|---|
| 1 | 声明区 | 加 `@KeyList` / `@Keys` / `@k` / `@kn` / `@UpOk` / `@UpMsg` |
| 2 | 1.2 段（新增） | 读 `[TH Monitor QuecProductKeys]`（逗号分隔的允许清单）；**没配或为空 ⇒ 回落到原单键**，现网行为与报错文案不变 |
| 3 | 5 段逐台取数 | 每台设备按清单顺序逐个 productKey 试，上游 `code=200` 即止；都取不到才 `RETURN -1`；只配了一个 key 时报错文案与原来逐字一致 |

- 入参 `@I_ProductKey` 依旧拒绝：productKey 只从 `SysParameter` 取，防跨客户串户。
- token、窗口、幂等落库、告警状态链、回执**一行未动**。
- 内层循环体沿用原缩进（只为把 diff 压到最小）。

## 口径

- 清单只放兆驰账号下的产品节点，`p11zM5` 放第一位 ⇒ 现网 16 台第一次就命中，不多发请求。
- `p11wi3` 排第二位 ⇒ 只有 `p11zM5` 取不到的设备才会多试一次。
- 某台设备在所有 key 下都取不到数仍整批 `RETURN -1`（与改动前一致），文案带上设备号和最后一次上游 code。
- 清单是白名单：加新 key 只需改这一行参数，不用改过程。
- 槽位：三层设计格 `n = 6`，`pos 1/2/3 = 左翼（bid 6/5/4，x = 272.4 / 321.5 / 370.6）`，`pos 4/5/6 = 右翼（bid 1/2/3）`
  ⇒ 红框那格 = **`LocationNo 3`**；三层现占 1 / 5 / 6，3 号空闲。

## 交付物

| 文件 | 说明 |
|---|---|
| `library/zongzhuang/_procedures/APIBP_QuectelEnvPull.sql` | 改动后的功能源码（`index.json` 已刷新这一条） |
| `deploy/APIBP_QuectelEnvPull.multiproductkey.sql` | 正式库发布件：`ALTER PROCEDURE`，单批无 GO |
| `deploy/APIBP_QuectelEnvPull.multiproductkey.sysparam.sql` | 参数行 `[TH Monitor QuecProductKeys] = p11zM5,p11wi3`（主键走 `Fn_GetObjectPKId(12,'SysParameter', NEXT VALUE FOR dbo.SysParameter_PK)`，`SysObject.ObjectPKHeader = SPR1`） |
| `deploy/02-register-5CBA754DFCB6.sql` | 台账登记：`Floor=3 / LocationNo=3 / Location=N'1号楼3楼A4仓库' / Platform=quectel / SupplierDeviceType=HD-9W`，按 SN 幂等，`SysPKId` 走 `SysGetObjectPKId` |
| `rollback/APIBP_QuectelEnvPull.multiproductkey.rollback.sql` | 回滚件 = 2026-12-14 拉取的现网原文改 `ALTER` |
| `rollback/APIBP_QuectelEnvPull.multiproductkey.sysparam.rollback.sql` | 参数行回滚（删除语句默认注释，旧过程不读这个键） |
| `rollback/02-register-5CBA754DFCB6.rollback.sql` | 台账行回滚（按 SN + Platform 精确删除，不动历史数据） |
| `local/APIBP_QuectelEnvPull.new.sql` | 本机同步用的 `CREATE PROCEDURE` 形式 |

## 发布步骤（2026-12-14 16:50 已执行）

1. `deploy/APIBP_QuectelEnvPull.multiproductkey.sql`
2. `deploy/APIBP_QuectelEnvPull.multiproductkey.sysparam.sql`
3. `deploy/02-register-5CBA754DFCB6.sql`

请求单：`PUBLISH-REQUEST.md`（类别、逐文件预期结果、发布前基线、文件哈希、`publish_sql` 调用参数）。

### 发布回执（2026-12-14）

| 项 | 值 |
|---|---|
| 发布编号 | `bf6e80a5efc5462bbf842c82516e6e47` |
| 目标环境 | `zongzhuang-mes-prod` |
| 状态 | `released`（`get_publish_result` 复核一致） |
| 类别 | 存储过程-修改 1 个、表-新增 2 个（与请求单一致） |
| 过程定义修改时间 | `2026-12-14 16:50:42.533`（发布前为 2026-12-11 17:38:22） |

影响行数：`publish_sql` 回执不返回行数，按发布后现网只读核对 —— `SysParameter` 新参数行 1、`TemperatureDevice` 新台账行 1、过程定义变更 1，均与请求单预期（0 / 1 / 1）一致；无重复行。
三个发布文件已在 `zongzhuang-mes-test` 通过 `validate_sql_parse`（PARSEONLY，不执行）；发布前只读基线：参数行 0、台账 5CBA754DFCB6 0 行、三层 3 号槽 0 行、quectel 启用 16 台。
第 1、2 件顺序无关（旧过程不读新参数，新过程没参数时回落单键）。
**第 3 件必须在 1、2 之后**：旧过程钉死 `p11zM5`，登记这台设备后取不到数会整批 `RETURN -1`，连累现有 16 台设备断更。

## 发布后验证（2026-12-14 只读复核）

| # | 核对内容 | 结果 |
|---|---|---|
| 1 | `SysParameter` 中 `%QuecProductKey%` | 2 行：旧 `[TH Monitor QuecProductKey]=p11zM5`、新 `[TH Monitor QuecProductKeys]=p11zM5,p11wi3` ✔ |
| 2 | `TemperatureDevice` 中 `5CBA754DFCB6` | 1 行：Floor 3 / LocationNo 3 / 1号楼3楼A4仓库 / quectel / IsActivity 1 / IsCancel 0 / HD-9W ✔ |
| 3 | 过程定义 | `modify_date` 2026-12-14 16:50:42.533；拉回的现网定义含 `[TH Monitor QuecProductKeys]` 读取、回落单键、逐 key 取数与 `@UpOk` 判定 ✔ |
| 4 | 下一轮编排进数 | 17:00:18 一轮已复核 ✔：现有 quectel 设备 14 台照常落数（另有 `2CC68283E664` 仍停在 12-10，与发布前一致）；`5CBA754DFCB6` 落 2 行（RecordDate 15:58:33 / 15:58:39，26.3℃ / 52.8～52.9%，status 0 离线），即新 key `p11wi3` 生效 |
| 5 | 看板三层左翼 3 号格 | 待现场/客户端验收 |

第 4 条过程：发布后 16:51 取基线 —— quectel 启用设备 16 台，15 台最大 `CreateTime` = 16:50:12（发布前最后一轮），`2CC68283E664` 停在 2026-12-10，`5CBA754DFCB6` 0 行；17:03 复查 17:00:18 那一轮，结果见上表。编排约 10 分钟一轮，取数窗口默认 1440 分钟（24 小时），所以该设备在窗口内的上游记录只有 15:58 的两条。

17:03 另查 `sys.dm_exec_requests`：无阻塞会话（`blocking_session_id <> 0` 0 行）。

## 回滚

`rollback/` 下三个文件；参数行留着无害。

## 待确认 / 未完成

1. **已发布正式库**（2026-12-14 16:50，编号 `bf6e80a5efc5462bbf842c82516e6e47`）；17:00 那一轮进数已复核正常；看板现场验收仍待确认。
2. **「位置在这」按 5CBA754DFCB6 理解**：房间名取截图标注原文「1号楼3楼A4仓库」，槽位按红框位置推为 3 号。若指的是另一台设备或房间名要改，只需改 `02-register-…sql` 里的 `Location` / `LocationNo`。
3. 另两台新设备（`2CC68283E6F8` / `2CC68283E843`，同属 p11zM5）**台账仍未登记**：缺楼层、房间名、槽位。
4. `5CBA754DFCB6` 当前离线（`deviceStatus=0`），登记后首轮可能没数据。
5. **未实测**：网关 history 接口在「productKey 与设备不匹配」时返回什么 code。本次按「任何非 200 都试下一个 key」处理，不依赖具体 code；但若是网关级失败（`state=0`），会直接 `RETURN -1`、不试下一个 key。
6. p11wi3 的设备清单接口一次返回 20000 条重复记录，无法枚举，该产品线下新增设备只能靠 deviceKey 定向发现。
7. 看板 `WebAPI_THKanbanFlash` 未动。
