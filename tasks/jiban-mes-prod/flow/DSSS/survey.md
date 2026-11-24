# 炉后目检（DSSS）

库：jiban-mes-prod。插件 DSSS（炉后目检），`PluginMESStaticTxn.dll`，插件参数 `[MESTXN:DC StoveStation Scan][NoToolBar][N]`，不显示工具栏。

用来干什么：基板 SMT 炉前/炉后段的一整套采集界面——炉前自动检查、炉后自动检查、炉后目检扫描、不良采集、拼版不良采集、工单清尾、SMT 产品标识卡打印/撤销、炉后交接报表。

怎么打开：MES 客户端「炉后目检」。一个插件带 11 个静态事务对象，客户端按 `SysParameter.ParameterValueEx` 排序成页签：`1` 炉后目检 → `2` 炉后不良采集 → `4` 炉后自动检查 → `5` 工单清尾 → `6` 工单清尾[二手IC] → `7` SMT产品标识卡 → `8` 炉后交接报表 → `9` 炉后交接报表查询 → `14` 炉前自动检查 → `99` SMT产品标识撤销。

界面以工作台为准：[基板 / DSSS](http://127.0.0.1:3000/functions/jiban/DSSS)，本地缓存 `library/jiban/DSSS`（`object.json` 加各过程的 `.sql`）。本次已按标准拉取（`pull/static txn`）。

## 共同约定

- **工单号** 取值列表 `MOStoveStationScan_ViewListEx`：只列 `prdname LIKE '5%'`、近 100 天内改过、需求数 > 完成数的工单；显示 `RIGHT(MOName,10)`（10 位工单号，如 `1011283209`），页面实际用 `MOId` 关联。
- **A/B面** 取值列表 `Side_ViewList`，值来自 `[SMTMount Side]` 参数，全库固定三个：`A` / `AB` / `B`。
- **线别**：页面上「线别」字段是只读，由登录账号在 `SysUser.WorkcenterId` → `Workcenter.WorkcenterName` 带出（如 `S24`）。过程里多数校验按 `WorkcenterId` 走，个别按登录账号走（见「AB 面限制」）。
- **批号** 扫的是产品条码 `Lot.LotSN`。基板的板级条码形如 `1011283209-00526`（工单号后 10 位 + `-` + 5 位序号）。

## 怎么用

### 1. 炉后目检（DC StoveStation Scan）

扫炉后下线的板，回写完成数量、拼板清单、钢网存留时间。

- 必填：工单号、A/B面、操作员、批号、拼板数。
- 隐藏方法 `StoveStationScan` → `Txn_DCStoveStationScan` 由脚本在扫完批号后触发；`BtnClear`（清空批号）、`SubmitKey`（点收确认）显式按钮也调同一过程。
- 按钮：锁定（锁工单/面别/操作员/文件路径）、清空批号、点收确认、修改拼板数。

### 2. 炉前自动检查（DC StoveStation AutoScan Before）

回流焊炉前 AOI 扫描页。**面别只能选 A 或 AB**（B 面走另一条过程，见下）。这一页现在有现场故障，见末尾「AB 面限制」。

- 必填：工单号、拼板数、A/B面、操作员、批号。
- 隐藏方法与调用关系由 `ObjectScript` 决定：`Side = 'A'` 或 `'AB'` → `AOIAutoScan`（`Txn_AOIAutoScan_before`）；`Side = 'B'` → `AOIAutoScanBSide`（`Txn_AOIAutoScanBSide_before`）。扫满拼板数后脚本自动扫 `SUBMIT` 提交。
- 隐藏方法 `BtnIsNG`（NG 判定 → `Txn_AOIDefectAutoSubmit`）、`btnPCBType`（厂商编号）、`LoadSOP`/`OpenSOP`（作业指导书）都在脚本里按条件触发。
- 可见按钮：锁定、清空批号（`Txn_AOIAutoScan`）、启动同步/启用同步、修改拼板数、显示图片。
- 脚本还做两件事：读 AOI 结果文件（`FilePath`）判断漏板 NG；从 `CombineList` 维护本拼板的条码清单。

### 3. 炉后不良采集（DC StoveStation DefectScan）

扫板 + 缺陷位置 + 缺陷代码登记不良。

- 必填：面别、操作员、批号、缺陷位置、缺陷代码。
- `DefaultScanShow`（`Txn_DCStoveStationDefectShow`）页签激活时自动跑，扫批号就带出板信息；`DefectScanShow`/`DefectScan` 加不良记录；可见按钮：不良信息提交（`Txn_DCStoveStationDefectSubmit`）、清除数据。

### 4. 拼版不良采集（Panel Defect Collect）

按拼版批号登记不良数量、缺陷代码、备注。

- 必填：操作员、批号、不良数量。
- 隐藏方法 `GetSNInfo`/`DefectScan` 都调 `Txn_PanelDefectCollect`；可见按钮：提交。

### 5. 炉后自动检查（DC StoveStation AutoScan）

回流焊炉后 AOI 扫描页，和炉前那页字段一致，过程换成 `Txn_AOIAutoScan` / `Txn_AOIAutoScanBSide`。面别可选 A / AB / B。

### 6. 工单清尾（DC MOClearTail）

工单尾数处理，可选线别（`SMTWorkcenter_ViewList`），勾「清尾」后需要口令。

- 隐藏方法 `StoveStationScan` → `Txn_DCMOClearTail`；可见按钮：锁定、清空批号、修改拼板数。

### 7. 工单清尾[二手IC]（DC MOClearTailSecondHandIC）

同上，多一个「二手IC」字段，过程 `Txn_DCMOClearTailSecondHandIC`。

### 8. SMT产品标识卡（SMTPrdRemarkSnPrint）

扫描产品、生成标识卡条码并打印。

- 生产状态取值列表 `SMTPrdStatus_ViewList`。
- 隐藏方法 `SMTPrdScaning` → `PDA_SMTProductRemarkSn_DoMethod`（扫码动作）；可见按钮：打印条码、导出数据、撤销标识卡数量，同一个过程。
- 标识卡记录落在 `SmtProductionMark`，`QRSN` 里带工单号、产品名、时间。

### 9. 炉后交接报表（DC StoveStationScoreEntry）

交接班录入：班别、当班生产数量、累计完成数量、未完工数量、累计转板数量、交接人员、接收人员、转板数量。

- 可见按钮：输入数据（`Txn_DCStoveStationScoreDoMethod`）；隐藏 `MonameShow` 显示工单。

### 10. 炉后交接报表查询（DC StoveStationScoreEntryCheck）

按工单号查询交接记录。按钮：查询、导出（`Txn_DCStoveStationCheckDoMethod`）。

### 11. SMT产品标识撤销（SMTPrdRemarkSnRevoke）

扫批号撤销标识卡数量，隐藏按钮 `RevokeBtn` → `PDA_SMTProductRemarkSn_DoMethod`。

## 流程图

```mermaid
flowchart TD
  open[打开 炉后目检 DSSS]
  tab{切到哪个页签}
  open --> tab
  tab -->|炉前自动检查| mo[选工单号]
  mo --> side[选A/B面 A 或 AB]
  side --> op[填操作员]
  op --> scan[扫产品条码]
  scan --> full{扫满拼板数?}
  full -->|否| scan
  full -->|是| submit[脚本自动扫SUBMIT提交]
  submit --> ok{成功?}
  ok -->|否| err[弹错误提示 停在当前页]
  ok -->|是| done[回写拼板清单和完成数量]
  tab -->|炉后目检/炉后自动检查| scan2[扫产品条码]
  scan2 --> ok2{成功?}
  ok2 -->|是| done
  tab -->|不良采集| dscan[扫批号+缺陷位置+缺陷代码]
  dscan --> dsubmit[点不良信息提交]
  tab -->|产品标识卡| pscan[扫产品]
  pscan --> pprint[点打印条码]
  tab -->|清尾| ctail[选工单+线别+勾清尾+口令]
```

## AB 面限制（2026-11-24 起已取消）

原来 `AB` 面不是按线别放行，是按**登录账号**放行，白名单写在 4 个过程里：

| 过程 | 白名单账号 | 对应线别 |
|---|---|---|
| `Txn_AOIAutoScan_before`（炉前） | SC1219 SC1220 SC1227 SC1228 SC1229 SC1230 | S19 S20 S27 S28 S29 S30 |
| `Txn_AOIAutoScan`（炉后） | 同上 | 同上 |
| `Txn_DCStoveStationScan`（炉后目检） | 同上 | 同上 |
| `Txn_AOIAutoScanBSide_before`（炉前 B 面） | SC1227 SC1228 SC1229 SC1230 | S27 S28 S29 S30 |

不在白名单里的账号在「A/B面」选 `AB` 就直接被拦，提示「只有27-30线可以选择AB面，请重新选择！！」（炉后目检过程是「请重新选择！」）。选 `B` 面不受这条限制。

> **2026-11-24 起，炉前 `Txn_AOIAutoScan_before`、炉后自动检查 `Txn_AOIAutoScan`、炉后目检 `Txn_DCStoveStationScan` 三个过程的 AB 面账号卡控已整段注释掉**（现场要求），原判断以注释保留在原位。`Txn_AOIAutoScanBSide_before` 那段本来就是死代码，没动。
>
> 三个过程的 AB 面都由**上料记录**把关：`MOLotOnRecord` 必须有该工单 + 该线的上料记录，面别比较放宽为 `( Side = @Side OR Side = 'AB' )`，即 AB 上料记录同时覆盖 A/B 面；该工单该线没有任何上料记录时仍报「面别[xx]不存在对应的上料记录，请重新选择面别！」。脚本与回滚件见 `tasks/jiban-mes-prod/dev/dsss-ab-side-whitelist/`。

账号与线别的对应关系在 `SysUser.WorkcenterId → Workcenter.WorkcenterName`（线体账号 `SC12xx` 对应 `Sxx` 线）。

## 字段

各页签字段以工作台 PageStyle 为准，下面只列关键项。

### 炉前/炉后自动检查（两页字段相同）

| 界面上叫 | 参数名 | 类型 | 必填 | 只读/隐藏 | 取值来源 |
|---|---|---|---|---|---|
| 工单号 | MOName | C | 是 | | MOStoveStationScan_ViewListEx |
| 产品名称 | ProductName | C | | 只读 | 随工单带出 |
| 需求数量 | MOQtyRequired | C | | 只读 | 随工单带出 |
| 线别 | WorkcenterName | C | | 只读 | 登录账号的线别 |
| 料号描述 | ProductDescription | C | | 只读 | 随工单带出 |
| 完成数量 | FinishQty | C | | 只读 | 过程回写 |
| 拼板数 | MakeUpNumber | I | 是 | 只读 | 产品标准拼板数，`BtnPingban` 可改 |
| A/B面 | Side | C | 是 | | Side_ViewList（A/AB/B） |
| 操作员 | Operator | C | 是 | | 工号，须是在职人员 |
| 批号 | LotSN | C | 是 | | 扫产品条码 |
| 拼板 | CombineList | C | | | 过程回写本拼板清单 |
| 标准拼板数 | STDMakeupNumber | C | | 只读 | 随工单带出 |
| 钢网存留时间 | Remaintime | C | | 只读 | 炉前页隐藏 |
| 文件路径 | FilePath | C | | | `\\172.16.20.201\1` |
| 轨道 | PathWay | C | | | AOI 读文件用 |
| 厂商编号 | PCBType | C | | 隐藏 | 主板/客户板 |
| 工单号ID | MOId | C | | 隐藏 | 随工单带出 |

其余页签的字段清单见工作台，本稿不重复抄。

## 按钮

| 界面上叫 | 什么时候用 | 点下去做什么 |
|---|---|---|
| 锁定 | 采集中途防止误改 | 锁住工单号/面别/操作员/文件路径 |
| 清空批号 | 扫错重来 | 清空批号和拼板清单 |
| 点收确认 | 炉后目检页 | 提交本轮点收 |
| 修改拼板数 | 拼板数要改 | 放开 MakeUpNumber 让操作员改 |
| 启动同步 / 启用同步 | 炉前/炉后自动检查页 | 启停 AOI 结果文件同步读取 |
| 显示图片 | 看 AOI 图像 | 打开图像显示 |
| 不良信息提交 | 不良采集页 | 提交不良记录 |
| 清除数据 | 不良采集页 | 清掉当前批号的不良 |
| 提交 | 拼版不良采集页 | 提交不良数量 |
| 打印条码 | 产品标识卡页 | 生成并打印标识卡条码 |
| 导出数据 | 产品标识卡页 | 导出标识卡记录 |
| 撤销标识卡数量 | 产品标识卡页 | 撤销已生成的标识卡数量 |
| 输入数据 | 交接报表页 | 录入交接数据 |
| 查询 / 导出 | 交接报表查询页 | 查、导出交接记录 |

## 脚本和第三方

- `IsRunObjectScript = 1`，`ObjectScript` 约 1.9 万字符，逻辑都在里面，看得见的部分：按 `Side` 决定调哪个扫描方法、扫满拼板数自动扫 `SUBMIT`、读 AOI 结果文件判 NG、`BtnLock`/`BtnPingban` 的控件锁定、`ScriptLoad` 把面别默认值设成 `A`。
- 没有第三方 DLL（`IsThirdDllUsage = false`）。
- 隐藏方法 `AOIAutoScan` / `AOIAutoScanBSide` / `BtnIsNG` / `btnPCBType` / `LoadSOP` / `OpenSOP` 由脚本触发，不出现在按钮表。

## 说不清的

- `PluginParameter` 里的 `[N]` 标记原样记录，不下结论。
- 页签顺序按 `SysParameter.ParameterValueEx`，但 `炉后不良采集` 和 `拼版不良采集` 都是 `2`，同序号时的先后规则没查到。
