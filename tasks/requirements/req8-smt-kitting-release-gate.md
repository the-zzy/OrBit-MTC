---
title: 需求8：SMT 套料检查作为上料放行前置条件（套料门禁）
status: 进行中（2026-12-03；核对功能、新插件 SMTK 与撤销核对已发基板正式库；查询报表（插件 SKRP + 查询元对象 + 1 页签 4 按钮，已挂 TV 通用查询组）+ QUMR 页签 1 个按钮，同日发正式库；换料门禁已按影子模式发正式库 —— 只记录不拦，GateEnabled=0 / ShadowMode=1）
type: 新功能开发
library: jiban-mes-prod
link: tasks/jiban-mes-prod/dev/smt-kitting-release-gate/plan.md
recorded: 2026-11-24
---

# 需求8：SMT 套料检查作为上料放行前置条件（套料门禁）

品质扫一次机台号 → 系统拿在机记录 `MOLotOnRecord` 跟料站表 `SMTMountItem` 全量比对 → 一次列出全部异常；有异常即 NG，异常清零后品质点 OK 放行；每班 07:30/18:30 自动清空状态。

## 口径（客户 2026-11-24 确认）

- 入口：**2026-12-04 起并入 ABNOR** —— OrBit Browser Pro 打开 `ABNOR`，页签组末位（seq 35/36）是「（新）SMT套料检查」「（新）SMT套料核对撤销」；同时从 ABNOR 移走「SMT制程查询」和「基板装车检查」（两项在别处都有入口）。PC 端原独立插件 `SMTK` 及其菜单行已撤；**PDA 端 OrDroid 插件 `SMTK` 与两个页面保留不动**。
- 判定：有异常即不通过；异常站位可换料（修复通道），正常站位在机台还有异常时被拦。
- 门禁：原计划卡「上料」，2026-11-27 决定**上料侧撤销、只保留换料侧**（`PDA_SMTCheckMLotInput2`）；换料侧 2026-12-03 已发正式库，同日按客户口径**转真拦截**（去掉影子模式，`GateEnabled=1` / `ShadowMode=0`）。
- 定时撤销管控：**不做**（2026-12-03）—— 原来每天 07:30 / 18:30 自动把管控清掉，现在核对状态一直有效，直到品质点 OK 或人工撤销（`SMTKittingCancel`）。
- 拦截口径：**正常站位（正确换正确）拦**，异常站位放行去修 ——「核对不通过时，不允许正确换正确」。
- 报表：核对流水报表 + 未闭环 NG 清单 + 按班汇总。**2026-12-03 客户决定不做企微推送**（推送按钮与配置已撤）。
- 不动：原「SMT 套料检查」`MBO1000000Y5`、原 `PDA_SMTOnLineVerify`、原有料号校验。

## 进展

- 已发基板正式库：3 张表 + 判定/核对过程、移动事务 `SMTKittingAudit` / `SMTKittingCancel`；**PC 端入口已并入 ABNOR 页签组**（2026-12-04，PC 独立插件 `SMTK` 及其 01.SMT 菜单行已撤）；PDA 端 OrDroid 插件 `OD0100000039`（核对 + 撤销两页）保留。
- 换料门禁 `Gate`：**2026-12-03 已发正式库**，同日转真拦截（`SMTKittingGateEnabled=1`、`SMTKittingGateShadowMode=0`）。人工撤销（`SMTKittingCancel`）兜底。品质权限码 `SMTKittingGateAccessCode` 仍为空（只管页面权限，不影响门禁判定）。
- 查询报表（2026-12-03 同日发正式库）：独立插件 `SKRP`「SMT套料检查报表」+ 查询元对象 `SMTKittingAuditReport`，**1 个页签「套料核对记录」+ 3 个按钮**（核对流水 / 未闭环NG / 按班汇总）、6 个查询条件、菜单挂 `SUU10000023Q`（TV 通用查询组）seq 03。人工撤销的记录进查询：流水表显示「品质撤销 / 已撤销」，按班汇总有「撤销次数 / 撤销机台数」。
- 已知冲突待现场确认：换料过程本身「扫描站位【错料】」会把换不同料号拦死，与类型2「料号不符」异常的闭环路径相关。

## 交付物

`tasks/jiban-mes-prod/dev/smt-kitting-release-gate/`：`plan.md`（设计）、`README.md`（交付说明）、`STATUS.md`（当前状态）、`TEST.md`（测试步骤）、`deploy.ps1` / `rollback.ps1`、`config/`、`ddl/`、`proc/`。

> 需求池记录，进行中。来源：客户工作台计划模式会话最终确认稿（2026-11-24）。
