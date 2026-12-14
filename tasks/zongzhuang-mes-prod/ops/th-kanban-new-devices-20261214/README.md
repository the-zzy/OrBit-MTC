# 总装 3D 温湿度看板：新设备核查（2026-12-14）

环境：总装 MES 正式库 OrBitXIZC（`zongzhuang-mes-prod` / 172.16.8.31）；
移远（怀兴）开放平台 `iot-api.quectelcn.com`。
拉取脚本：`tasks/zongzhuang-mes-prod/ops/huaixing-device-discovery/fetch-zhaochi-devices.py`（只读，凭据进程内使用）。
本次产物：`var/out/quec-20261214/`（devices.csv / quec_products.json / dev_p11zM5.json / dev_p11xUW.json），日志 `var/out/quec-fetch-20261214.log`。

## 一、结论

**平台又多了 3 台设备，MES 台账里都没有登记。其中 2 台能直接登记取数，1 台（今天新增的那台）被 productKey 口径卡住，登记了也拉不到数。**

| deviceKey | 设备名 | productKey | 平台创建时间 | 平台状态 | MES 台账 | 登记后能否取数 |
|---|---|---|---|---|---|---|
| 5CBA754DFCB6 | HD-9W_FCB6 | **p11wi3 (HD-9W)** | **2026-12-14 15:58** | 0 离线 | ❌ 无 | ❌ **不行**，见第三节 |
| 2CC68283E6F8 | HD-9W兆驰_E6F8 | p11zM5 | 2026-12-13 11:02 | 空（不在线） | ❌ 无 | ✅ 可以 |
| 2CC68283E843 | HD-9W兆驰_E843 | p11zM5 | 2026-12-13 10:58 | 空（不在线） | ❌ 无 | ✅ 可以 |

| deviceKey | 设备名 | productKey | 平台创建时间 | 平台状态 | MES 台账 |
|---|---|---|---|---|---|
| 2CC68283E6F8 | HD-9W兆驰_E6F8 | p11zM5 | 2026-12-13 11:02 | 空（不在线） | ❌ 无 |
| 2CC68283E843 | HD-9W兆驰_E843 | p11zM5 | 2026-12-13 10:58 | 空（不在线） | ❌ 无 |

- 平台 p11zM5（HD-9W兆驰）现共 **18 台**；总装台账 `dbo.TemperatureDevice` 里 Platform=quectel 共 **16 台**。
- p11zM5 两边差集正好是 E6F8、E843 这 2 台。**MES 台账有的设备平台侧一台不缺**（无「台账有、平台无」的孤儿行）。
- 这 2 台的产品线是 p11zM5，和现有 14 台 HD-9W兆驰 同产品 ⇒ 台账登记后 `APIBP_QuectelEnvPull`
  按台账逐台拉取即可自动进数，不需要改取数过程。
- 5CBA754DFCB6 是**今天 15:58 平台新增**的那台（用户截图：离线、正常、26.3℃/52.9%），
  基板正式/测试、总装正式**三个库的台账和数据表里都没有它**。

### 关键卡点：productKey 口径

- 总装 `SysParameter [TH Monitor QuecProductKey] = **p11zM5**`（HD-9W兆驰）。
- `APIBP_QuectelEnvPull` 明确拒绝入参 productKey（防跨客户串户），对台账每台 quectel 设备用
  **钉死的 p11zM5** 调网关 history 接口。
- 实测平台设备查询（`/v2/devicemgr/r3/openapi/product/device/overview?deviceKey=...`）：
  - `productKey=p11zM5&deviceKey=5CBA754DFCB6` → code=200，**命中 0 台**
  - `productKey=p11wi3&deviceKey=5CBA754DFCB6` → code=200，**命中 1 台**
- ⇒ 5CBA754DFCB6 属于 **p11wi3（HD-9W）**这条产品线，不是 HD-9W兆驰。
  **照现在的取数过程，台账登记了它也拉不到数**（history 用 p11zM5 查会查不到）。
  要取数必须改口径：要么把钉死的 productKey 换成 p11wi3（则现有 16 台兆驰设备全部断），
  要么改过程支持多 productKey（按设备所属产品线取）。
- p11wi3 的设备清单接口返回体异常：一次返回 20000 条且大量重复 deviceKey，
  无法用平台接口可靠枚举该产品下的设备清单（本次用 deviceKey 定向命中）。



## 二、平台 vs MES 台账逐台比对

| 口径 | 平台（2026-12-14 拉） | MES 台账（2026-12-14 查） |
|---|---|---|
| p11zM5 HD-9W兆驰 | 18 台 | 16 台（缺 E6F8、E843） |
| p11wi3 HD-9W | 清单接口不可靠枚举；定向命中 5CBA754DFCB6（今天新增） | 0 台 |
| p11xUW 兆驰股份-WT308W | 5 台 | 0 台（仍缺，另案） |

台账 16 台的明细（Floor/LocationNo 为看板挂点）：

| SN | Floor | LocationNo | 房间 | 登记时间 |
|---|---|---|---|---|
| 2CC68283E7CB | -1 | 1 | 光学模切车间 | 12-10 14:22 |
| 2CC68283E684 | -1 | 2 | 光学印刷车间 | 12-10 15:42 |
| 3C1ACCF238E9 | -1 | 3 | 光学模组仓1 | 11-03 |
| 3C1ACCF238D6 | -1 | 4 | 光学模组仓2 | 11-03 |
| 2CC68283E7D5 | -1 | 5 | 光学原材仓 | 12-10 14:22 |
| 2CC68283E954 | -1 | 6 | TV成品滑道线 | 12-10 17:47 |
| 2CC68283EC9D | 1 | 2 | TV成品滑道线 | 12-10 17:47 |
| 3007667 | 3 | 1 | 尘埃粒子1（PLC） | 12-08 |
| 2CC68283E5FD | 3 | 5 | A1 仓库 | 12-10 15:42 |
| 2CC68283E96F | 3 | 6 | A2 上料组 | 12-10 15:42 |
| SZ4F1M | 4 | 1 | 尘埃粒子2（PLC） | 12-08 |
| SZ4F8-1M | 4 | 2 | 尘埃粒子3（PLC） | 12-08 |
| 2CC68283E73F | 4 | 3 | A4 仓库办公区 | 12-10 15:42 |
| 2CC68283E5F9 | 4 | 5 | A1 仓库 | 12-10 15:42 |
| 2CC68283E9FF | 4 | 6 | A2 上料组 | 12-10 15:42 |
| SZ5F1M | 5 | 1 | 尘埃粒子4（PLC） | 12-08 |
| SZ5F7M | 5 | 2 | 尘埃粒子5（PLC） | 12-08 |
| 2CC68283E65C | 5 | 3 | A4 仓库办公区 | 12-10 15:42 |
| 2CC68283EC9F | 5 | 5 | A2 仓库办公区 | 12-10 15:42 |
| 2CC68283E689 | 5 | 6 | A2 上料组 | 12-10 15:42 |
| 2CC68283E664 | 7 | 2 | A3 恒温房 | 12-10 15:42 |

（另 3 台 1weilian 的 TV3/4/5 楼仓库 IsActivity=0，已于 12-11 下线，不在看板；1 台 TH4xW 已取消。）

## 三、和 12-10 快照的差异

| 项 | 12-10 快照 | 12-14 拉取 |
|---|---|---|
| 平台设备总数 | 18 | 23 |
| p11zM5 | 13 | 18 |
| p11xUW | 5 | 5 |

12-10 快照之后平台新增 5 条记录，其中 3 条（2CC68283EC9D / E954 / E73F）是 12-10 当天创建、
当时快照没抓全、**MES 台账早已登记**，不是新设备；真正新增的是 E6F8、E843 这 2 台（12-13 创建）。
12-14 又出现第 3 台新设备 **5CBA754DFCB6（12-14 15:58 创建，p11wi3 产品线）**，它不在 12-10 的
兆驰清单范围内（p11wi3 是另一个产品），所以是单独补进来的。

## 四、口径

- 平台清单 = `GET /v2/devicemgr/r3/openapi/product/device/overview`，按 productKey 分页拉全量；
  产品清单 = `GET /v2/quecproductmgr/r3/openapi/products`（本账号可见 81 个产品）。
- 分组口径（2026-12-10 用户确认）：`projectId=QP001LYY` 下 81 个产品，设备组接口本账号恒 0，不是本账号口径。
- MES 台账口径：`dbo.TemperatureDevice`，`Platform=quectel AND IsActivity=1 AND IsCancel=0` 才会被取数过程和看板挂上。
- 看板挂点条件：`Floor + LocationNo`，LocationNo 从左到右 1..N；各层设计格数上限写在过程
  `dbo.WebAPI_THKanbanFlash`（二层 1~13 读基板库，其余读本库）。

## 五、待确认 / 未完成

1. ~~productKey 口径要定~~ **已定（2026-12-14）**：取数过程支持多 productKey，清单钉在
   `SysParameter [TH Monitor QuecProductKeys]`，只放兆驰账号下的产品节点（`p11zM5,p11wi3`）。
   源码已改、本机开发库已同步，**正式库未发布** —— 见 `tasks/zongzhuang-mes-prod/dev/quectel-multiproductkey/`。
2. **新设备装在哪**：E6F8、E843、5CBA754DFCB6 三台的楼层、房间名、左右位（LocationNo）平台侧查不到，
   需要现场/用户给，否则无法登记台账，也无法在 3D 看板定位。
3. **台账登记未做**：本次只做只读核查，未向任何库写数据、未改过程、未改看板。
4. **看板空位未核**：新设备落到哪一层、占哪一格，是否超出该层设计格数（超出则要改看板过程的设计格与坐标），
   待 2 有答案后再核。
5. **WT308W 5 台（p11xUW）仍未登记**：同样是另一个产品线，受同一个 productKey 口径卡着，另案。
6. **设备在线状态**：5CBA754DFCB6 deviceStatus=0（离线）、E6F8/E843 状态为空 = 都不在线，
   登记后首轮可能没数据；需确认现场是否已通电/联网。截图里 26.3℃/52.9% 是平台侧的历史值，
   MES 库里查不到该 SN 的任何数据行。
7. 掉线/数据准确性等历史问题见 `tasks/zongzhuang-mes-prod/ops/th-kanban-offline-devices/README.md`
   与 `tasks/zongzhuang-mes-prod/ops/th-device-data-accuracy/README.md`，本次未重复排查。

