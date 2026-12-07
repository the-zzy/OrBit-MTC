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

- `tasks/`：任务交付物。部署脚本、回滚脚本、测试数据、BP/WG、接口文档、变更说明都放这里。
- `library/{plant}/{command}/`：工作台的功能元数据缓存。`object.json` 由工作台拉取维护，SQL 只放被 `object.json` 引用的过程。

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
| 需求5：套模、工装数量自动补充及申请 | `tasks/requirements/req5-tooling-auto-replenish.md` | 进行中（数据体检完成，方案待确认） | `tasks/jiban-mes-prod/dev/tooling-auto-replenish/`（`e:/work` 无对应卡） |
| 需求6：基板物料超周期前置管控——节点数据优化 | `tasks/requirements/req6-substrate-material-overdue-control.md` | 未完成 | `e:/work/15-Tasks/2026-10-26-material-overage-control/` |
| 需求7：物料超周期返检流程优化 | `tasks/requirements/req7-material-overdue-reinspection.md` | 未完成 | 同上（与需求 6 同一张卡） |
| 需求8：SMT 套料检查作为上料放行前置条件（套料门禁） | `tasks/requirements/req8-smt-kitting-release-gate.md` | 进行中（基板正式已启用换料真拦截；报表已发布；PC 核对与撤销并入 ABNOR；品质权限与现场闭环待确认） | [状态与现场验收](jiban-mes-prod/dev/smt-kitting-release-gate/STATUS.md) |
| 需求9：移动盘点（PDOT）APP 在数码/通信正式环境落地 | `tasks/requirements/req9-pdot-stocktake-prod.md` | 进行中（总装测试已联调，正式未部署；目标库待确认） | `tasks/shuma-mes-prod/dev/pdot-pda-api/` |

## 当前任务

| 任务 | 目录 |
|---|---|
| 总装温湿度 3D 看板接入 PLCM | [需求卡](zongzhuang-mes-prod/dev/th-3d-kanban-plcm/plan.md) |
| PDOT 移动盘点 PDA 网关 | `tasks/shuma-mes-prod/dev/pdot-pda-api/` |
| CKD 装箱（越南）合盘校验 | `tasks/jiban-mes-prod/dev/pda-ckd-packing-yn/` |
| PDA_BindBarCodeDoMethod 一对多绑定修复 | `tasks/jiban-mes-prod/dev/pda-bind-barcode-domethod/` |
| SMT 套料检查放行门禁 | `tasks/jiban-mes-prod/dev/smt-kitting-release-gate/` |
| STSQ 菜单挂载（给 CK1072 开 C料库存更新查询权限） | `tasks/jiban-mes-prod/dev/stsq-menu-auth/`（**2026-12-07 复查：权限从未生效** —— 12-05 把 SKRP 菜单行改指向 STSQ，挂错组致 CK1072 看不到；修复脚本已出但审查**阻断**，见目录内 `STATUS.md`） |
| AUPS上线拦截提示补全基板订单/工单号并保持红色 | `tasks/tongxin-mes-prod/ops/aups-pcn-lock-message-show-order-mo/` |
| PCN 锁定批号在 AUPS 上线扫描时群推送（需求2） | `tasks/tongxin-mes-prod/dev/pcn-lock-wx-push/` |
| 墨西哥退料不良统计口径修正 | `tasks/mexico-mes-prod/ops/linematreturn-fix/` |
| 光元 WMS 交货单 2609290021-01 造数与改值 | `tasks/guangyuan-wms-prod/ops/delivery-order-2609290021-01/` |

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
