# 第一批（台账侧）验证记录 · 2026-12-08

发布清单：`sql/02a-THPlatform_ViewList.sql` → `sql/02b-tpdd-insert-plc-devices.sql`
目标库：总装 MES 正式 `zongzhuang-mes-prod`（OrBitXIZC @ 172.16.8.31）
测试库：总装 MES 测试 `zongzhuang-mes-test`（TV @ 172.16.9.112）

## 1. SHA256（orbit-shell `sha256`，2026-12-08）

| 文件 | SHA256 |
|---|---|
| `sql/02a-THPlatform_ViewList.sql` | `a00afcc39c17d6851fc0fc06d62fe6ad93428d25559f9997e382a22feca19a0f` |
| `sql/02b-tpdd-insert-plc-devices.sql` | `ac8a4d714fbb3d93b5cf688470e76b1e23f5e0e29bdcab24fb4ddcef0927e5eb` |
| `sql/02b-tpdd-insert-plc-devices-rollback.sql` | `d914517a461bee12a5962982e4b60e991ba398b326a6845568828237e70a03a1` |

## 2. 语法验证（orbit-shell `validate_sql_parse`，`env_name=zongzhuang-mes-test`，`SET PARSEONLY`）

| 文件 | 结果 |
|---|---|
| `sql/02a-THPlatform_ViewList.sql` | 语法验证通过 |
| `sql/02b-tpdd-insert-plc-devices.sql` | 语法验证通过 |
| `sql/02b-tpdd-insert-plc-devices-rollback.sql` | 语法验证通过 |

## 3. 发布前只读基线

正式库 `zongzhuang-mes-prod`（2026-12-08 只读核对）：

- `dbo.TemperatureDevice` 6 行，`Platform` 只有 `1weilian`(4) / `quectel`(2)，**无 `PLC`**；
  目标 5 个 SN（`3007667`/`SZ4F1M`/`SZ4F8-1M`/`SZ5F1M`/`SZ5F7M`）**均不存在**；
- `dbo.UserCode` 父节点 `URC1000003T0` 下 4 项（TH4xW / HD-9W / WT308W / TH40W-EX），
  无 `PLCM 温湿度`；
- `dbo.SysParameter` 的 `[UCOD:Supplier Device Type]` 恰 1 行，值 `URC1000003T0`；
- `dbo.THPlatform_ViewList` 现定义只返回 `1weilian` / `quectel` 两项。

测试库 `zongzhuang-mes-test`（2026-12-08 只读核对）：台账 6 行、`Platform='PLC'` 0 行、
目标 5 个 SN 0 行、码表同名项 0 行、`[UCOD:Supplier Device Type]` 参数 1 行 —— 与正式库基线一致。

## 4. 审查结论

- 编号 `7b99114ad21c4ae394c1dc0294c068d0`（deepseek-flash，`deploy=false`）→ **passed**。
- 审查确认：02a 与旧定义逐项对比仅末尾新增带默认值的 `@I_ReturnMessage`，
  `@QueryParameter` 位置与默认值不变，结果列仍 `Platform`、返回码仍 0/-1，无显式事务、
  TRY/CATCH 齐全、消息带 `ServerMessage:` 前缀，符合 stored-procedure-rules；
  02b 为纯数据最小实现（无事务/应用锁/保存点/日志表/表变量/WHILE/游标/通用回滚框架），
  取号失败即中止不写空键，幂等按（父节点+名称）与 SN `NOT EXISTS`；
  依赖顺序 02a→02b 正确；回滚按主键删（码表 `UserCodeId`、台账 `SN`），可重复执行。

## 5. 尚未实测项（发布后按验收脚本核对）

> 2026-12-08 更新：`deploy=true` 提审两次被判 **incomplete**
> （编号 `ac4b20d1d04f40f699132421979ce1a1` / `19452ea1e65a4c86b3f5866962f2defd`），
> 静态审查零阻断，缺的就是本节三项。已出可执行方案：
> `TEST-BEHAVIOR-RUNBOOK.md`（8 步手工操作单）+ `run-behavior-test.py`（一键自动跑完 8 步，
> 语法检查通过，结果写 `BEHAVIOR-RESULT.md`）。
>
> **执行命令（仓库根，只需一次）**：
> ```
> .venv/Scripts/python.exe -I tasks/zongzhuang-mes-prod/dev/th-3d-kanban-plcm/run-behavior-test.py
> ```
> 该脚本只连**测试库** `zongzhuang-mes-test`，不碰正式库；跑完自动用回滚脚本复原。

1. 02a 过程体在 `EXEC(N'…')` 动态串内，`SET PARSEONLY` 不覆盖该串 —— 需实调
   `dbo.THPlatform_ViewList` 核对返回 3 行（1weilian / quectel / PLC）、返回码 0、消息 `ServerMessage:操作成功`。
   → runbook 步骤 1 / 脚本步骤 1。
2. 测试库写行为实测（首次 / 重跑幂等 / 取号失败中止 / 中途失败 / 回滚保留范围）：
   当前会话只有只读通道，未执行。→ runbook 步骤 2~8 / 脚本自动完成。
3. 目标库写权限与执行器 `GO` 分批、遇错停止行为。
   - `GO` 分批：三份文件各 **1 个可执行批次**（02a / 02b / 回滚均以 `GO` 结尾，文件内无其它 `GO`），
     不依赖跨批次变量传递；执行器逐批执行并消费全部结果集。
   - 遇错停止：执行器（`scripts/sql_put.py`，`--reviewed-release` 模式）在任一批次抛错时
     `rollback` 并返回退出码 1，不继续后续批次；本包为「改过程 + 纯数据」两批，
     02a 失败则不会执行 02b。
   - 写权限：由正式库部署专用账号（`secrets/{env}-deployment`）提供，
     部署通道执行前会校验该账号与目标库存在；实际连通性随本次部署一并验证。
4. 发布后库内核对：`dbo.TemperatureDevice` 变 11 行（`Platform='PLC'` 5 行）、
   `dbo.UserCode` 父节点下变 5 项、下拉返回 3 项。
