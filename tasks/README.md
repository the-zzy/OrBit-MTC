# 任务交付物

按需求收集交付文件，和功能库分开。

## 结构

```text
tasks/{MCP名}/{类别}/{功能英文名}/
```

- `{MCP名}`：`jiban-mes-prod`、`jiban-mes-test`、`zongzhuang-mes-prod`、`zongzhuang-mes-test`、`tongxin-mes-prod`、`guangyuan-mes-prod`、`guangyuan-wms-prod`、`shuma-mes-prod`、`mexico-mes-prod`
- `{类别}`：`dev`、`flow`、`plugin`、`ops`
- `{功能英文名}`：英文，建表时没有另给名字就用表名

## 和 library 的分工

- `tasks/`：任务交付物。部署快照、回滚脚本、测试数据、BP/WG、接口文档、变更说明都放这里；历史记录不代替功能源码。
- `library/{plant}/{command}/`：查看和修改功能时优先定位的功能元数据及关联 SQL 源码。`object.json` 由工作台拉取维护，SQL 只放被 `object.json` 引用的过程；源码可能是历史快照，线上一致性需另行核对。同名或多版本冲突时先确认来源。

## 自动化训练

- [基板 MES 功能介绍、设备对接索引与测试 AI 交接](jiban-mes-test/ops/automation-training/测试AI交接.md)

## 需求池

尚未启动的需求记录，定库后再按上方结构落交付目录。

| 需求 | 记录 | 状态 | 对应原卡 / 交付目录 |
|---|---|---|---|
| 需求1：基板 CKD 物料漏发预警推送 | `tasks/jiban-mes-prod/dev/kd-order-finish/` | 进行中（完成状态已上、差异子页已挂正式；预警推送取消；定时任务编排已出，流水号已领，仅剩导入+改数据源+启用） | 收尾步骤见 `tasks/jiban-mes-prod/dev/kd-order-finish/完成步骤.md` |
| 需求2：PCN 锁定批号在总装上线扫描时群推送 | `tasks/requirements/req2-pcn-lock-aups-push.md` | 已完成（2026-12-02 上线通信正式） | `tasks/tongxin-mes-prod/dev/pcn-lock-wx-push/`（衍生自 `tasks/jiban-mes-prod/dev/pcn-first-article-lock/`） |
| 需求3：SN 批量查询 MES 并自动回填 Excel 工具 | `tasks/requirements/req3-sn-batch-query-excel.md` | 进行中（正式库已部署；2026-12-04 全部优化 + 墨西哥/越南整机批号修复，客户端实测通过） | `tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/`（`PLAN.md`、`README.md`、`OPTIMIZE-REVIEW.md`、`FIX-MX-LOTSN.md`、`deploy/DEPLOY-正式库.md`） |
| 需求4：首件制作资料清单准备及系统核查/信息收集 | `tasks/requirements/req4-first-article-docs-preparation.md` | 未完成 | `e:/work/15-Tasks/2026-10-26-first-article-doc-checklist/` |
| 需求5：套模、工装数量自动补充及申请 | `tasks/requirements/req5-tooling-auto-replenish.md` | 进行中（外部对接不做；MES 内事务对象已上线正式库：静态事务对象 `ToolingPrepCheck`+6参数+4按钮+2网格+客户端脚本+2个服务端过程+插件`TPCK`；待现场客户端验收） | `tasks/jiban-mes-prod/dev/tooling-auto-replenish/`（状态见 `status-2026-12-03.md` 第五、六节 2026-12-08 复核） |
| 需求6：基板物料超周期前置管控——节点数据优化 | `tasks/requirements/req6-substrate-material-overdue-control.md` | 未完成 | `e:/work/15-Tasks/2026-10-26-material-overage-control/` |
| 需求7：物料超周期返检流程优化 | `tasks/requirements/req7-material-overdue-reinspection.md` | 未完成 | 同上（与需求 6 同一张卡） |
| 需求8：SMT 套料检查作为上料放行前置条件（套料门禁） | `tasks/requirements/req8-smt-kitting-release-gate.md` | 进行中（基板正式已启用换料真拦截；报表已发布；PC 核对与撤销并入 ABNOR；品质权限与现场闭环待确认） | [状态与现场验收](jiban-mes-prod/dev/smt-kitting-release-gate/STATUS.md) |
| 需求9：移动盘点（PDOT）APP 在数码/通信正式环境落地 | `tasks/requirements/req9-pdot-stocktake-prod.md` | 进行中（2026-12-08 目标库定为数码正式 shuma-mes-prod；本期不做手持 RFID APP 开发，只做网关+正式落地；两个网关过程 `APIBP_PDOTInitQuery`/`APIBP_PDOTOperate` 已发布，编号 `e205d7afc9fa453d876d6fd3ab817097`，正式库已核对存在；`@SkipOperatorCheck` 已恢复 0；BP 数据源已由 `000037` 改为 `000008`（数码正式库）并通过结构断言；剩：核对平台已发布的两条 PDOT API（11-17 导入版本 dbConnId 仍指 000037 总装测试库，需用改好的 000008 版 BP 重新导入发布）、APP 正式环境域名未发布（MesConfig.url 正式档返回 null）、真机联调。平台同页的 /thirdparty/mes/chipLot 属总装芯片批号盘点业务线，与本需求无关） | `tasks/shuma-mes-prod/dev/pdot-pda-api/` |
| 需求10：怀兴（移远）温湿度设备清单核对与 MES 台账登记 | `tasks/requirements/req10-huaixing-quectel-device-registry.md` | 未完成（平台设备清单未取到；客户新设备是否已上平台无法确认；MES 四套库台账均无新设备登记） | `tasks/zongzhuang-mes-prod/ops/huaixing-device-discovery/`（脚本 `fetch-zhaochi-devices.py` 已写好待本机执行） |

## 当前任务

| 任务 | 目录 |
|---|---|
| 总装温湿度 3D 看板接入 PLCM | [需求卡](zongzhuang-mes-prod/dev/th-3d-kanban-plcm/plan.md)（2026-12-08 两批均已上线正式库。第一批 `a6a260b724b54413a60e4013754be632`：`02a` 平台下拉加 PLC + `02b` 台账加 5 台 PLCM 设备 + 码表加「PLCM 温湿度」`URC1000003TH`，台账 6→11 行。第二批 `233c0100d9714e368d0c0ed0d6c0dd4f`：新增过程 `APIBP_PLCEnvPull`（PLC 温湿度 → 插件明细表 `TemperatureDeviceData` + 阈值告警）并在 `Interface_PLC_ValueSetAndGet` 的 `@TypeId='2'` 分支挂调用；实调 Rc=0、明细表 `ClientId='PLC'` 5 行。仍缺：需求 1 历史日志开关未发、现场采集链路未恢复。见 [DEPLOY-STATUS.md](zongzhuang-mes-prod/dev/th-3d-kanban-plcm/DEPLOY-STATUS.md)） |
| PDOT 移动盘点 PDA 网关 | `tasks/shuma-mes-prod/dev/pdot-pda-api/` |
| CKD 装箱（越南）合盘校验 | `tasks/jiban-mes-prod/dev/pda-ckd-packing-yn/` |
| PDA_BindBarCodeDoMethod 一对多绑定修复 | `tasks/jiban-mes-prod/dev/pda-bind-barcode-domethod/` |
| SMT 套料检查放行门禁 | `tasks/jiban-mes-prod/dev/smt-kitting-release-gate/` |
| STSQ 菜单挂载（给 CK1072 开 C料库存更新查询权限） | `tasks/jiban-mes-prod/dev/stsq-menu-auth/`（2026-12-07 已记录用户手动补加及正式库核对结果，客户端待验收，见目录内 `STATUS.md`） |
| AUPS上线拦截提示补全基板订单/工单号并保持红色 | `tasks/tongxin-mes-prod/ops/aups-pcn-lock-message-show-order-mo/` |
| PCN 锁定批号在 AUPS 上线扫描时群推送（需求2） | `tasks/tongxin-mes-prod/dev/pcn-lock-wx-push/` |
| 墨西哥退料不良统计口径修正 | `tasks/mexico-mes-prod/ops/linematreturn-fix/` |
| 光元 WMS 交货单 2609290021-01 造数与改值 | `tasks/guangyuan-wms-prod/ops/delivery-order-2609290021-01/` |
| 怀兴（移远）平台「兆驰」设备清单拉取 | 已并入需求10，见 `tasks/requirements/req10-huaixing-quectel-device-registry.md`（脚本 `fetch-zhaochi-devices.py` 待本机执行） |

## 无 OA 异常问题（已完成）

| 任务 | 环境 | 完成日期 | 任务卡 |
|---|---|---|---|
| 总装 DCPZ 22 寸 NEC 标签打印异常 | 总装正式 | 2026-12-07 | [异常任务卡](requirements/issue-dcpz-nec22-print-data.md) |
| 基板套模扫描报错指向错工单（4793 vs 4792） | 基板正式 | 2026-12-07 | [异常任务卡](requirements/issue-template-matching-scan-wrong-mo.md) |

## 历史任务（已完成，从 `e:/work` 接过）

来源是旧工作台 `e:/work/15-Tasks` 的任务卡，按 OA 申请主题认领。**只接摘要卡，交付实体仍在 `e:/work`**。

> **口径**：下列任务业务上均已完成。卡内记录以**库内实际存储过程与对象为准**，文字与库内不一致时以库内为准；各卡「历史遗留」段只作追溯，不代表未完成。

| 任务 | 申请主题 | 涉及环境 | 状态 | 摘要卡 |
|---|---|---|---|---|
| 越南退料标签补印 | 越南退料制程条码开发 | 总装正式（总装测试为基准） | 已完成 2026-10-19 | `tasks/zongzhuang-mes-prod/dev/vn-return-label-reprint/` |
| 工单清尾[二手IC] | 二手IC管控，实现二手IC与PCBA条码绑定 | 基板正式 + 基板测试 | 已完成 | `tasks/jiban-mes-prod/dev/dcmocleartail-secondhand-ic/` |
| 烽火老化测试插件优化 | 烽火老化测试插件优化 / 烽火测试功能补充逻辑 | 基板正式 + 基板测试 | 已完成 2026-11-03 | `tasks/jiban-mes-prod/dev/bfho-burnfenghuo/` |
| PCN 送还首件开发 | PCN 送还首件开发 | 基板正式 + 通信正式 | 已完成 2026-10-19 | `tasks/jiban-mes-prod/dev/pcn-first-article-lock/`（通信侧 `tasks/tongxin-mes-prod/dev/pcn-first-article-lock/`） |
| 总装温湿度接口发布（易维联） | 总装温湿度接口发布-接入易维联数据平台 | 总装正式 + 网关 8020/8030/8021 | 已完成 | `tasks/zongzhuang-mes-prod/dev/temp-humidity-1weilian-api/` |
| SMT 料站表 vs 产品 BOM 对比 | SMT 料站表 vs 产品 BOM 对比 | 基板正式（+基板测试） | 已完成 | `tasks/jiban-mes-prod/dev/smt-station-bom-compare/` |
| OQCF 目检补采与 T-CON 抽检 | OOCF 自检补采与 T-CON 抽检数据基础建设 | 基板正式 + 基板测试 | 已完成 | `tasks/jiban-mes-prod/dev/oqcf-tcon-sample/` |
