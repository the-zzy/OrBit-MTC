# STSQ 菜单挂载：给 CK1072 开「C料库存更新查询」权限

2026-12-07 用户已手动补加权限，基板正式库的权限配置已核实。核对证据与客户端待验收事项见 [STATUS.md](STATUS.md)。下文记录补加前的排查与脚本方案。

> **2026-12-07 复查更新（当前结论，以此为准）**：不是"又没了"，是"从来没加上"。
> 12-05 那次操作把 `B.Inquiry` 组下一行**现存的 SKRP 菜单行改指向了 STSQ**（`SysModifyHistory` 留痕
> `[PlugInId]SPI10000034M->SPI10000034K`），菜单组没换；该组是「TV 通用查询组」195 人，**CK1072 不在其中**，
> 所以他从头到尾没看见过 STSQ。计划好的 `add_menu_stsq.sql` **从未执行**。
> 详见 `STATUS.md`（现状、根因、副作用、待确认清单）。

## 一句话结论（2026-12-05 首次调查口径，已被 12-07 复查推翻）

**CK1072 现在没有 STSQ 权限，而且不止他 —— STSQ 在正式库根本没挂到任何菜单组**（`SysMenu` 中该插件 0 行），
所以谁都用不了。要给他开，得先决定授权范围（组级 24 人 / 只给他一人），再执行 `add_menu_stsq.sql`。

## 事实（基板正式库 jiban-mes-prod，2026-12-05 查证）

| 项 | 值 |
|---|---|
| 用户 | CK1072 = 陈海生，`UserId=SUR1000004LY`，工号 2016157，在职，`IsAdmin=0`，工厂 `FAC10000000L` |
| 插件 | `STSQ ` → `PluginId=SPI10000034K`，「C料库存更新查询」，`Plugin Query.dll`，`IsActivity=1`、`IsHidden=0` |
| 元对象 | `MTD1000002F1` = `JBMLotAdjustRecordQuery`，描述「STSP库存批号数量变更查询」，`ObjectId=SOB10000011X` |
| 字段组/方法权限 | 唯一字段组 `MFG1000002XA`、唯一方法 `btnQuery`（`Query_JBMLotAdjustRecordQueryDoMethod`）的 `AccessCode` **都是空串** → 无字段组/方法级拦截 |
| 菜单挂载 | `SysMenu` 中 `PlugInId='SPI10000034K'` **0 行** → 卡片式入口从无 |
| 成员表 | `SysUser_UserGroup` 18 行；`UserGroupAuthorize` 中 0 行；`SysUser.GroupsId` 为 NULL（不用） |

**授权模型**（MES 实际口径）：`SysUser` → `SysUser_UserGroup`（用户组）→ `SysMenuGroup`（菜单组，`UserGroupId` 指向用户组）
→ `SysMenu`（菜单行，`PlugInId` 指向插件）。`SysMenu.AccessList` 是 `fn_EncryptString` 加密的**明文权限串**，
同组查询类菜单行解密后都是 `'(0)'`（只读）。用户能不能看见某插件，只看「所属用户组 → 菜单组 → 菜单行」这条链，插件行不在链上就一律看不到。

## CK1072 的用户组（18 个）与菜单组

| 用户组 | UserGroupId | 菜单组 | MenuGroupId |
|---|---|---|---|
| 20.来料检查 | | Inspection | SMG100000122 |
| 4.配料下架 | | 0.仓库事务 | SUU1000005PR |
| 61.工具仓仓管IQC通用组 | | 工具仓仓管IQC通用组 | SMG10000021L |
| 70.484采购单 | | B9.484采购单 | SMG10000024O |
| AGV调度中心 | | AGV调度中心 | SMG10000022H |
| DIP 单板维修 | | L2.DIP | SMG1000000ZD |
| Excel Data Import | | Excel Data Import | SMG10000022P |
| SMT备料组 | | Q.WMS查询 | SMG100000228 |
| TV SKD包装 | | L9.KD Order | SMG1000000ZU |
| TV 设备点检及保养 | | Y.Assets | SMG1000001VQ |
| 标签打印 | | 标签打印 | SMG100000244 |
| 标签打印 | | 标签打印 | SMG100000245 |
| 供应商来料报表 | | 供应商来料报表 | SMG10000025G |
| 基板仓库 | | 基板仓库 | SUU1000005RC |
| 基板资材部管理组 | **SUG1000001WO** | A.Delivery | SMG100000205 |
| 基板资材部管理组 | | B1..ReceiptReturn | SMG1000001ZX |
| 基板资材部管理组 | | B2.Warehouse Transcation | SMG100000206 |
| 基板资材部管理组 | | B3.IssueReturnMO | SMG100000208 |
| 基板资材部管理组 | | B3.ProductAllot | SMG100000209 |
| 基板资材部管理组 | | B4.IssueReturnWX | SMG10000020B |
| 基板资材部管理组 | | B5.Stocktake | SMG100000200 |
| 基板资材部管理组 | | B6.ProductChange | SMG10000020C |
| 基板资材部管理组 | | C.Enterprise | SMG100000201 |
| 基板资材部管理组 | | D.Product | SMG10000020D |
| 基板资材部管理组 | | E.Group | SMG10000020E |
| 基板资材部管理组 | | F.Bill | SMG10000020F |
| 基板资材部管理组 | | G.Plan | SMG10000020G |
| 基板资材部管理组 | | H.XIAOMI | SMG10000020U |
| 基板资材部管理组 | | **Q.Inquiry** | **SMG100000203** |
| 基板资材部管理组 | | Q.Quality | SMG10000020H |
| 来料报表状态查询 | | 来料报表状态查询 | SMG1000001XI |
| 小米采购组 | | 小米采购组 | SMG1000001XZ |
| 原材料检验入库 | | 检验入库 | SMG1000001UJ |

各用户组成员数：基板资材部管理组 24 人、基板仓库 15 人、SMT备料组 13 人。

> 坑：菜单组名有重名（「Q.Inquiry」「标签打印」等各有多个 `MenuGroupId`），认组必须用 `SysMenuGroup.UserGroupId` 区分。

## 方案

把 STSQ 挂到 **「Q.Inquiry」(`SMG100000203`，基板资材部管理组)** —— 该组现有 15 个查询/标准插件
（仓库库存查询 WRQS、拆分批号来源查询 LSTQ、超发调拨查询 PAQY、发料明细查询 MIQY、上架查询报表 RCQU、
物料超期查询 OVDE、退料查询 PBQY、原材料封存查询 WIRQ…），STSQ 属同类的库存批号查询，序号空位 `32`，
`AccessList` 用明文 `'(0)'`（与同组一致）。

- 走标准过程 `dbo.SysMenuSaveData`（`@AccessList` 收明文、过程内部加密），不手工造加密签名。
- 幂等；带库名/插件/组归属/成员关系断言；检查—写入—校验同一事务。

## 文件

| 文件 | 说明 |
|---|---|
| `add_menu_stsq.sql` | 主发布脚本（正式库执行） |
| `rollback_stsq.sql` | 回滚：按发布记录的 `MenuId` 精确删 1 行 |
| `SQL-REVIEW.md` | GPT-6.2 Sol 审查记录（第一版结论：阻断，8 条问题已逐条修） |

## 待确认 / 未完成

（2026-12-07 复查后的完整清单见 `STATUS.md`；以下为 12-05 首次调查口径，保留供追溯）

1. **授权范围（发布前必须定）**：挂 `SMG100000203` = 基板资材部管理组 **24 人**都能看到 STSQ。
   若只批陈海生一人，需改为新建专属用户组 + 菜单组 + 菜单行（`SysUserGroupSaveData` /
   `SysMenuGroupSaveData` / `SysUser_UserGroup` 三处都要动，脚本要重写）。
2. 修订版脚本**未交 GPT-6.2 Sol 复审**（第一版结论为「阻断」，已按 8 条意见改完，需再过一次才算放行）。
3. 修订版**未做语法解析验证**（`scripts/validate_sql_parse.ps1 -SqlFile … -EnvName jiban-mes-test`）；
   测试库没有 STSQ 插件，只能做语法解析，做不了实跑。
4. **正式库未执行**，等范围确认 + 复审通过后再发。

### 12-07 复查新增待确认项

5. **12-05 改行的副作用未查清**：`SPI10000034M`（SKRP「SMT套料检查报表」）在 `B.Inquiry` 组下是否还有
   别的菜单行 —— 若没有，12-05 那次改动已把 SKRP 的入口顶掉了。
6. **恢复原状的数据缺口**：`SMU1000005FX` 12-05 之前的 `AccessList` 明文无历史快照
   （`SysModifyHistory` 只留字段级 diff，不含原密文）；且该行 `Modifydate`/`ModifyUser` 至今为 NULL。
7. **本次未写库**：12-07 复查对正式库只做了只读 SELECT，未执行任何写操作。

## 验收（发布后）

1. `SELECT … FROM SysMenu WHERE PlugInId='SPI10000034K'` → 1 行，`fn_DecryptString(AccessList)='(0)'`。
2. CK1072 重新登录 → 菜单里出现「C料库存更新查询」→ 能打开、能查数。
3. 组外账号确认没有新增该入口（若走 24 人组级授权，这一步要挑一个组外账号看）。
