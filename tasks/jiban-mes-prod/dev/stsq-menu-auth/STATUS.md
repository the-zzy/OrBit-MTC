# STSQ 权限现状复查（2026-12-07）

## 手动补加后的归档记录（2026-12-07）

用户在原工作台对话确认已手动补加权限。随后对基板 MES 正式库的只读核对确认，启用中的 CK1072（`SUR1000004LY`）通过启用中的「SMT备料组」，在「Q.WMS查询」下关联 STSQ 插件 `SPI10000034K`，菜单记录为 `SMU1000005FY`。

工作台核对 trace 为 `ca8c508cab674374b31c7a142c6d521b`。数据库权限配置已确认，CK1072 登录客户端并打开报表仍待验收。历史修复脚本审查 `44fee3cabe954c81ab5d29ef52e56eb7` 仍为阻断。

## 手动补加前的复查记录

## 一句话结论

**不是"又没了"，是"从来没加上"。**

12-05 那次操作做的不是"给 CK1072 挂 STSQ"，而是**改写了一行现存的菜单行**——把挂在
`B.Inquiry` 菜单组下的 `SPI10000034M`（SKRP「SMT套料检查报表」）**改指向** `SPI10000034K`（STSQ），
菜单组没有动。CK1072 不在那个组里，所以他从头到尾都没看见过 STSQ。

当时计划好的、走标准过程带断言的 `add_menu_stsq.sql` **从未执行过**（`SQL-REVIEW.md` 结尾写明「未执行」）。

## 事实（基板正式库 `jiban-mes-prod`，2026-12-07 只读查证）

| 项 | 值 |
|---|---|
| 插件 | `SPI10000034K` = `STSQ ` =「C料库存更新查询」，`Plugin Query.dll`，`IsActivity=1`、`IsHidden=0`（2026-11-18 创建） |
| 库内 STSQ 菜单行 | **1 行**：`MenuId=SMU1000005FX`，`MenuGroupId=SUU10000023Q`，`MenuSequence=12`，`AccessList` 解密 = `'(0)'`，`CreateDate=2026-12-03 17:09:49`，`Modifydate`/`ModifyUser` 均为 NULL |
| 该行所属菜单组 | `SUU10000023Q` =「B.Inquiry」，归属用户组 `SUG1000000YE` =「TV 通用查询组」，195 人 |
| 12-05 的改动 | `SysModifyHistory`：`SMH10002AM93`，2026-12-05 09:52:20，`UserName=1003439`，`ObjectName=SysMenu`，`ModifyType=Update`，内容 `[PlugInId]SPI10000034M->SPI10000034K [MenuSequence]03->12` |
| 被顶掉的插件 | `SPI10000034M` = `SKRP ` =「SMT套料检查报表」，`CreateDate=2026-12-03 17:09:46`（与该菜单行创建时间仅差 3 秒，同批上线） |
| CK1072 | `UserId=SUR1000004LY`，工号 2016157，在职，`IsAdmin=0`；18 个用户组，**不含 `SUG1000000YE`（TV 通用查询组）** |
| CK1072 已有的相关组 | `SUG1000001YN`「SMT备料组」（13 人，菜单组 `SMG100000228`「Q.WMS查询」）、`SUG1000001WO`「基板资材部管理组」（24 人，菜单组 `SMG100000203`「Q.Inquiry」） |
| 计划脚本现状 | `add_menu_stsq.sql` 目标即 `SMG100000228`（SMT备料组），CK1072 在组内 —— 方案本身对得上，只是没发 |

口径说明：`STSQ` 只存在于**基板正式库**。总装 / 墨西哥 / 光元库的 `SysPlugIn` 里都没有 `STSQ` 插件
（只有 `STSC`/`STSP`/`STSXX`），所以本次只涉及 `jiban-mes-prod`。
`CK1072` 这个账号在总装正式库、墨西哥库也存在（同一 `UserId=SUR1000004LY`、同一工号），但那边没有 STSQ 插件；
数码库 `shuma-mes-prod` 里的 `CK1072`（`SUR1000004XS`）是另一个账号（`IsAdmin=1`），与本次无关。

## 根因

1. 12-05 的授权动作走的是**改行**而非**挂行**：在 `SysMenu` 找了一行 `MenuGroupId=SUU10000023Q` 的行，
   把它的 `PlugInId` 改成 STSQ。菜单组没换，等于"STSQ 挂进了 TV 通用查询组（195 人）"，
   而 CK1072 不在其中 → 对 CK1072 而言权限为零。
2. 该行的 `AccessList` 是 `'(0)'`（只读），密文由 `fn_EncryptString` 生成，12-05 的 Update 没有写
   `Modifydate`/`ModifyUser`（两列至今为 NULL），所以从菜单行本身看不出被改过；
   只有 `SysModifyHistory` 留了 `[PlugInId]SPI10000034M->SPI10000034K` 这一条痕迹。
3. 变更后没有按任务卡第 2 条做"CK1072 重新登录能看到菜单"的验收，所以"操作完成了"的印象和实际授权结果对不上。

## 副作用（必须先查清再动）

- `SPI10000034M`（SKRP「SMT套料检查报表」）在 `B.Inquiry` 组下**是否还有别的菜单行**，本轮未查。
  若没有，则 12-05 这次改动等于**把 SKRP 的入口顶掉了**，顺带弄坏了一个跟本需求无关的功能。
- `SUU10000023Q` 组内序号 `03` 是否已被别的行占用 —— 恢复原状时要用到。
- 该行 12-05 之前的 `AccessList` 明文没有历史快照（`SysModifyHistory` 只留字段级 diff，不含原密文）。

## 修复方案

新增 `fix_stsq_menu.sql` + `rollback_fix_stsq.sql`（**未执行；审查结论 = 阻断，见 `SQL-REVIEW.md`），
单事务两段：

1. **恢复**：把 `SMU1000005FX` 改回 `PlugInId=SPI10000034M`（SKRP）、`MenuSequence='03'`，
   交回 `B.Inquiry` 组原状；`AccessList` 密文原样保留（不清空、不重写）。
2. **挂载**：把 `SPI10000034K`（STSQ）按 `add_menu_stsq.sql` 原方案新增一行到
   `SMG100000228`「Q.WMS查询」（`SUG1000001YN` SMT备料组，13 人，CK1072 在组内），`MenuSequence='12'`，
   `AccessList='(0)'`。

走标准过程 `dbo.SysMenuSaveData`（`@AccessList` 收明文、过程内部加密），幂等，带库名/插件/菜单组归属/
成员关系断言，写后校验不通过即回滚。

授权范围仍需拍板：挂 `SMG100000228` = SMT备料组 **13 人**可见；
若只批 CK1072 一人，需改为新建专属用户组 + 菜单组 + 菜单行（`SysUserGroupSaveData` /
`SysMenuGroupSaveData` / `SysUser_UserGroup` 三处都要动，脚本要重写）。

### 审查阻断项（2026-12-07，job `44fee3cabe954c81ab5d29ef52e56eb7`）

GPT-6.2 Sol 判定 **blocked**，7 类问题待修，逐条见 `SQL-REVIEW.md`：

1. 回滚脚本被误列为发布执行项 → 移出执行序列，按发布前后行快照修正恢复条件；
2. 恢复段 UPDATE 未断言原菜单组 + 原序号 12；
3. 幂等分支提前返回会放过重复行、撤销同次 SKRP 修复、跳过末尾结果；
4. 取号/保存过程返回码未捕获，`RAISERROR` 替换参数直用 `ISNULL` 表达式（T-SQL 语法错误）；
5. 写后校验未断言恢复行终态与 `AccessList` 密文原样保留；
6. 与外层执行器的事务边界未明（无保存点的 `ROLLBACK` 会回滚外层事务）；
7. 缺 `SysMenuSaveData`/`SysGetObjectPKId` 定义、约束触发器清单、文件 SHA256、语法解析验证证据。

## 待确认 / 未完成

1. **授权范围待定**：13 人组级（`SMG100000228`）还是只给 CK1072 一人。
2. **SKRP 入口现状未查**：`B.Inquiry` 组下是否还有 SKRP 的菜单行 —— 决定要不要"恢复"还是"直接改组归属"。
3. **审查阻断项 7 条未修完**（见上节），修完才能复审。
4. **未做语法解析验证**（`scripts/validate_sql_parse.ps1 -SqlFile … -EnvName jiban-mes-test`）：
   测试库没有 STSQ 插件，只能做纯语法解析，做不了实跑。
5. **正式库未执行**任何写操作；本轮对正式库只做了只读 SELECT。
6. **未做客户端验收**：CK1072 重新登录后能否看到并打开「C料库存更新查询」。
7. **未取过程定义与约束证据**：`dbo.SysMenuSaveData` / `dbo.SysGetObjectPKId` 的正式库定义、
   `SysMenu` 上的约束与触发器清单 —— 复审前需补齐。
8. **文件 SHA256 未填**（`SQL-REVIEW.md` 的哈希表原为「待填」，本版两个新文件同样未填）。
