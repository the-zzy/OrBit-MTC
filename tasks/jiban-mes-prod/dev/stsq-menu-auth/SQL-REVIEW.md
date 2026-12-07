# SQL 审查

- 需求与预期影响：给用户 CK1072（陈海生）开通 STSQ「C料库存更新查询」插件的使用权限。
  预期影响范围 = 基板正式库 `SysMenu` 新增 1 行（菜单挂载），不改插件、不改元对象、不改数据。
- 测试环境 / 目标环境：测试库 `jiban-mes-test` **没有 STSQ 插件**（实测 `SysPlugIn` 中 `RTRIM(PluginCommand)='STSQ'` 为 0 行），
  无法用同一插件做测试环境验证；目标环境 = 基板正式 `jiban-mes-prod`（172.16.9.111 / OrBitXIZC）。
- 执行入口与批次顺序：
  1. `add_menu_stsq.sql`（单批，`GO` 只在末尾，用于批处理执行器）
  2. 发布后记录返回的 `MenuId`
  3. 如需回退：`rollback_stsq.sql`（把 `@MenuIdTarget` 填成第 2 步记录的 MenuId）
- 发布文件及 SHA256：见下（发布前用 `Get-FileHash -Algorithm SHA256 -LiteralPath <文件>` 现算填入）

  | 文件 | SHA256 |
  |---|---|
  | `add_menu_stsq.sql` | 待填 |
  | `rollback_stsq.sql` | 待填 |

- 备份与回滚文件：回滚 = 删除本次新增的那一行 `SysMenu`（按 `MenuId` 精确删，不做表级备份；
  该表为菜单配置，新增行可由 `add_menu_stsq.sql` 原样重建）。

## GPT-6.2 Sol 结论（第一版：**阻断**）

审查会话：只读，`gpt-6.2-sol`（`agent/runner.py` codex 路径，mode=plan），审查记录原始输出 `var/stsq-review.txt`。

阻断项与处理：

| # | 位置 | 问题 | 处理 |
|---|---|---|---|
| 1 | 回滚脚本 | `DELETE FROM dbo.SysMenu WITH(NOLOCK)` —— SQL Server 不支持对 DELETE 目标表加 NOLOCK，执行必报错 | 已删除 NOLOCK |
| 2 | 回滚脚本 | 按 `(PlugInId, MenuGroupId)` 匹配删除，可能命中多行 / 误伤发布前已有行 | 改为按发布记录的 `MenuId` 精确删，删除行数必须 =1，否则回滚报错 |
| 3 | 两个脚本 | 未校验目标库、插件、菜单组归属、用户组成员关系，连错库或组结构变化会写错位置 | 加了 `DB_NAME()` 校验、固定 `PluginId='SPI10000034K'` 校验、菜单组归属 `SUG1000001WO` 校验、成员 `SUR1000004LY` 校验，全部失败即 `RAISERROR` 并回滚 |
| 4 | 主脚本 | `NOLOCK` 可能读到未提交数据；幂等分支把「已有但配置错误」的行当成成功跳过 | 去掉 NOLOCK；幂等分支改为「已有行必须组/插件/序号/解密后权限都符合预期才跳过，否则报错」 |
| 5 | 主脚本 | `MenuSequence='32'` 未校验是否被占 | 加了占用检查，命中即中止 |
| 6 | 主脚本 | `SysGetObjectPKId` 取号失败、`SysMenuSaveData` 报错只打印不抛，失败被当成功 | 取号失败、`@isNew<>1`、`@I_ExceptionFieldName` 非空均 `RAISERROR` 回滚 |
| 7 | 主脚本 | 写入后无断言，失败无法自动撤销 | 写后在同一事务断言唯一行 + 菜单组/插件/序号/`fn_DecryptString(AccessList)='(0)'`，不通过即回滚 |
| 8 | 主脚本 | 检查/写入未串在同一事务 | 全流程包在 `BEGIN TRANSACTION` … `COMMIT`，`XACT_ABORT ON` + `TRY/CATCH` 回滚 |

**复审状态：未做（修订版尚未再次交 GPT-6.2 Sol 复审）。**

## 验证结果

- 只读证据核查（正式库，2026-12-05）：
  - `SysPlugIn`：`STSQ ` → `SPI10000034K`，`Plugin Query.dll`，`IsActivity=1`、`IsHidden=0`；`SysMenu` 中该插件 0 行（从未挂载）。
  - `SysMetadata`：`MTD1000002F1` = `JBMLotAdjustRecordQuery`，描述「STSP库存批号数量变更查询」，`ObjectId=SOB10000011X`。
  - 元对象唯一字段组 `MFG1000002XA`、唯一方法 `btnQuery`（`Query_JBMLotAdjustRecordQueryDoMethod`）的 `AccessCode` 均为空串。
  - `SysMenuGroup`：`SMG100000203` = `Q.Inquiry`，`UserGroupId='SUG1000001WO'`（基板资材部管理组）。
  - 该组 15 行既有菜单的 `AccessList` 解密后为 `'(0)'`（`SMT  `、`MOSTD` 为 `'(0)-(1)-(2)-(3)'`）；序号已用 01,10,11,20,30,31,33,40,41,42,43,50,51,52,99，**32 为空位**。
  - 正式库存在 `fn_EncryptString` / `fn_DecryptString` / `SysGetObjectPKId` / `SysMenuSaveData` / `SysUserGroupSaveData` / `SysMenuGroupSaveData`。
  - `SysMenuSaveData` 正式库定义已通读：新增分支只写 5 列（MenuId/MenuGroupId/PlugInId/MenuSequence/AccessList），
    `AccessList` 入参是明文、过程内部加密；命名冲突检查为 `(PlugInId, MenuGroupId)`。
- 未完成的验证：
  - 测试库无 STSQ 插件 → **发布机制（事务/幂等/回滚）未在测试环境验证**。
  - 修订版脚本**未做语法解析检查**（`scripts/validate_sql_parse.ps1`）—— 因测试库缺插件，只能做纯语法解析，不能做实跑。
  - 修订版**未交 GPT-6.2 Sol 复审**。

## 发布前核对

- 目标库：`jiban-mes-prod` 正式（脚本内已断言 `DB_NAME()='OrBitXIZC'`）。
- 文件哈希：发布前现算并填入上表。
- 授权范围：见 README「待确认」第 1 条，**范围未确认前不执行**。
- 执行顺序：先 `add_menu_stsq.sql` → 记录 `MenuId` → 客户端用 CK1072 验收。

## 执行结果与发布后复核

- 状态：**未执行**（第一轮审查为「阻断」，修订版尚未复审，授权范围也未确认）。

---

# 2026-12-07 修复脚本审查（fix_stsq_menu.sql / rollback_fix_stsq.sql）

## 背景

12-07 复查确认：STSQ 在正式库有 1 行，但挂的是 `B.Inquiry`（`SUU10000023Q` → `SUG1000000YE`「TV 通用查询组」195 人），
CK1072 不在该组 → 权限从未生效；且该行原指向 `SPI10000034M`（SKRP「SMT套料检查报表」），
12-05 09:52 的 Update 把它改指向了 STSQ，疑似顶掉了 SKRP 的入口。详见 `STATUS.md`。

新增两个文件：

| 文件 | 说明 |
|---|---|
| `fix_stsq_menu.sql` | 主脚本：段1 恢复 SKRP 行，段2 把 STSQ 挂到 `SMG100000228`「Q.WMS查询」（SMT备料组 13 人，CK1072 在组内） |
| `rollback_fix_stsq.sql` | 回滚：删本次新增的 STSQ 行 + 把 `SMU1000005FX` 改回 SKRP/03 |

## GPT-6.2 Sol 结论（job `44fee3cabe954c81ab5d29ef52e56eb7`，model `gpt-6.2-sol`）：**blocked**

审查原文要点（逐条列为待修）：

| # | 问题 | 待修方向 |
|---|---|---|
| 1 | 有序发布包把 `fix_stsq_menu.sql` 与 `rollback_fix_stsq.sql` **都列为执行项**；01 成功后 02 的 `@MenuIdStsq` 仍是占位值必报错。即使填对值，02 也会删掉刚新增的 STSQ 行，且不会把已恢复为 SKRP/03 的 `SMU1000005FX` 还原为发布前的 STSQ/12 | 回滚脚本**移出发布执行序列**（仅作人工应急备用）；按发布前后行快照修正恢复条件；删除范围限定为"本次新增且仍符合目标菜单组及配置"的行 |
| 2 | 恢复段的 UPDATE 只按 `MenuId` + `PlugInId` 匹配，**未断言原菜单组和序号 12** | 恢复段补断言：`MenuGroupId='SUU10000023Q'` 且 `MenuSequence='12'`，不符即中止 |
| 3 | 步骤 6 只需任一 STSQ 行符合配置就提前回滚返回，可能放过重复行、撤销同次对 SKRP 的修复，并跳过末尾结果 | 幂等分支改为精确匹配唯一行；不符即报错；跳过的同时仍要输出末尾结果集 |
| 4 | 步骤 7 未捕获取号及保存过程的返回码；保存消息限定为空或 0，与成功消息规范不符；`RAISERROR` 的替换参数直接用 `ISNULL` 表达式，存在 T-SQL 语法错误 | 补取号/保存过程返回码校验；消息判定按过程实际成功消息规范；替换参数先落到变量再传 |
| 5 | 步骤 8 只断言新增行，**未断言恢复行最终状态或 AccessList 密文原样保留** | 补断言：`SMU1000005FX` 最终为 `PlugInId=SPI10000034M`、`MenuSequence='03'`，且 `AccessList` 密文与发布前完全一致（进事务前先存旧密文比对新密文） |
| 6 | 两文件均无 `GO`、跨库操作或 `sqlcmd` 指令；执行器若已有外层事务，内部 `COMMIT` 只降计数，但无保存点的 `ROLLBACK` 会回滚整个外层事务 | 事务边界与外层执行器的关系需在复审时明确；若执行器自带外层事务，改用保存点（`SAVE TRAN`）而非裸 `ROLLBACK` |
| 7 | 未提供目标库现有过程定义、相关约束和触发器证据，也未提供与本版文件哈希关联的测试实际结果 | 复审前需附：`dbo.SysMenuSaveData` 正式库定义、`dbo.SysGetObjectPKId` 定义、`SysMenu` 上的约束/触发器清单、文件 SHA256、语法解析验证结果 |

## 状态

- **正式库未执行任何写操作**；12-07 复查全程只做只读 SELECT。
- 阻断项 1~7 未修完之前不得发布。
- 授权范围仍未拍板（见 `STATUS.md` 待确认项 1）。

