# 需求：值班/早班排班维护页（基板正式库）

- 目标库：`jiban-mes-prod`（基板正式）
- 交付形态：**MES 静态事务对象**（`MESTxnObject` / `PluginMESStaticTxn.dll`，PC 端一个页面两个网格）
- 交付目录：`tasks/jiban-mes-prod/dev/duty-schedule/`
- 状态：**2026-12-10 已发布基板正式库**（首次 `3a93f12972a94d09b358f61064ffcb6f`，客户端编译报错修正后二次 `22ed9b0f4492492fb7514deb3eef8705`，均 released）；网格增删行已按用户确认纳入

## 一、需求口径

| 项 | 内容 |
|---|---|
| 页面 | 一个页面，两个网格 |
| 网格 1 | 周六值班排班信息 |
| 网格 2 | 每月早班排班信息 |
| 人员 | 固定四人：卓镇宇 1003439、熊思思 1003153、杨欣雨 1003076、饶友明 2061399 |
| 按钮 | 「保存」「推送」两个 |
| 存储 | 两类排班各存一张物理表 |
| 编辑 | 网格可直接改（值列表选人），点保存落库 |

## 二、为什么用静态事务对象

标准元对象一个元对象只有一个网格 + 一个详情表单，做不出「同一页面两个网格」。
静态事务对象（`MESTxnObject`）原生支持多网格 + 多按钮 + 客户端脚本（`ObjectScript`），
可实现网格直接编辑后回传保存 —— 参照已上线的 `ToolingPrepCheck`（2 网格 4 按钮）
与总装 `SnBatchQuery`（`ObjectScript` 读 UltraGrid 回传）。

## 三、对象结构

| 件 | 取值 |
|---|---|
| 插件 | `SysPlugIn` 新行，命令 `SDTY`（已查全库未占用），`PluginFileName='PluginMESStaticTxn.dll'`，`PluginType='1'`，`PluginParameter='[MESTXN:DutySchedule][N]'` |
| 参数映射 | `SysParameter` 新行，`ParameterName='[MESTXN:DutySchedule][N]'`，`ParameterValue='DutySchedule'` |
| 事务对象 | `MESTxnObject` 新行 `DutySchedule`，`MESTxnObjectType='50'`，`ColumnCount=4` / `FieldWidth=200` / `FieldSpace=20`（照 `ToolingPrepCheck`） |
| 文案 | `SysText`：`TextModule`=参数名/方法名/网格名，`Text2` 简体；另加 `TextModule=PluginId` 一行（插件多语言区，三列都填） |

### 页面参数（`MESTxnObjectParameter`）

| 参数名 | 类型 | 网格 | 说明 |
|---|---|---|---|
| `DutyMonth` | D | 否 | 查询月份（输入框，月份范围），控制两个网格 |
| `SaturdayDutyGrid` | C | 是 | 周六值班排班 |
| `EarlyShiftGrid` | C | 是 | 每月早班排班 |
| `DutySavePayload` | C | 否 | 隐藏，客户端回传两个网格的编辑内容 |
| `DutyPushPayload` | C | 否 | 隐藏，推送用快照 |

网格 `ControlLine=13`（照 `ToolingPrepCheck` 两个网格的实际值，不是模板里的 10）。

### 方法（`MESTxnObjectMethod`）

| 方法 | 过程 | 刷新网格 | 可见 |
|---|---|---|---|
| `LoadSaturdayDuty` | `Txn_DutyScheduleLoad` | `SaturdayDutyGrid` | 否（隐藏） |
| `LoadEarlyShift` | `Txn_DutyScheduleLoad` | `EarlyShiftGrid` | 否（隐藏） |
| `SaveSchedule` | `Txn_DutyScheduleSave` | — | **是（保存按钮）** |
| `PushSchedule` | `Txn_DutySchedulePush` | — | **是（推送按钮）** |
| `ReloadSchedules` | `Txn_DutyScheduleLoad` | — | 否（保存后刷新两网格用） |

## 四、物理表

### `SaturdayDutySchedule`（周六值班排班）

| 列 | 类型 | 默认 | 说明 |
|---|---|---|---|
| `SaturdayDutyScheduleId` | CHAR(12) | 无（函数取号） | 主键 `PK_SaturdayDutySchedule` |
| `DutyDate` | DATETIME | GETDATE() | 周六日期 |
| `EmployeeNo` | NVARCHAR(100) | '' | 值班工号 |
| `EmployeeName` | NVARCHAR(100) | '' | 值班姓名 |
| `Remark` | NVARCHAR(200) | '' | 备注 |
| `CreateDate` / `ModifyDate` / `IsCancel` | | | 业务表审计字段 |

### `MonthlyEarlyShiftSchedule`（每月早班排班）

| 列 | 类型 | 默认 | 说明 |
|---|---|---|---|
| `MonthlyEarlyShiftScheduleId` | CHAR(12) | 无 | 主键 `PK_MonthlyEarlyShiftSchedule` |
| `ShiftDate` | DATETIME | GETDATE() | 早班日期 |
| `ShiftName` | NVARCHAR(30) | '早班' | 班次 |
| `EmployeeNo` | NVARCHAR(100) | '' | 早班工号 |
| `EmployeeName` | NVARCHAR(100) | '' | 早班姓名 |
| `Remark` | NVARCHAR(200) | '' | 备注 |
| `CreateDate` / `ModifyDate` / `IsCancel` | | | 业务表审计字段 |

两张表都要：`SysObject` 登记（`SysObjectSaveData`，4 位前缀先查重）+ 序列 `{表名}_PK` + 每列 `MS_Description`。

## 五、过程

| 过程 | 作用 |
|---|---|
| `DutyEmployee_ViewList` | 值列表：四个人的「工号 姓名」（两网格的人员列共用） |
| `Txn_DutyScheduleLoad` | 按 `@DutyMonth` 取两张表的当月数据回网格（两套结果集，列名全英文） |
| `Txn_DutyScheduleSave` | 解析客户端回传的网格内容，按「日期 + 表」做 upsert，写库后回读校验 |
| `Txn_DutySchedulePush` | 取当月两张表，拼排班文本，调 `API_SendWXGroupMsg` 推企微群 |

- 接口参数照 `references/proc-interface.md`：14 个固定 `@I_*`，`@I_Sender` 在最前，业务参数在后，顺序与 `TxnParameter` 一致。
- 通用红线照 `stored-procedure-rules`：禁显式事务、TRY/CATCH 写 `SqlProcedureIssueLog`、返回 `0`/`-1`、消息带 `ServerMessage:`。

### 网格直接编辑怎么保存

1. 网格人员列挂值列表 `DutyEmployee_ViewList`，点单元格下拉选人。
2. 保存按钮 → `ObjectScript.ButtonClick` → 读 `Scripter.MESTxnPanel.Controls["SaturdayDutyGrid"]` / `["EarlyShiftGrid"]`（UltraGrid，取 `grid.DisplayLayout.Bands[0].Columns` 的列和 `row.Cells[key].Value`）→ 拼成 JSON → `Scripter.SetParameterValue("DutySavePayload", json)` → `Scripter.RunMethod("SaveSchedule")`。
3. 服务端 `Txn_DutyScheduleSave` 解析 JSON 后 upsert；返回后脚本再 `RunMethod("ReloadSchedules")` 刷新。

## 六、推送

- 企微群机器人。基板正式库已有 `API_SendWXGroupMsg`（群消息 + `@工号`），直接用。
- 群机器人 Key 不写死在过程里，走 `SysParameter`：
  - `DutyScheduleWXKey` — 群机器人 Key（**由用户在客户端/参数里填，本交付留空占位**）
  - `DutyScheduleWXMentions` — 要 @ 的工号列表（默认四人）
  - `DutySchedulePushEnabled` — 开关（1=启用）
- 推送内容：先推「周六值班排班」，再推「每月早班排班」，各自一个文本块。

## 七、交付文件

```
tasks/jiban-mes-prod/dev/duty-schedule/
├── plan.md                      本文件
├── SaturdayDutySchedule_MTable.sql
├── MonthlyEarlyShiftSchedule_MTable.sql
├── proc/
│   ├── DutyEmployee_ViewList.sql
│   ├── Txn_DutyScheduleLoad.sql
│   ├── Txn_DutyScheduleSave.sql
│   └── Txn_DutySchedulePush.sql
├── DutySchedule_page.sql        插件 + 对象 + 参数 + 方法 + SysText（幂等）
├── DutySchedule_page.rollback.sql
├── DutySchedule_Plugin_i18n.sql
├── ObjectScript.cs
├── ObjectScript.publish.sql
└── README.md                    口径 + 客户端手工步骤（菜单/权限/参数 Key）
```

部署：`scripts/proc_sql.ps1`（先 `validate_sql_parse.ps1` → `-DryRun` → 正式）。
⚠️ 正式库与测试库页面件不同源，页面件不在测试库试跑。

## 八、风险与现场步骤

| 项 | 说明 |
|---|---|
| 菜单与权限 | 静态事务的 `SysMenu.AccessList` 是加密签名，脚本造不出 → **业务侧在客户端手工挂菜单、分权限**（README 写明挂在哪个用户组下） |
| 客户端重新登入 | 页面件改完必须重新登入才看到新页签 |
| 网格编辑 | 依赖 UltraGrid 控件，个别客户端版本用 DataGrid → 脚本按 `sn-batch-query-excel` 的兜底写法（先试 `Controls["网格名"]`，失败再试 `Controls["DataGrid"]`） |
| 群 Key | `DutyScheduleWXKey` 要业务侧填，否则推送按钮会提示未配置 |
| 编译 | `ObjectScript` 用 `scripts/compile_object_script.ps1` 校验，客户端目录指 `C:\OrBit Systems MOM\OrBit-Browser+\` |

## 九、待确认

| # | 问题 | 当前默认 |
|---|---|---|
| 1 | 周六值班网格的粒度：每行一个周六日期？ | 每行 = 一个周六日期 + 值班人 + 备注 |
| 2 | 每月早班网格的粒度：每天一行，还是每人每月一行？ | 每行 = 一个早班日期 + 班次 + 早班人 + 备注 |
| 3 | 「每月早班」的班次名是否固定为「早班」？ | 固定「早班」，列可改 |
| 4 | 推送内容格式与推送时机 | 一次推两张表的当月排班；是否要 @ 四人 |
| 5 | 页面挂在哪个菜单组 / 用户组下 | 待定，README 里给手工步骤 |
