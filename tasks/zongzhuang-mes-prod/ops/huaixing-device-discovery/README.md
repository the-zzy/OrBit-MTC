# 怀兴（移远）设备清单探测可行性 · 2026-12-08

> **工具**：`fetch-zhaochi-devices.py` —— 拉「怀兴（移远）平台」下全部「兆驰」产品的设备清单（只读），出 `out/devices.csv` + `out/devices.md`。用法见文末「六」。

> 需求：确认「获取设备」这条线能不能看到平台上有新设备。
> 结论：**现有链路拿不到平台设备清单**（网关只注册了 token / history 两条 API，没有设备列表 API）。
> 环境：总装正式 `OrBitXIZC @ 172.16.8.31`（只读探测）、总装测试 `TV @ 172.16.9.112`、基板测试 `JIBAN @ 192.168.0.21`。

## 一、探测过什么

| # | 通道 | 结果 |
|---|---|---|
| 1 | 正式库 CLR 直连移远 `iot-api.quectelcn.com` | ❌ 正式 TV 库服务器**无公网出口**（连 `http://www.baidu.com` 都「无法连接到远程服务器」；https 报「基础连接已经关闭」） |
| 2 | 基板测试库 CLR 直连移远 | ❌ `400 错误的请求`（无上游 body）= 移远 WAF 按源 IP 拦（与 2026-10-28 判定一致，库 IP 未进白名单） |
| 3 | 走网关 `history` API 不带 deviceKey | ❌ 平台参数校验 `400`（`deviceKey` 在件里 `required=true`） |
| 4 | 走网关 `history` API 带 `deviceKey=`（空值） | ❌ 同上 `400` |
| 5 | 走网关 `history` API 带不存在的 deviceKey（`ZZBOGUS01`） | ✅ 秒回：移远 `code=70089 You have limited permission to operate this project or product or device` |
| 6 | 走网关 `history` API 带存在的 deviceKey | ✅ `code=200`，`total=459/451`（p11zM5 下） |

## 二、口径（重要）

- **`history` 可以当探测器**：deviceKey 不存在 → 移远 `70089`；存在 → `200` + 数据。
  ⇒ 已知候选 deviceKey 可以逐个探，判断"这台是否在我们产品下"。
- **但枚举不出来**：移远的设备列表接口 `/v2/devicemgr/r3/openapi/product/device/overview`
  在网关上**没有注册**（网关只有 `/quectel/token`、`/quectel/history` 两条 `WG_` 件）。
  网关代理的是固定 backendUrl，无法从库侧改路径或换接口。
- ⇒ **要拿到平台设备清单，只有两条路**：
  1. master 在 RestCloud 管理端再注册一条 `WG_` API（backendUrl = `/v2/devicemgr/r3/openapi/product/device/overview`）并发布；
  2. 向怀兴/供应商要当前设备清单（2026-10-28、11-04 两次都是这么拿的）。
- ⛔ 库内 CLR 直连移远这条路已彻底排除（正式库无公网出口 + 基板库 IP 被 WAF 拦）。

## 三、顺带核实（现状正常）

| 项 | 实测 |
|---|---|
| 总装正式台账 `TemperatureDevice` | 6 行：怀兴 2 台（`3C1ACCF238D6` / `3C1ACCF238E9`，`Platform=quectel`，启用）+ 易维联 4 台（1 台已取消） |
| 总装测试台账 | 同 6 行，与正式一致 |
| 正式库温湿度数据 | 7,633 行；两台怀兴各 2,004 / 2,044 行，最新 `RecordDate 2026-12-08 13:57:45`（`CreateTime 14:00:13`） |
| 网关 `history`（38D6 / 38E9） | 均 `200`，`total` 459 / 451，链路正常 |
| 网关参数键 | `[TH Monitor QuecProductKey]=p11zM5`、`QuecPageSize=200`、`QuecWindowMinutes=1440`、`QuecGatewayUrl=http://172.16.8.220:8021/.../quectel/token` |
| 异常日志 | `SqlProcedureIssueLog` 无怀兴相关记录（最新一条是 12-04 的 SN 批量查询） |

### ⚠️ 探测中出现的两个瞬时异常（已复核，非持续故障）
- `deviceKey=3C1ACCF238E9&pageSize=1` → MDS 超时（挂住 >30s）；同一时刻 `pageSize=200` 与另一台设备都秒回。
- `deviceKey=3C1ACCF238E9&pageSize=200` → 一次 `502 错误的网关`，重试即 `200`。
⇒ 现象与 `pageSize` 极小/网关瞬时抖动相关；**期间 14:00 的编排写入是成功的**，未见数据断流。
⚠️ 但 14:10、14:20 两轮编排**未见新写入**（`MAX(CreateTime)` 仍为 14:00:13）——待确认是"无新数据"还是"编排失败"。

## 四·补：改查各厂库台账（2026-12-08 追加）

> 口径：不走网关，直接看**库里的设备台账**有没有登记新设备。

| 库 | 温湿度台账 | 结果 |
|---|---|---|
| **数码 MES 正式**（OrBitXIZC @ 172.16.8.111） | ❌ **没有这条线** | 无 `TemperatureDevice` / `TemperatureDeviceData` / `TemperatureDeviceDataWarn`；`SysParameter` 无任何 `TH Monitor` / `Quec` / 温湿度键；`SysMetadata` 搜 `Temp/Humid/TH/Env/Quectel/Dev` 只命中生产设备类对象（`Device`/`DeviceList`/`AssetHead`…），**无温湿度对象**；设备台账 `dbo.Device`（92 行，最新 2024-04-24）与资产 `dbo.AssetHead`（68 行，最新 2024-05-07）**均无近期新增**、也非温湿度设备 |
| 基板 MES 正式（172.16.9.111） | `dbo.TemperatureDevice` **16 行** | 全部是易维联 SN（`C0022020xxxx`）；最新新增 1 台 `C00220207ACB`（基板IQC，`TH40W-EX`，2026-11-06 建）；**无移远/怀兴设备** |
| 基板 MES 测试（192.168.0.21） | `dbo.TemperatureDevice` 15 行 | 比正式少 1 台（即上面那台） |
| 总装 MES 正式（172.16.8.31） | 6 行 | 易维联 4 台 + **怀兴/移远 2 台**（`3C1ACCF238D6` / `3C1ACCF238E9`，`Platform=quectel`）；测试库同 6 行 |

⇒ **结论：怀兴新买的设备目前在 MES 各库台账里一台都没有登记**（总装的 2 台是 11-04 迁移前就有的那批）。
⇒ 数码 MES 库**根本不做温湿度这条线**，怀兴设备若要装在数码厂区，需要新建台账 + 拉取链路（现在是 0 基础）。

## 四·二：客户发的说明书（2026-12-08 追加）

> 客户＝移远（怀兴设备侧）。说明书原文在 `E:/work`，本轮已定位。

| 文件 | 是什么 |
|---|---|
| `e:/work/15-Tasks/_archive/2026-10-15-iot-env-data-push/requirements/iot-env-push-api-spec-2026-10-15.md` | **客户原文《数据推送格式说明》**（MATTR/MEVENT 两种报文、签名 `SHA-256(secretKey+currentTime)`、物模型 13 项） |
| `e:/work/10-Projects/szmtc-tv-test/dev/mtc-temp-save/温湿度数据推送接口文档.md` | 我方基于客户原文改写的《温湿度数据推送接口文档》v1.0（含我方补充：identitytoken、7.x 响应口径） |
| `e:/work/10-Projects/szmtc-tv-test/dev/mtc-temp-save/接口联调测试记录.md` | 联调报文记录 |

### 说明书里唯一的设备线索（关键）
- 报文示例：`productKey = **p11LpS**`、`deviceKey = **VDU1387486383406640**`
- ⇒ `p11LpS` 是**第三个 productKey**，与已知的 `p11xUW`（WT308W）/ `p11wi3`（HD-9W 旧）/ `p11zM5`（HD-9W 兆驰新）都不同。
- ⚠️ **说明书里没有设备清单**，只有这一个示例 deviceKey + 示例 productKey（客户原文与联调记录都只有这一台）。
- ⇒ 若"新买的设备"属于 `p11LpS` 这个产品，那它在 MES 侧是**完全未知**的（台账没有、productKey 也没钉死）。

### 可执行的探测（下一步，一句话）
网关注册的 `history` API 会把 `productKey` 原样透传给移远 ⇒ **可以直接当探测器**：
`GET http://172.16.8.220:8021/api/thirdparty/mes/quectel/history?token=<QuecToken>&productKey=p11LpS&deviceKey=VDU1387486383406640&pageNo=1&pageSize=1`
- 返回 `code=200` ⇒ 该设备在 `p11LpS` 产品下真实存在（= 新设备已上平台）。
- 返回 `code=70089` ⇒ 不在该产品下 / 无权限（已知语义：2026-12-08 实测 `ZZBOGUS01` 即此码）。
- 建议连探：`p11LpS`×`VDU1387486383406640`、`p11zM5`×同一 deviceKey、`p11LpS`×已知的 `3C1ACCF238E9`。

## 四·三：客户附件到手后的实测（2026-12-08 15:0x）

> 客户附件已放进 `inbox/`：`API文档-兆驰.txt`（**GBK 编码**）、`API接口文档0515.docx`、两个 SDK zip、`GetTokenDemo.java`。

### 说明书里唯一的设备（关键）
`API文档-兆驰.txt`（GBK）内容要点：

| 项 | 值 |
|---|---|
| ProductKey | `p11zM5` |
| **某台设备 deviceKey** | **`50cf14fbd5a5`**（设备 MAC = `50:cf:14:fb:d5:a5`；文档说"其他设备请查看 MAC"） |
| AccessKey / ProductSecret / AMQP 队列 | 与 2026-11-04 记录一致 |

⇒ deviceKey 形态（= 12 位 MAC）与已登记的两台（`3C1ACCF238E9` / `3C1ACCF238D6`）**完全不同** ⇒ 高度疑似"新买的设备"。

### 探测器实测（网关 `history` API，2026-12-08 15:0x）

| productKey | deviceKey | 移远返回 | 判定 |
|---|---|---|---|
| `p11zM5` | `3C1ACCF238E9` | `code=200`，total=451 | ✅ 正对照，探测器有效 |
| `p11zM5` | `50cf14fbd5a5` | `code=70089` | ❌ 查不到 / 无权限 |
| `p11LpS` | `50cf14fbd5a5` | `code=70089` | ❌ |
| `p11LpS` | `VDU1387486383406640` | `code=70089` | ❌ |
| `p11wi3` | `VDU1387486383406640` | `code=70089` | ❌ |
| `p11zM5` | `ZZBOGUS01` | `code=70089` | ❌ 语义基准（不存在 ⇒ 70089） |

⚠️ `70089` 有两种含义，**无法区分**：① 设备不在该 productKey 下；② 这把 AK 对该产品没权限（AK 只可见 79 个产品，`p11LpS` 是不是我们的尚未验证）。
⇒ 要分辨只能拿到**产品清单**（`/v2/quecproductmgr/r3/openapi/products`，同样走不通，库内无公网出口）。

### 附带发现：正式网关 8021 不可达
- `http://172.16.8.220:8021` → `无法连接到远程服务器`（**14:2x 之后**；测试网关 `https://172.16.8.126:8020` 正常，`code=200`）。
- 正式库三个地址键（`GatewayUrl` / `WarningUrl` / `QuecGatewayUrl`）都指向 8021 ⇒ 网关一挂，易维联与怀兴两条线同时断流。
- 数据写入侧：`MAX(CreateTime)` = **2026-12-08 14:20:15**（14:00 / 14:10 / 14:20 三轮编排都写进去了）⇒ **14:20 之前没有断流**。

## 五、待确认 / 未完成

1. **移远平台侧是否有新设备**：本次未能取到设备清单，无法回答。需走上面两条路之一。
2. **14:10 / 14:20 两轮编排是否成功**：需查 ESB 调度日志或 ESB 编排平台记录（我方通道读不到网关平台库）。
3. `38E9` 的 `pageSize=1` 挂起、`502` 是否会复现：建议观察下几轮编排结果。
4. 移远 `total` 仅 459/451（11-04 至今约 4300 理论条）⇒ 平台侧疑似有历史数据保留期（未确认是否 30/60 天滚动删除）。

## 六、Python 版设备清单拉取（2026-12-08 新增）

`fetch-zhaochi-devices.py`（同目录）= `inbox/fetch-quectel-devices.sh` 的 Python 版，改进点：

| 点 | 说明 |
|---|---|
| 分页 | 产品清单、设备清单都按 `pageNo` 翻页直到不足 `pageSize`，不再靠一次 `pageSize=500` 猜截断 |
| 解析 | 真 JSON 解析，不再用 `sed` 抠字段；产品名/设备名兼容 `productCnName`/`productName`/`name` 等多种字段名 |
| 重试 | 网络抖动/超时自动重试（默认 2 次，退避 1.5s、3s）；401/403/400 不重试 |
| 凭据 | 从 `inbox/API文档-兆驰.txt`（GBK）读 AccessKey/AccessSecret，只在进程内用，**不打印、不落盘**；也支持环境变量 `QUECTEL_AK`/`QUECTEL_AS` |
| 输出 | `out/devices.csv`（Excel 直接开）、`out/devices.md`、`out/quec_products.json`、`out/dev_<productKey>.json` |

### 用法

```bash
.venv/Scripts/python.exe -I -X utf8 tasks/zongzhuang-mes-prod/ops/huaixing-device-discovery/fetch-zhaochi-devices.py
# 指定产品、不按名字过滤
.venv/Scripts/python.exe -I -X utf8 .../fetch-zhaochi-devices.py --product-key p11zM5
# 输出到别处
.venv/Scripts/python.exe -I -X utf8 .../fetch-zhaochi-devices.py --out var/out/quec
```

口径：产品 = 平台账号可见产品里**名字含「兆驰」**的（已知 `p11zM5` = HD-9W 兆驰）；设备 = 每个产品下 `device/overview` 全量分页。

⚠️ **本轮只做了语法检查（通过），未实际执行**（本会话没有 shell 执行能力）。首次运行若报「没有产品名里含兆驰的产品」，脚本会列出可见产品的 `productKey | 名称`，据此用 `--product-key` 精确指定。
