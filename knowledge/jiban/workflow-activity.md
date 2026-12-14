# 工作流配置、工单及运行实绩

基板正式库 `OrBitXIZC` 2026-12-11 只读核对。配置由 `WorkflowRoot` 与 `Workflow` 实时清点，生产窗口截止 12 月 11 日 00:00（北京时间），近 30 天自 11 月 11 日起，近 90 天自 9 月 12 日起。 [逐版本实绩表](../../tasks/jiban-mes-prod/ops/business-flow-audit/workflow/route-activity.tsv) · [正式配置汇总](../../tasks/jiban-mes-prod/ops/business-flow-audit/workflow/02-config.json)

| 口径 | 近 30 天 | 近 90 天 |
| --- | ---: | ---: |
| 新建工单 | 8,069 | 24,897 |
| 这些工单中，当前 `MO.WorkflowId` 可归到已配置版本 | 2,641 张 / 42 个版本 | 9,280 张 / 45 个版本 |
| 已映射的新建工单中，目前累计完工数大于 0 | 540 张 / 30 个版本 | 3,193 张 / 40 个版本 |
| `DailyReportDetail.OutputQty > 0` 的日报记录 | 4,667 | 12,561 |
| 上述日报中，可经当前工单归到已配置版本 | 3,695 行 / 28 个版本 | 10,022 行 / 34 个版本 |

30 天正产出日报版本与 12 月 10 日 SKD 实际步骤版本按 `WorkflowId` 合并，共 **31 个**，其中 4 个同时出现在两个来源。再纳入近 30 天新建且当前累计完工量大于零的工单，可找到 **37 个**版本，近 90 天同口径为 **43 个**。这些数字受数据来源覆盖限制。 [逐版本实绩](../../tasks/jiban-mes-prod/ops/business-flow-audit/workflow/route-activity.tsv)

工单按 `MO.CreateDate` 统计。30 天内 5,287 张的 `WorkflowId` 是 NULL，141 张是空白，两者共 5,428 张。其余 2,641 张可映射。累计完工数取查询时工单的当前值，它可证明这些工单已有产出，无法定位实际完工时点。日报用业务报表日期 `ReportDate` 和正产出筛选，路线由当前工单推回，可能受绑定事后调整影响。各指标有交集，分母各异。 [工单计数](../../tasks/jiban-mes-prod/ops/business-flow-audit/workflow/03-mo-prod.json) · [日报计数](../../tasks/jiban-mes-prod/ops/business-flow-audit/workflow/07-daily-output.json)

## 近期正产出日报靠前的流程

| 工作流版本 | 工作流 | 原类别 | 30 天正产出日报行 |
| --- | --- | --- | ---: |
| [WKF100000124](flow-config/routes/WKF100000124.md) | 基板流程+WIFI测试+老化(单面)) | 基板 | 674 |
| [WKF10000011P](flow-config/routes/WKF10000011P.md) | 基板+电源板测试+老化 | 基板 | 503 |
| [WKF10000011E](flow-config/routes/WKF10000011E.md) | 基板SMT+写号测试（TV单面 通孔回流） | 基板 | 470 |
| [WKF100000101](flow-config/routes/WKF100000101.md) | 基板流程+WIFI测试(单面) | 基板 | 428 |
| [WKF10000003P](flow-config/routes/WKF10000003P.md) | 基板流程(单面) | 基板 | 308 |

30 天中有 27 个“基板”版本及 1 个类别未填的版本可由日报归属，其中 2 个“基板”版本的流程根带测试标记。测试标记与真实记录可以并存，统计未将它们自动排除。日报行数可能含同一工单的多个环节。 [路线与测试标记](../../tasks/jiban-mes-prod/ops/business-flow-audit/workflow/route-activity.tsv)

## 直接过站和覆盖边界

- 12 月 10 日的 SKD 扫描，共 23,018 行可由记录写入的 `WorkflowStepId` 直接归到 7 个流程版本。最多的是 `WKF10000011U` 8,514 行和 `WKF10000011R` 7,934 行。一个实体可有多条记录。 [SKD 查询及结果](../../tasks/jiban-mes-prod/ops/business-flow-audit/workflow/10-skd-last-day.json)
- 90 天维修记录有 115,446 行，30 天 39,798 行，`DefectWorkflowId` 在此次统计中均为空，无法用此字段归版本。 [维修计数](../../tasks/jiban-mes-prod/ops/business-flow-audit/workflow/09-repair-events.json)
- 通用协同流程表及选定的老化结束、成品称重、入库、包装日志在所查窗口没有观测到新记录。这个结果适用于对应表和时间列。 [协同证据](../../tasks/jiban-mes-prod/ops/business-flow-audit/workflow/05-collaboration.json) · [事件表计数](../../tasks/jiban-mes-prod/ops/business-flow-audit/workflow/04-activity-events.json)
- 通用移站表 `DataChainMove` 估算 4.14 亿行，取证未执行全窗口大表扫描。没有证据的路线仍保留为“未观测到”，目前无法给出覆盖所有路径的在用路线总数。 [表规模](../../tasks/jiban-mes-prod/ops/business-flow-audit/workflow/01-table-footprint.json)
