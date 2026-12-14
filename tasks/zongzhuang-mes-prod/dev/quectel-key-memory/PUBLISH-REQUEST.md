# SQL 发布请求：总装移远温湿度取数「命中 productKey 记忆」

> 状态：**已发布**（2026-12-14 17:31，编号 `32eb2fbad600485993b8fc6f05b08245`，状态 `released`）。

## 环境与范围

- 目标环境：`zongzhuang-mes-prod`（OrBitXIZC @ 172.16.8.31）
- 执行顺序：`deploy/01-TemperatureDevice.add-ProductKey.sql` → `deploy/02-APIBP_QuectelEnvPull.key-memory.sql`
- 发布包总影响：表 修改 1 张（加 1 列）；存储过程 修改 1 个

## 文件与类别

| 顺序 | 文件 | 类别 | 作用 |
|---|---|---|---|
| 1 | `tasks/zongzhuang-mes-prod/dev/quectel-key-memory/deploy/01-TemperatureDevice.add-ProductKey.sql` | 表-修改 | 台账加列 `ProductKey VARCHAR(30) NULL`（已存在则跳过） |
| 2 | `tasks/zongzhuang-mes-prod/dev/quectel-key-memory/deploy/02-APIBP_QuectelEnvPull.key-memory.sql` | 存储过程-修改 | 逐台取数先试台账记住的 key，命中后回写 |

## expected_result（逐文件）

### 01-TemperatureDevice.add-ProductKey.sql

- 执行后 `dbo.TemperatureDevice` 增加可空列 `ProductKey VARCHAR(30) NULL`，现有 26 行该列为 NULL；
- 重复执行：列已存在则跳过；
- 不改主视图、保存过程、元对象字段，页面不显示该列；
- 预期影响行数：0（只加列）。

### 02-APIBP_QuectelEnvPull.key-memory.sql

- 执行后 `dbo.APIBP_QuectelEnvPull` 逐台取数时：台账 `ProductKey` 记着 key 就只试它；没记着按 `[TH Monitor QuecProductKeys]` 清单顺序试；记忆的 key 取不到数时仍按清单试其余 key，命中后回写台账（首次命中或记忆过期都会更新）；
- 挂在 `p11wi3` 的 `5CBA754DFCB6` 第一轮试出命中并回写，之后每轮只发一次上游请求，不再先试注定失败的 `p11zM5`；现有 16 台 `p11zM5` 设备行为不变；
- 保留的参数、结果列、返回码：参数签名（`@I_ProductKey` / `@I_DeviceKey` / `@I_PageSize` / `@I_ReturnMessage` / `@I_ExceptionFieldName`）不变；返回码仍为 0 / -1；`@I_ProductKey` 传非空仍拒绝；token、窗口、幂等落库、告警状态链、回执不变；
- 预期影响行数：0（只改定义）；首轮取数后台账 `ProductKey` 每台各回写 1 行。

## 发布回执与现网复核（2026-12-14）

| 项 | 值 |
|---|---|
| 发布编号 | `32eb2fbad600485993b8fc6f05b08245` |
| 目标环境 | `zongzhuang-mes-prod` |
| 状态 | `released`（`get_publish_result` 复核一致） |
| 类别 | 表-修改 1 个、存储过程-修改 1 个（与请求单一致） |
| 语法验证 | 三个总装发布件在 `zongzhuang-mes-test` 全部 Parse passed |
| `APIBP_QuectelEnvPull` modify_date | `2026-12-14 17:31:11.163`（发布前 16:50:42） |
| `TemperatureDevice.ProductKey` | 已存在：`varchar(30)`、可空（sys.columns 核对） |

影响行数：回执不返回行数；加列和改定义均为 0 行。台账 `ProductKey` 的逐台回写要等下一轮编排（10 分钟一轮），**待验证**。

| 文件 | sha256 |
|---|---|
| `deploy/01-TemperatureDevice.add-ProductKey.sql` | `2fb052afd2bb92f82856618bafbdbed78d55ea2bfd212617838e54b446105160` |
| `deploy/02-APIBP_QuectelEnvPull.key-memory.sql` | `134f6940dcca899f2b1564053c874b843461305beb118b7a1bf5a351fe7c4c51` |

## 回滚

- 回滚文件（放 `evidence`）：
  - `rollback/02-APIBP_QuectelEnvPull.key-memory.rollback.sql`（= 2026-12-14 16:50 发布后的现网原文改 `ALTER`）
  - `rollback/01-TemperatureDevice.add-ProductKey.rollback.sql`（删列，语句默认注释，人工执行）
- 回滚顺序：**先回滚过程，再删列**

## 证据（evidence）

- [x] 旧定义：2026-12-14 16:50:50 `procedure_pull`（发布 `bf6e80a5efc5462bbf842c82516e6e47` 之后），sha256 `9261832a6154729b27f22ea577375dfcbf3094622e89c8e4d6f48065a99fa31f`
- [x] 发布前基线：`dbo.TemperatureDevice` 现 13 列、无 `ProductKey`（describe）；`Platform='quectel'` 启用 17 台
- [x] 台账元对象：`MTD1000002GW`「温湿度设备信息」，主视图 / 保存过程逐列写死、无 `SELECT *`，字段组登记 8 个字段 —— 加列不需元对象登记即可保持页面不变
- [x] 用户口径：设备接入后 key 基本不变
- [ ] `ProductKey` 不上台账页面 —— 按此实现，**用户尚未明确确认**
- [x] 语法验证：`zongzhuang-mes-test` 上 `validate_sql_parse`（PARSEONLY）Parse passed
- [x] 文件哈希：见「发布回执」

## 自检

- [x] 每个文件只有一个类别
- [x] `paths` 只有执行文件，回滚在 `evidence`
- [x] `procedures` 与改过的过程一致：`["dbo.APIBP_QuectelEnvPull"]`
- [x] 无显式事务，TRY/CATCH 保留
- [x] 用户已明确要求上线（2026-12-14：「发布吧，总装正式环境」）

## publish_sql 调用参数（管理员开发档执行）

```text
publish_sql(
  source="zongzhuang-mes-prod",
  paths=[
    "tasks/zongzhuang-mes-prod/dev/quectel-key-memory/deploy/01-TemperatureDevice.add-ProductKey.sql",
    "tasks/zongzhuang-mes-prod/dev/quectel-key-memory/deploy/02-APIBP_QuectelEnvPull.key-memory.sql"
  ],
  expected_result="<上面「expected_result（逐文件）」两段原文>",
  procedures=["dbo.APIBP_QuectelEnvPull"],
  evidence=[
    "tasks/zongzhuang-mes-prod/dev/quectel-key-memory/rollback/02-APIBP_QuectelEnvPull.key-memory.rollback.sql",
    "tasks/zongzhuang-mes-prod/dev/quectel-key-memory/rollback/01-TemperatureDevice.add-ProductKey.rollback.sql"
  ]
)
```

## 发布后核对（待做）

1. `SELECT COL_LENGTH('dbo.TemperatureDevice','ProductKey')` 非空。
2. 下一轮编排后：`SELECT RTRIM(SN), ProductKey FROM dbo.TemperatureDevice WHERE Platform='quectel' AND IsActivity=1 AND ISNULL(IsCancel,0)=0` —— 17 台各有命中 key；`5CBA754DFCB6` 为 `p11wi3`，其余为 `p11zM5`。
3. 现有 16 台 `TemperatureDeviceData` 最大 `CreateTime` 没有停更。
4. `APIBP_QuectelEnvPull` 的 `modify_date` 晚于发布时刻。

## 待确认 / 未完成

1. `ProductKey` 是否上台账页面（当前按「不上」实现）。
2. 语法验证、文件哈希未做。
3. `library/zongzhuang/_procedures/APIBP_QuectelEnvPull.sql` 已同步成 2026-12-14 16:50 现网版本并叠加本次改动（未发布）；`index.json` 条目未刷新。
