# 值班 / 早班排班维护页 —— 交付说明

- 目标库：**基板 MES 正式 `jiban-mes-prod`**（172.16.9.111 / OrBitXIZC）
- 交付形态：MES 静态事务对象（PC 端）
- 插件命令：`SDTY`，插件名「值班早班排班」
- 事务对象：`DutySchedule`（`MESTxnObjectType='50'`）

## 一、口径

| 项 | 内容 |
|---|---|
| 页面 | 一个页面两个网格：上方「周六值班排班」，下方「每月早班排班」 |
| 人员 | 固定四人：卓镇宇 1003439、熊思思 1003153、杨欣雨 1003076、饶友明 2061399 |
| 周六值班网格列 | 值班日期 / 工号 / 姓名 / 备注（一行 = 一个周六日期） |
| 早班网格列 | 早班日期 / 班次 / 工号 / 姓名 / 备注（一行 = 一个早班日期，班次默认「早班」） |
| 存储 | 两张物理表：`SaturdayDutySchedule`、`MonthlyEarlyShiftSchedule` |
| 编辑 | 网格内直接改单元格；支持新增行、删除行 |
| 保存 | 「保存」按钮。按**当月全量覆盖**语义：网格里有的行写入，网格里没有的当月行作废（`IsCancel=1`，不物理删） |
| 推送 | 「推送」按钮，把当月两张表推企业微信群（周六值班一条、每月早班一条） |

## 二、文件

| 文件 | 内容 |
|---|---|
| `plan.md` | 需求口径与实施方案 |
| `SaturdayDutySchedule_MTable.sql` | 周六值班排班表 + `SysObject` 登记（前缀 `SDS1`） |
| `MonthlyEarlyShiftSchedule_MTable.sql` | 每月早班排班表 + `SysObject` 登记（前缀 `MES1`） |
| `proc/DutyEmployee_ViewList.sql` | 四人值列表 |
| `proc/Txn_SaturdayDutyLoad.sql` | 读周六值班网格（按月份） |
| `proc/Txn_EarlyShiftLoad.sql` | 读早班网格（按月份） |
| `proc/Txn_DutyScheduleSave.sql` | 保存两个网格（JSON 入参，全量覆盖语义） |
| `proc/Txn_DutySchedulePush.sql` | 推企微群 |
| `DutySchedule_page.sql` | 插件 + 事务对象 + 5 个参数 + 4 个方法 + 文案（幂等） |
| `DutySchedule_page.rollback.sql` | 回退：只删本次新增的页面件行 |
| `ObjectScript.cs` | 客户端脚本：加载、网格编辑、保存回传、推送触发 |
| `ObjectScript.publish.sql` | ObjectScript 入库（参数化写入） |

## 三、部署顺序（正式库）

```powershell
# 1. 解析校验
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/validate_sql_parse.ps1 -SqlFile <文件> -EnvName jiban-mes-prod
# 2. dry-run → 正式
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env jiban-mes-prod -Action put -File <文件> -DryRun
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env jiban-mes-prod -Action put -File <文件>
```

顺序：

1. `SaturdayDutySchedule_MTable.sql`
2. `MonthlyEarlyShiftSchedule_MTable.sql`
3. `proc/Txn_SaturdayDutyLoad.sql`
4. `proc/Txn_EarlyShiftLoad.sql`
5. `proc/Txn_DutyScheduleSave.sql`
6. `proc/Txn_DutySchedulePush.sql`
7. `proc/DutyEmployee_ViewList.sql`
8. `DutySchedule_page.sql`
9. `ObjectScript.publish.sql`（贴入 `ObjectScript.cs` 内容）

⚠️ 正式库与测试库页面件不同源，页面件不要在测试库试跑。
⚠️ 同一批次内不能创建后立刻调用（编译期对象尚不存在），自检要分开跑。

## 四、客户端要手工做的（脚本做不了）

| # | 事项 | 说明 |
|---|---|---|
| 1 | 挂菜单、分权限 | 静态事务的 `SysMenu.AccessList` 是加密签名，脚本造不出。由业务侧在客户端把 `SDTY` 挂到指定菜单组并授权 |
| 2 | 填企微群 Key | `SysParameter` 新增 `DutyScheduleWXKey` = 群机器人 Key；不填则推送按钮提示「未配置企业微信群机器人 Key」 |
| 3 | 可选参数 | `DutySchedulePushEnabled`（1=启用，默认启用）、`DutyScheduleWXMentions`（@ 的工号，默认四人） |
| 4 | 重新登入 | 页面件改完必须重新登入才看到新插件 |
| 5 | 按钮图标 | `Save.ico` / `Push.ico` 若客户端图标库里没有，页面上按钮图标为空（文字仍在）；需要就换成客户端已有的图标名 |

## 五、验收

| 检查 | 判据 |
|---|---|
| 表 | 两张表存在，`SysObject` 里有这两行（前缀 `SDS1` / `MES1`） |
| 过程 | 五个过程存在；用真实月份跑 Load 返回当月数据 |
| 参数行 | 5 行，`IsGrid`：两个网格为 1，其余为 0；**逐列无 NULL** |
| 方法行 | 4 行，`SQLDoTxn` 指向对应过程，`RefreshGridParameter` 指向对应网格；**逐列无 NULL** |
| 插件 | `SysPlugIn` 有 `SDTY` 一行，`PluginFileName='PluginMESStaticTxn.dll'`；`SysParameter` 有 `[MESTXN:DutySchedule][N]` 映射行 |
| 插件多语言 | `SELECT p.PluginCommand, t.Text1, t.Text2, t.Text3 FROM dbo.SysPlugIn p LEFT JOIN dbo.SysText t ON p.PluginId=t.TextModule WHERE RTRIM(p.PluginCommand)='SDTY'` 三列都非空 |
| 保存 | 网格改一行 → 保存 → 重查库值已变；删一行 → 保存 → 该行 `IsCancel=1` |
| 推送 | 填了 Key 后点推送，群里收到当月两张排班 |
| 客户端 | 重新登入后页面能打开，网格可编辑、可增删行，按钮可点 |

## 六、已知限制

| # | 限制 |
|---|---|
| 1 | 网格里的「工号/姓名」是普通文本框，**不是下拉**。填工号或姓名都行，服务端会反查四人名单，认不出会报错并提示第几行。 |
| 2 | 「每月早班」按日期存，同一日期同一班次只能一行（重复会报错）。 |
| 3 | 保存是当月全量覆盖：库里当月有的、网格里没有的行会被作废。跨月行不受影响。 |
| 4 | 推送只推当月两张表；没有配置 Key 时不推送。 |
| 5 | `ObjectScript.cs` 里网格控件名与参数名一致（`SaturdayDutyGrid` / `EarlyShiftGrid`）；若客户端控件名不同，脚本会退到页面上第一个 UltraGrid，落地时需现场确认。 |
| 6 | 未做：定时自动推送、OA 对接、历史版本留痕、菜单脚本化。 |
