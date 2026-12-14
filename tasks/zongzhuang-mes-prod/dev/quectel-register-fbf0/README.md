# 总装移远温湿度：登记新设备 5CBA754DFBF0（2026-12-14）

- 目标库：总装 MES 正式 OrBitXIZC（`zongzhuang-mes-prod` / 172.16.8.31）
- 对象：`dbo.TemperatureDevice`（只增 1 行，不改过程、不改看板）
- 状态：**已发布正式库**（2026-12-14 17:25，编号 `984cfb606df749f9bf546ed656db2525`，状态 `released`）。
  房间名 17:30 二次发布改为「A4仓库」（编号 `8e83394079b54f80914ba0a01cfd7cb5`）。
  两次发布后只读复核第 1 条通过，第 2、3 条待验证。

## 设备情况（2026-12-14 只读核查）

| 项 | 值 |
|---|---|
| deviceKey | `5CBA754DFBF0` |
| 平台设备名 | `HD-9W_FBF0` |
| 产品节点 | `p11wi3`（HD-9W）；`p11zM5` / `p11xUW` 下查不到 |
| 平台创建时间 | 2026-12-14 17:10:14 |
| 平台状态 | `deviceStatus=1` 在线（App 截图 29.2℃ / 41%） |
| MES 台账 | 无（quectel 启用 17 台） |
| MES 数据表 | 0 行 |

平台侧按 deviceKey 定向查（`var/probe_quec_device.py`，只读，凭据进程内使用）；
p11wi3 的设备清单接口无法枚举，新增设备只能这样定向发现。

## 位置口径

用户 2026-12-14 截图箭头指向「一层左翼唯一那一格」，该格当前为空位；房间名 2026-12-14 用户确认 = **A4仓库**（首次登记按口述写「实验室」，17:30 改）。

- 现网 `dbo.WebAPI_THKanbanFlash`（modify_date 2026-12-14 09:41:49）一层：设计格 `n = 3`、左翼格数 `lc = 1`。
- 挂点 `bid = n - pos + 1`（pos ≤ lc）⇒ `LocationNo 1` = 左翼（bid 3，@Slot `(1,3,321.4,492.8)`），
  `LocationNo 2/3` = 右翼（bid 1/2，x = 814.0 / 863.1）。
- 一层现占 `LocationNo 2`（`2CC68283EC9D` TV成品滑道线），1 号空闲，不冲突，不需要改看板过程。

## 取数口径

现网 `[TH Monitor QuecProductKeys] = p11zM5,p11wi3`（2026-12-14 16:50 发布，已只读复核）。
这台挂在 `p11wi3`，登记后下一轮编排（约 10 分钟一轮）即可进数，不需要改 `APIBP_QuectelEnvPull`。

## 交付物

| 文件 | 说明 |
|---|---|
| `deploy/01-register-5CBA754DFBF0.sql` | 台账登记：`Floor=1 / LocationNo=1 / Platform=quectel / SupplierDeviceType=HD-9W`，按 SN 幂等，`SysPKId` 走 `SysGetObjectPKId` |
| `rollback/01-register-5CBA754DFBF0.rollback.sql` | 按 SN + Platform 精确删除，不动历史数据 |
| `deploy/02-rename-location-A4.sql` | 房间名「实验室」→「A4仓库」，按主键 SN + Platform 定位 |
| `rollback/02-rename-location-A4.rollback.sql` | 房间名改回「实验室」 |

`deploy` 件已在 `zongzhuang-mes-test` 通过 `validate_sql_parse`（PARSEONLY，不执行）。

## 发布回执（2026-12-14）

| 项 | 值 |
|---|---|
| 发布编号 | `984cfb606df749f9bf546ed656db2525` |
| 目标环境 | `zongzhuang-mes-prod` |
| 状态 | `released`（`get_publish_result` 复核一致） |
| 类别 | 表-新增 1 个 |
| 发布件 sha256 | `1352f8490652f4d82f6e374e9dee361881c2eb64eddfa97a93237e7dd2a57ee6` |
| 第二次发布 | 编号 `8e83394079b54f80914ba0a01cfd7cb5`，类别 表-修改，状态 `released`；发布件 `deploy/02-rename-location-A4.sql` sha256 `9ac888855ed67e17b4417532b8b4d4dc00c397ef005a8a9f79a1f2bbe26b7ff1` |

请求单：`PUBLISH-REQUEST.md`（类别、逐文件预期结果、发布前基线、文件哈希、`publish_sql` 调用参数）。

## 发布后验证

| # | 核对内容 | 结果 |
|---|---|---|
| 1 | `TemperatureDevice` 中 `5CBA754DFBF0` | 1 行：Floor 1 / LocationNo 1 / **A4仓库** / quectel / IsActivity 1 / IsCancel 0 / HD-9W / SysPKId `TEMP000000SO`，CreateDate 17:25:14，ModifyDate 17:30:15 ✔（二次发布后复核；改名前为「实验室」） |
| 2 | 下一轮编排进数 | 待验证（编排约 10 分钟一轮） |
| 3 | 看板一层左翼那格 | 待现场/客户端验收 |

发布前基线（17:2x 只读）：SN `5CBA754DFBF0` 0 行、一层 1 号槽 0 行、台账合计 26 行。

## 待确认

1. 第 2 条：下一轮编排后核对 `TemperatureDeviceData` 落数，以及现有 quectel 设备没有停更。
2. 第 3 条：看板一层左翼那格由灰变绿、房间名显示「A4仓库」。
3. 17:28 看板截图（改名发布前）：一层左翼那格已出现方块、计为掉线（尚无数据）；三层「1号楼3楼A4仓库」26.3℃ / 52.9% 合格。
