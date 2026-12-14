# SQL 发布请求：总装移远温湿度 登记 5CBA754DFBF0

> 用户 2026-12-14 明确要求发布（「发布」）。目标环境：总装正式库。

## 环境与范围

- 目标环境：`zongzhuang-mes-prod`（OrBitXIZC @ 172.16.8.31）
- 执行顺序：`deploy/01-register-5CBA754DFBF0.sql`（单文件）
- 发布包总影响：表 新增 1 行（TemperatureDevice）；存储过程 0 个

## 文件与类别

| 顺序 | 文件 | 类别 | 作用 |
|---|---|---|---|
| 1 | `tasks/zongzhuang-mes-prod/dev/quectel-register-fbf0/deploy/01-register-5CBA754DFBF0.sql` | 表-新增 | 台账登记 5CBA754DFBF0（一层 1 号槽，实验室） |

## expected_result（逐文件）

### 01-register-5CBA754DFBF0.sql

- 执行后 `dbo.TemperatureDevice` 新增 1 行：SN `5CBA754DFBF0`，DeviceName `HD-9W_FBF0`，Floor 1，LocationNo 1，Location `实验室`，Platform `quectel`，IsActivity 1，IsCancel 0，SupplierDeviceType `HD-9W`；`SysPKId` 由 `SysGetObjectPKId` 生成。
- 重复执行：命中 NOT EXISTS 跳过，不新增行。
- 预期影响行数：1。
- 取数口径不变：现网 `[TH Monitor QuecProductKeys] = p11zM5,p11wi3`（2026-12-14 16:50 已发布），设备挂在 `p11wi3`，登记后下一轮编排进数，不改过程。

## 回滚

- 回滚文件（放 `evidence`）：`rollback/01-register-5CBA754DFBF0.rollback.sql`
- 删除条件：按主键 SN `5CBA754DFBF0` + `Platform='quectel'` 精确删除。
- 发布脚本在结果里输出的键：`SysPKId` 由取号函数生成，回滚不依赖该键。
- 回滚后应恢复：`TemperatureDevice` 无 5CBA754DFBF0 行（历史数据表不动）。

## 证据（evidence）

- [x] 目标表结构与约束：`TemperatureDevice` 13 列，主键 SN（describe）
- [x] 发布前既有行基线（2026-12-14 发布前只读）：SN `5CBA754DFBF0` 0 行；一层 1 号槽 0 行；台账合计 26 行
- [x] 回滚脚本全文：见上
- [x] 测试记录：发布件在 `zongzhuang-mes-test` 上 `validate_sql_parse`（PARSEONLY，不执行）Parse passed
- [x] 位置口径：现网 `WebAPI_THKanbanFlash`（modify_date 2026-12-14 09:41:49）一层 `n=3 / lc=1`，LocationNo 1 = 左翼 @Slot (1,3,321.4,492.8)；截图箭头所指即该格

## 自检

- [x] 每个文件只有一个类别，没有过程脚本
- [x] `paths` 只有执行文件，回滚和证据都在 `evidence`
- [x] 回滚按主键删除
- [x] 表-新增没有锁、事务、保存点、日志表、WHILE、游标、通用回滚框架
- [x] `procedures` 为空列表（本次不改过程）
- [x] 用户已明确要求发布

## 文件哈希（sha256，2026-12-14）

| 文件 | sha256 |
|---|---|
| `deploy/01-register-5CBA754DFBF0.sql` | `1352f8490652f4d82f6e374e9dee361881c2eb64eddfa97a93237e7dd2a57ee6` |

## publish_sql 调用参数

```text
publish_sql(
  source="zongzhuang-mes-prod",
  paths=["tasks/zongzhuang-mes-prod/dev/quectel-register-fbf0/deploy/01-register-5CBA754DFBF0.sql"],
  expected_result="<上面「expected_result」原文>",
  procedures=[],
  evidence=["tasks/zongzhuang-mes-prod/dev/quectel-register-fbf0/rollback/01-register-5CBA754DFBF0.rollback.sql"]
)
```

## 发布后核对

1. `SELECT SN, Floor, LocationNo, Location, Platform, IsActivity, IsCancel FROM dbo.TemperatureDevice WHERE RTRIM(SN)='5CBA754DFBF0'` → 1 行。
2. 下一轮编排后：`SELECT COUNT(*), MAX(CreateTime) FROM dbo.TemperatureDeviceData WHERE sn='5CBA754DFBF0'`；同时核对现有 quectel 设备的最大 `CreateTime` 没有停更。
3. 看板一层左翼那格由灰变绿、房间名显示「实验室」（现场/客户端验收）。

---

# 第二次发布：房间名改为「A4仓库」（2026-12-14）

> 用户 2026-12-14 明确要求：「这个就叫A4仓库就行了」。

## 环境与范围

- 目标环境：`zongzhuang-mes-prod`（OrBitXIZC @ 172.16.8.31）
- 执行顺序：`deploy/02-rename-location-A4.sql`（单文件）
- 发布包总影响：表 修改 1 行（TemperatureDevice 的 Location / ModifyDate）；存储过程 0 个

## 文件与类别

| 顺序 | 文件 | 类别 | 作用 |
|---|---|---|---|
| 1 | `tasks/zongzhuang-mes-prod/dev/quectel-register-fbf0/deploy/02-rename-location-A4.sql` | 表-修改 | 5CBA754DFBF0 的 Location 由「实验室」改为「A4仓库」 |

## expected_result（逐文件）

### 02-rename-location-A4.sql

- 执行后 `dbo.TemperatureDevice` 中 SN `5CBA754DFBF0`（Platform `quectel`）的 `Location` 变为 `A4仓库`，`ModifyDate` 更新；Floor 1、LocationNo 1、DeviceName、SupplierDeviceType、IsActivity、IsCancel 不变。
- 定位：主键 SN + `Platform='quectel'`，全表仅 1 行；SN 不存在则影响 0 行、不报错。
- 预期影响行数：1。

## 回滚

- 回滚文件（放 `evidence`）：`rollback/02-rename-location-A4.rollback.sql`
- 条件：主键 SN `5CBA754DFBF0` + `Platform='quectel'`，把 `Location` 改回 `实验室`。
- 回滚后应恢复：首次登记后的状态（Location `实验室`）。

## 证据（evidence）

- [x] 发布前基线（只读）：SN `5CBA754DFBF0` 1 行，Location `实验室`，Floor 1 / LocationNo 1 / quectel，ModifyDate 17:25:14
- [x] 回滚脚本全文：见上
- [x] 测试记录：发布件在 `zongzhuang-mes-test` 上 `validate_sql_parse`（PARSEONLY，不执行）Parse passed

## 自检

- [x] 只有一个类别（表-修改），没有过程脚本
- [x] `paths` 只有执行文件，回滚在 `evidence`
- [x] WHERE 精确到主键
- [x] 可逆：回滚件按同一主键改回原值
- [x] `procedures` 为空列表
- [x] 用户已明确要求改名

## 文件哈希（sha256，2026-12-14）

| 文件 | sha256 |
|---|---|
| `deploy/02-rename-location-A4.sql` | `9ac888855ed67e17b4417532b8b4d4dc00c397ef005a8a9f79a1f2bbe26b7ff1` |
| `rollback/02-rename-location-A4.rollback.sql` | `8747ce90c333330ecb95e1c0b73a0e2f255656ffc1b2e34a1f540189b10c5cc6` |

## 发布后核对

1. `SELECT SN, Floor, LocationNo, Location, Platform, ModifyDate FROM dbo.TemperatureDevice WHERE RTRIM(SN)='5CBA754DFBF0'` → 1 行，Location `A4仓库`。
2. 看板一层左翼那格的房间名显示「A4仓库」（现场/客户端验收）。
