# 墨西哥退料不良统计 · 口径修正（已上线）

> 任务卡：`e:/work/15-Tasks/2026-12-01-mexico-linematreturn-fix/TASK.md`
> 执行与证据：`e:/work/10-Projects/szmtc-tv-prod/support/_exec-log/20261201-MXG-LineMatReturn-Fix/`
> 状态：**已部署并核对通过**（2026-12-01）

## 问题

墨西哥「退料不良统计」的不良数只有正确值的 1/3.6 ~ 1/10.7（2026 全年现行 10 / 24 / 25，正确 36 / 218 / 268）。
链路：QMS 报表 → 总装 `OrBitXIZC`(172.16.8.31).dbo.`QMS_GetLineMatReturnData_remote` → `[10.250.9.38].TV.dbo.QMS_GetLineMatReturnData_B`。

三个断点：

1. **不良率关联漏线体维度**：分子线体级、分母楼层级，部分线体借到别人的投入算出假率。
2. **取数体多处脆弱**：无 TRY/CATCH、`@I_ReturnMessage` 从不赋值、永远 `RETURN 0`；只给一个日期时全表为空；
   空结果无声返回；合并三段结果用 `UNION` 会误去重投入行。
3. **转发壳故障静默**：`_remote` 把 `@I_ReturnMessage` 以字面量 `''` 传入且不带 OUTPUT，远程消息与错误码全丢，自己无条件 `RETURN 0`。

## 部署记录

| 时间 | 目标 | 库 | 交付件 | 结果 |
|---|---|---|---|---|
| 2026-12-01 15:04 | 墨西哥 | `TV` @ `10.250.9.38` | `MX03_QMS_GetLineMatReturnData_B_Alter.sql` | 已上线（Rev.2.00） |
| 2026-12-01 15:21 | 墨西哥 | `TV` @ `10.250.9.38` | `MX03b_QMS_GetLineMatReturnData_B_Alter.sql` | 已上线（Rev.2.01，补漏） |
| 2026-12-01 15:22 | 总装 | `OrBitXIZC` @ `172.16.8.31` | `SZ02_QMS_GetLineMatReturnData_remote_Alter.sql` | 已上线 |
| 2026-12-01 15:27 | 总装 | `OrBitXIZC` @ `172.16.8.31` | `SZ01_QMS_GetLineMatReturnData_B_Alter.sql` | 已上线（本地死副本判据 `M%` → `Z%` 回退） |

执行通道（新增，可复用）：

- `e:/work/10-Projects/szmtc-tv-prod/src/mxapply-prod.sh` — 墨西哥正式库受控写通道（锁 `10.250.9.38`/`TV`，写目标白名单，预演/`--yes`）
- `e:/work/10-Projects/szmtc-tv-prod/src/mxverify.sh` — 墨西哥只读核对通道（整份脚本 + 临时表 + 白名单 EXEC，事务回滚）
- `e:/work/10-Projects/szmtc-tv-prod/src/tvverify.sh` — 总装只读核对通道（同上；`TVVERIFY_NOTX=1` 可关事务，调用链接服务器过程时必需）

## 核对结果

墨西哥侧 `MX04_QMS_GetLineMatReturnData_B_Verify.sql`：

- 过程输出与同口径基准**逐行 0 差异**（双向 EXCEPT 均为 0 行）
- 不良数：来料不良 **36** / 来料破屏 **0** / 制程不良 **218** / 制程破屏 **268**
- 返回码 0、消息 `ServerMessage:操作成功`；`dbo.SqlProcedureIssueLog` 无本过程异常记录

总装侧 `SZ04_QMS_GetLineMatReturnData_remote_Verify.sql`：

- 正常区间 → rc=0 + 报表网格（7 月 M02/50/制程不良 = 13，与修正后基准一致）
- 开始 > 结束 → rc=-1 `ServerMessage:开始日期不能大于结束日期!`
- 不给日期 → rc=-1 `ServerMessage:查询条件不能为空!`

## Rev.2.01 为什么要再改一次（MX03b）

MX03 把去重键从 `LineMatReturnId`（退料单）换成 `LotSN`（批次），但**只改了 PARTITION BY，没加 `WHERE a.RowNum = 1`**——
`ROW_NUMBER()` 算了却没用上，于是同一批次只要在两个月份各退料一次，就两个月各计一次。
实测 2026 全年：M02 / 尺寸50 / 制程不良 7 月多算 1 批（14 应为 13），制程不良合计 219（正确 218）。

同时把厂区过滤（`Workcenter` + `WorkFloor` + `FactoryId`）从「排名之后」挪进排名 CTE：
本实例里墨西哥与越南车间线体同名（M01/M02…），跨厂区排名时别厂区的新记录会把墨西哥那条挤到 `rn>1`，整批丢失。

## 交付件

| 文件 | 用途 |
|---|---|
| `MX03_QMS_GetLineMatReturnData_B_Alter.sql` | 墨西哥取数体 Rev.2.00（口径修正 + 健壮性加固） |
| `MX03b_QMS_GetLineMatReturnData_B_Alter.sql` | 墨西哥取数体 Rev.2.01（RowNum 生效 + 厂区过滤前置）**← 当前线上版本** |
| `MX04_QMS_GetLineMatReturnData_B_Verify.sql` | 墨西哥部署后核对（逐行双向 EXCEPT） |
| `SZ02_QMS_GetLineMatReturnData_remote_Alter.sql` | 总装转发壳修正（判远程返回码 + TRY/CATCH） |
| `SZ04_QMS_GetLineMatReturnData_remote_Verify.sql` | 总装转发壳核对 |
| `SZ01_QMS_GetLineMatReturnData_B_Alter.sql` | 总装本地死副本判据回退（`M%` → `Z%`） |
| `rollback/baseline_QMS_GetLineMatReturnData_B.sql` | 墨西哥取数体回滚底本（改前正文，modify_date 2026-10-21 19:45） |
| `rollback/baseline_QMS_GetLineMatReturnData_remote.sql` | 总装转发壳回滚底本（改前正文，modify_date 2026-07-03 15:39） |
| `rollback/baseline_zongzhuang_local_QMS_GetLineMatReturnData_B.sql` | 总装本地死副本改前正文（`M%` 状态） |

## 遗留

- 尺寸缺口：2026-06 尺寸 `43` 有不良数、无不良率——投入侧尺寸取自 `Product.prdname`、不良侧取自 `LineMatReturnLot.MatSize`，
  两个来源在该行对不上，属数据侧问题。
- 报表入口（标题 / 菜单 / URL）仍未定位，报表定义不在 MES 库内。
- 墨西哥无测试实例，MX03/MX03b 只在总装测试库跑过等价逻辑，真实环境是首次编译上线（已编译通过并核对 0 差异）。
