# SQL 发布请求：总装移远温湿度 多 productKey + 登记 5CBA754DFCB6

> 用户 2026-12-14 明确要求上线（「就是FCB6，发布吧」）。本会话为开发档，只做了准备与核对，
> **未执行发布**；发布由管理员开发档调用 `orbit-deployment.publish_sql` 完成。

## 环境与范围

- 目标环境：`zongzhuang-mes-prod`（OrBitXIZC @ 172.16.8.31）
- 执行顺序：`deploy/APIBP_QuectelEnvPull.multiproductkey.sql` → `deploy/APIBP_QuectelEnvPull.multiproductkey.sysparam.sql` → `deploy/02-register-5CBA754DFCB6.sql`
- 发布包总影响：表 新增 2 行（SysParameter 1 行、TemperatureDevice 1 行）；存储过程 修改 1 个

## 文件与类别

| 顺序 | 文件 | 类别 | 作用 |
|---|---|---|---|
| 1 | `tasks/zongzhuang-mes-prod/dev/quectel-multiproductkey/deploy/APIBP_QuectelEnvPull.multiproductkey.sql` | 存储过程-修改 | 每台设备按清单逐个 productKey 取数 |
| 2 | `tasks/zongzhuang-mes-prod/dev/quectel-multiproductkey/deploy/APIBP_QuectelEnvPull.multiproductkey.sysparam.sql` | 表-新增 | 参数行 `[TH Monitor QuecProductKeys] = p11zM5,p11wi3` |
| 3 | `tasks/zongzhuang-mes-prod/dev/quectel-multiproductkey/deploy/02-register-5CBA754DFCB6.sql` | 表-新增 | 台账登记 5CBA754DFCB6（三层 3 号槽） |

## expected_result（逐文件）

### 1. APIBP_QuectelEnvPull.multiproductkey.sql

- 执行后 `dbo.APIBP_QuectelEnvPull` 每台设备按 `[TH Monitor QuecProductKeys]` 清单顺序取数，上游 `code=200` 即止；清单未配或为空时回落单键 `[TH Monitor QuecProductKey]`。
- 保留的参数、结果列、返回码：参数签名（`@I_ProductKey` / `@I_DeviceKey` / `@I_PageSize` / `@I_ReturnMessage` / `@I_ExceptionFieldName`）不变；返回码仍为 0 / -1；`@I_ProductKey` 传非空仍拒绝；token、窗口、幂等落库、告警状态链、回执不变；只配一个 key 时报错文案与原来逐字一致。
- 预期影响行数：0（只改定义）。

### 2. APIBP_QuectelEnvPull.multiproductkey.sysparam.sql

- 执行后 `dbo.SysParameter` 新增 1 行：`[TH Monitor QuecProductKeys]` = `p11zM5,p11wi3`；`ParameterId` 由 `Fn_GetObjectPKId(12,'SysParameter', NEXT VALUE FOR dbo.SysParameter_PK)` 生成（`SysObject.ObjectPKHeader = SPR1`）。
- 重复执行：命中 NOT EXISTS 跳过，不新增行。
- 预期影响行数：1。

### 3. 02-register-5CBA754DFCB6.sql

- 执行后 `dbo.TemperatureDevice` 新增 1 行：SN `5CBA754DFCB6`，Floor 3，LocationNo 3，Location `1号楼3楼A4仓库`，Platform `quectel`，IsActivity 1，IsCancel 0，SupplierDeviceType `HD-9W`；`SysPKId` 由 `SysGetObjectPKId` 生成。
- 重复执行：命中 NOT EXISTS 跳过，不新增行。
- 预期影响行数：1。
- **顺序要求**：必须在 1、2 之后。旧过程钉死 `p11zM5`，这台取不到数会整批 `RETURN -1`，连累现有 16 台设备断更。

## 回滚

- 回滚文件（放 `evidence`）：
  - `rollback/APIBP_QuectelEnvPull.multiproductkey.rollback.sql`（= 现网原文改 ALTER）
  - `rollback/APIBP_QuectelEnvPull.multiproductkey.sysparam.rollback.sql`（删除语句默认注释）
  - `rollback/02-register-5CBA754DFCB6.rollback.sql`
- 删除条件：台账按主键 SN `5CBA754DFCB6` + `Platform='quectel'` 精确删除；参数行按 `ParameterName` 精确删除。
- 发布脚本在结果里输出的键：`SysPKId` / `ParameterId` 由取号函数生成，回滚不依赖这两个键。
- 回滚后应恢复：`SysParameter` 无 `[TH Monitor QuecProductKeys]` 行；`TemperatureDevice` 无 5CBA754DFCB6 行（历史数据表不动）；过程定义回到 2026-12-11 版。

## 证据（evidence）

- [x] 旧定义：`current/APIBP_QuectelEnvPull.prod-20261214.sql`（2026-12-14 16:16 从总装正式库拉取，sha256 `73268bdfd6fe6f345918a1db41698a34e6a834876afa5fcdabbaf2e6b353c4cf`，库里修改时间 2026-12-11 17:38:22）
- [x] 目标表结构与约束：`TemperatureDevice` 13 列、`SysParameter` 8 列（describe）；`SysObject.ObjectPKHeader`：SysParameter = `SPR1`、TemperatureDevice = `TEMP`
- [x] 发布前既有行基线（2026-12-14 发布前只读）：参数行 0；台账 5CBA754DFCB6 0 行；三层 3 号槽 0 行；quectel 启用设备 16 台
- [x] 回滚脚本全文：见上
- [x] 测试记录：三个发布文件在 `zongzhuang-mes-test` 上 `validate_sql_parse`（PARSEONLY，不执行）全部 Parse passed；过程本体已在本机 `orbit_jiban_local` ALTER 编译通过
- [x] 调用方：参数签名与返回约定未变，调用方（ESB 定时编排）无需改动；网关侧未核对

## 自检

- [x] 每个文件只有一个类别，过程脚本和纯数据脚本没有混在同一个文件
- [x] `paths` 只有执行文件，回滚和证据都在 `evidence`
- [x] 回滚按主键删除
- [x] 表-新增没有锁、事务、保存点、日志表、WHILE、游标、通用回滚框架
- [x] `procedures` 与改过的过程一致：`["dbo.APIBP_QuectelEnvPull"]`
- [x] 用户已明确要求上线

## 文件哈希（sha256，2026-12-14）

| 文件 | sha256 |
|---|---|
| `deploy/APIBP_QuectelEnvPull.multiproductkey.sql` | `68be72b1d380de32197b7175d6b291bda8005c17f9240ccdbac1d10d29e1274a` |
| `deploy/APIBP_QuectelEnvPull.multiproductkey.sysparam.sql` | `f2b0828346fc7e1483f462ab8d2bf47cd821bd7784c2ac310bd5f0f36b5b7fdf` |
| `deploy/02-register-5CBA754DFCB6.sql` | `7594e1031833dc25457e1cc0de614733c4251c8ce13f8755cc5cd1de563e912b` |

## publish_sql 调用参数（管理员开发档执行）

```text
publish_sql(
  source="zongzhuang-mes-prod",
  paths=[
    "tasks/zongzhuang-mes-prod/dev/quectel-multiproductkey/deploy/APIBP_QuectelEnvPull.multiproductkey.sql",
    "tasks/zongzhuang-mes-prod/dev/quectel-multiproductkey/deploy/APIBP_QuectelEnvPull.multiproductkey.sysparam.sql",
    "tasks/zongzhuang-mes-prod/dev/quectel-multiproductkey/deploy/02-register-5CBA754DFCB6.sql"
  ],
  expected_result="<上面「expected_result（逐文件）」三段原文>",
  procedures=["dbo.APIBP_QuectelEnvPull"],
  evidence=[
    "tasks/zongzhuang-mes-prod/dev/quectel-multiproductkey/rollback/APIBP_QuectelEnvPull.multiproductkey.rollback.sql",
    "tasks/zongzhuang-mes-prod/dev/quectel-multiproductkey/rollback/APIBP_QuectelEnvPull.multiproductkey.sysparam.rollback.sql",
    "tasks/zongzhuang-mes-prod/dev/quectel-multiproductkey/rollback/02-register-5CBA754DFCB6.rollback.sql",
    "tasks/zongzhuang-mes-prod/dev/quectel-multiproductkey/current/APIBP_QuectelEnvPull.prod-20261214.sql"
  ]
)
```

## 发布后核对（待做）

1. `SELECT ParameterName, ParameterValue FROM dbo.SysParameter WHERE ParameterName LIKE '%QuecProductKey%'` → 两行，新行 `p11zM5,p11wi3`。
2. `SELECT SN, Floor, LocationNo, Location, Platform, IsActivity, IsCancel FROM dbo.TemperatureDevice WHERE RTRIM(SN)='5CBA754DFCB6'` → 1 行。
3. 过程定义：`SELECT modify_date FROM sys.objects WHERE name='APIBP_QuectelEnvPull'` 晚于发布时刻。
4. 下一轮编排后：`SELECT COUNT(*), MAX(CreateTime) FROM dbo.TemperatureDeviceData WHERE sn='5CBA754DFCB6'`；同时核对现有 16 台的最大 `CreateTime` 没有停更。
5. 看板三层左翼 3 号格不再是无设备空位（现场/客户端验收）。
