---
title: 需求10：怀兴（移远）温湿度设备清单核对与 MES 台账登记
status: 进行中（2026-12-10 平台清单已取到：兆驰 2 产品 18 台、新激活 11 台；3 台已登记进总装 TPDD 台账并上线 ddf7c0dea7be4ddf9c5ad1a53e7d95b9；其余 8 台新设备 + WT308W 4 台待定）
type: 新功能开发
library: zongzhuang-mes-prod（总装正式为现有链路所在；数码厂区为 0 基础）
link: tasks/zongzhuang-mes-prod/ops/huaixing-device-discovery/
recorded: 2026-12-08
---

# 需求10：怀兴（移远）温湿度设备清单核对与 MES 台账登记

怀兴（移远 OneNET 平台）侧新买了温湿度监控设备。需求：**确认这些新设备是否已在移远平台上**，并把它们登记进 MES 温湿度台账 `dbo.TemperatureDevice`、接上取数链路，让数据能进库、进看板。

## 一、现状（2026-12-08 实测）

### MES 侧台账：四套库都查过，新设备一台没登记

| 库 | 温湿度台账 | 结果 |
|---|---|---|
| 总装正式 `OrBitXIZC @ 172.16.8.31` | `dbo.TemperatureDevice` 6 行 | 易维联 4 台 + 怀兴/移远 2 台（`3C1ACCF238D6` / `3C1ACCF238E9`，`Platform=quectel`，已启用）——**都是 11-04 迁移前就有的旧批** |
| 总装测试 `TV @ 172.16.9.112` | 同 6 行 | 与正式一致 |
| 基板正式 `172.16.9.111` | 16 行 | 全是易维联 SN（`C0022020xxxx`），**无移远/怀兴设备** |
| 基板测试 `192.168.0.21` | 15 行 | 比正式少 1 台 |
| 数码正式 `OrBitXIZC @ 172.16.8.111` | **无此线** | 没有 `TemperatureDevice` / `TemperatureDeviceData` / `TemperatureDeviceDataWarn` 表，`SysParameter` 无任何 `TH Monitor` / `Quec` 键。怀兴设备若装数码厂区，**台账和取数链路都要从 0 建** |

⇒ 结论：**新买的设备在 MES 各库台账里一台都没有登记。**

### 平台侧：拿不到设备清单

| # | 通道 | 结果 |
|---|---|---|
| 1 | 正式库 CLR 直连移远 `iot-api.quectelcn.com` | ❌ 正式 TV 库服务器**无公网出口** |
| 2 | 基板测试库 CLR 直连移远 | ❌ `400 错误的请求`（无上游 body）= 移远 WAF 按源 IP 拦 |
| 3 | 走网关 `history` API 不带 / 空 / 不存在的 deviceKey | ✅ 探测器语义已坐实：不存在 → `70089`；存在 → `200` + 数据 |
| 4 | 移远设备列表接口 `/v2/devicemgr/r3/openapi/product/device/overview` | ❌ **网关上没有注册**（网关只有 `/quectel/token`、`/quectel/history` 两条 `WG_` 件，代理固定 backendUrl，库侧改不了路径） |

⇒ 要拿到平台设备清单只有两条路：
1. master 在 RestCloud 管理端再注册一条 `WG_` API（backendUrl = `/v2/devicemgr/r3/openapi/product/device/overview`）并发布；
2. 向怀兴/供应商要当前设备清单（2026-10-28、11-04 两次都是这么拿的）。

⛔ 库内 CLR 直连移远这条路已彻底排除。

### 候选新设备的探测结果

客户附件 `inbox/API文档-兆驰.txt`（GBK）里唯一的设备线索：`deviceKey = 50cf14fbd5a5`（设备 MAC `50:cf:14:fb:d5:a5`）。形态（12 位 MAC）与已登记的两台（`3C1ACCF238E9` / `3C1ACCF238D6`）**完全不同** ⇒ 高度疑似新设备。

| productKey | deviceKey | 移远返回 | 判定 |
|---|---|---|---|
| `p11zM5` | `3C1ACCF238E9` | `code=200`，total=451 | ✅ 正对照，探测器有效 |
| `p11zM5` | `50cf14fbd5a5` | `code=70089` | ❌ 查不到 / 无权限 |
| `p11LpS` | `50cf14fbd5a5` | `code=70089` | ❌ |
| `p11LpS` | `VDU1387486383406640` | `code=70089` | ❌ |
| `p11wi3` | `VDU1387486383406640` | `code=70089` | ❌ |
| `p11zM5` | `ZZBOGUS01` | `code=70089` | ❌ 语义基准（不存在 ⇒ 70089） |

⚠️ `70089` 两种含义**无法区分**：① 设备不在该 productKey 下；② 这把 AK 对该产品没权限（AK 可见 79 个产品）。要分辨只能拿到产品清单（`/v2/quecproductmgr/r3/openapi/products`，同样走不通）。

## 二、待办（未完成部分）

> **2026-12-10 更新（重要）**：平台设备清单**已取到**。关键突破 = **本机可直连 `iot-api.quectelcn.com`**，
> 之前"库内 CLR 直连走不通"是因为**库服务器无公网出口**，不是接口不通。
> 用 `fetch-zhaochi-devices.py` 在本机跑通：平台可见产品 81 个，名字含「兆驰」的 2 个，
> `p11zM5`(HD-9W兆驰) 13 台 + `p11xUW`(兆驰股份-WT308W) 5 台 = **18 台**。
> 其中 **2026-12-08 ~ 12-10 新激活 11 台**（`2CC68283E***`），最晚两台 `2CC68283E7CB`(12-10 11:21)、
> `2CC68283E7D5`(12-10 10:57) 就是"刚连接上"的。
> 之前怀疑的 `50cf14fbd5a5` **不在平台任何兆驰产品下**，不是新设备。
> 完整清单与口径见 `tasks/zongzhuang-mes-prod/ops/huaixing-device-discovery/out/README-2026-12-10.md`。
> ⇒ 下面第 1 项（跑清单脚本）**已完成**；MES 台账登记仍未做。
>
> **2026-12-10 口径修正**：用户指出"**不是名字含兆驰，是分组**"。
> 已按分组口径复核：分组接口 = `GET /v2/quecproductmgr/r1/openapi/project/overview`，
> 本账号名下**只有 1 个分组**（`projectId=QP001LYY`，`productNum=81`），
> `GET .../project/QP001LYY/product/overview` 组下 81 个产品，**含 HD-9W兆驰(p11zM5) 与 兆驰股份-WT308W(p11xUW)** ——
> 用户口径成立。**"设备组"(`/v2/devicegroup/...`) 本账号恒返回 total=0，不是本账号口径**。
> 在线设备按 `deviceStatus=1` 实测：**刚连上的是 `2CC68283E7CB`（12-10 11:21 创建、12:03 仍在线）**，
> 另有 `2CC68283EC9F`、`2CC68283E684` 在线。
> 详细接口路径与两种口径对比见
> `tasks/zongzhuang-mes-prod/ops/huaixing-device-discovery/out/README-2026-12-10-分组口径.md`。

1. **跑通设备清单脚本**（主要卡点）。`tasks/zongzhuang-mes-prod/ops/huaixing-device-discovery/fetch-zhaochi-devices.py` 已写好，只做过语法检查，**本会话未能执行**（`.venv` 执行被 harness 安全检查挡住）。首次运行若报「没有产品名里含兆驰的产品」，脚本会列出可见产品 `productKey | 名称`，据此用 `--product-key` 精确指定。
2. **向怀兴/供应商要设备清单**（模板已备好：`tasks/zongzhuang-mes-prod/ops/huaixing-device-discovery/inbox/设备清单-模板.csv`），至少要有 `deviceKey`。
3. **逐台核对**：平台有无（`history` 探测器 `200`/`70089`）× MES 台账有无（已登记 / 未登记 / `IsCancel=1` / `IsActivity=0`），出差异表。
4. **登记新设备**：`dbo.TemperatureDevice` 补行，`Platform` 必须填 `quectel`（填错会拿移远 deviceKey 去找易维联取数 → 上游 `code=117` → 整批 `RETURN -1`）；`sn + RecordDate` 有唯一索引，重复设备号会撞键整批回滚；看板按「楼层+房间」定位，清单里要带楼层。
5. **确认 14:10 / 14:20 两轮编排是否成功**（需查 ESB 调度日志，我方通道读不到网关平台库）。
6. **正式网关 8021 不可达**（14:2x 之后 `http://172.16.8.220:8021` 连不上；测试网关 8020 正常）。正式库三个地址键（`GatewayUrl` / `WarningUrl` / `QuecGatewayUrl`）都指向 8021 ⇒ 网关一挂，易维联与怀兴两条线同时断流。数据写入侧 `MAX(CreateTime)=2026-12-08 14:20:15`，14:20 之前没断流。
7. **移远 `total` 仅 459/451**（11-04 至今理论约 4300 条）⇒ 平台侧疑似有历史数据保留期（是否 30/60 天滚动删除未确认）。

## 三、跑清单的命令

```bash
.venv/Scripts/python.exe -I -X utf8 tasks/zongzhuang-mes-prod/ops/huaixing-device-discovery/fetch-zhaochi-devices.py
# 指定产品、不按名字过滤
.venv/Scripts/python.exe -I -X utf8 .../fetch-zhaochi-devices.py --product-key p11zM5
# 输出到别处
.venv/Scripts/python.exe -I -X utf8 .../fetch-zhaochi-devices.py --out var/out/quec
```

产物：`out/devices.csv`（Excel 直接开）、`out/devices.md`、`out/quec_products.json`、`out/dev_<productKey>.json`。
凭据从 `inbox/API文档-兆驰.txt`（GBK）在进程内读取，不打印、不落盘；也支持环境变量 `QUECTEL_AK` / `QUECTEL_AS`。

## 四、交付物

- `tasks/zongzhuang-mes-prod/ops/huaixing-device-discovery/README.md` —— 完整探测记录（本卡的数据来源）
- `tasks/zongzhuang-mes-prod/ops/huaixing-device-discovery/fetch-zhaochi-devices.py` —— 设备清单拉取脚本
- `tasks/zongzhuang-mes-prod/ops/huaixing-device-discovery/inbox/` —— 客户附件、SDK demo、设备清单模板
