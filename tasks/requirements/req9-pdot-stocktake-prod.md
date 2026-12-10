---
title: 需求9：移动盘点（PDOT）APP 在数码/通信正式环境落地
status: 进行中（2026-12-09；两个网关过程已发布到数码正式库；总装测试库正式口径复测 13/13 通过；正式环境接口全链路验证通过；PDA 真机联调通过（内网 172.16.8.220:8021，5 台全部自盘成功）；测试盘点单已整体回滚（资产台账复原 + 测试计划与明细已删）；剩：盘点页表格纵向滑动修复包待装机，验证其余按钮）
type: 新功能开发
library: shuma-mes-prod（目标库待确认，通信为备选）
link: tasks/shuma-mes-prod/dev/pdot-pda-api/
recorded: 2026-12-04
---

# 需求9：移动盘点（PDOT）APP 在数码/通信正式环境落地

固定资产盘点 APP（PDOT，手持 UHF 扫码/RFID 盘点）此前已在**总装测试环境**（`zongzhuang-mes-test`，172.16.9.112 / TV）完成 V2.2 联调，但**从未部署到数码或通信正式环境**。本需求把该 APP 正式上线。

## 现状

### 总装测试环境（已完成）

- 部署 `APIBP_PDOTInitQuery`、`APIBP_PDOTOperate` 两个网关入口过程（V2.2）。
- 7 个用例通过：init、已盘清单、地址清单、单条盘点、批量盘点（同资产两条 = 1 成功 1 失败）、置闲置、取消盘点；写操作均回滚。
- BP/WG 两对文件结构断言返回 0；BSON 已上传，但**文件导入/内部 API 保存因权限不足未完成**（登录用户 `1003439` 不是应用管理员）。
- BP 的 `dbConnId` 原为 `000037`（总装测试），2026-12-08 已改为 `000008`（数码正式库 OrBitXIZC）。
- OA 通知调用 `SendMsgToOADoMethod` 已注释。

### 数码正式环境（部分具备）

| 项 | 状态 |
|---|---|
| 业务过程 `PDA_PanDianScanOpreatorDoMethod`、`PDA_GetPanDianRefListDoMethod` | 存在 |
| 网关过程 `APIBP_PDOTInitQuery`、`APIBP_PDOTOperate` | **不存在，待部署** |
| PC 插件 `PDOT`（`PluginMESMobile.dll` → `[MOBILETXN:PanDianOpretor]`） | 已配置 |
| OrDroid 菜单「5.固定资产盘点」 | 已挂 |
| 移动事务对象 `PanDianOpretor` / `PanDianRef` / `PanDianRecord` | 已存在 |
| 盘点表 `Stocktake` / `StocktakeItem` / `StocktakeItemLot` / `PanDianResult` | 已存在 |

### 通信正式环境（无基础）

- `tongxin-mes-prod` 没有 `APIBP_PDOT*` 过程，也没有 `PDA_PanDian*` 业务过程，**没有 PDOT 插件**。
- 通信只有基础盘点对象：`StocktakeQuery`（盘点计划查询）、`StocktakeScanning`（盘点扫描）、`StocktakeItemQuery`（盘点计划明细查询）、`StocktakeMaterialScan`（盘点物料扫描）。

## 目标库选择（待客户确认）

- **数码**：交付文档原定环境即 `shuma-mes-prod`，过程、插件、菜单、盘点表均已具备，只缺网关过程与 BP/WG 发布，工作量最小。
- **通信**：只有物料盘点基础对象，固定资产盘点链路需整套搬入，工作量大且缺资产台账基础。

> 倾向数码；通信如确有必要，需另行评估资产台账与固定资产盘点计划是否具备。

## 范围界定（2026-12-08 用户确认）

- 本期**不做手持 APP（UHF/RFID 端，源码 `E:\ClaudeCode\uhf-uart-demo`）的软件开发**。
- 本需求只做 MES 侧：网关入口过程 + 数码正式环境落地 + BP/WG 发布 + 真机联调。

## 待办

1. 数码正式库执行 `APIBP_PDOT_Gateway.sql`（RTM 不支持 `CREATE OR ALTER`，首次用 `CREATE`）。
   - 2026-12-08：已拆成 `deploy/01-APIBP_PDOTInitQuery.sql`、`deploy/02-APIBP_PDOTOperate.sql`，回滚 `deploy/rollback-PDOT-Gateway.sql`；另补 `deploy/00-Create-SqlProcedureIssueLog.sql`（数码正式库原先无异常日志表，网关 CATCH 分支依赖）；**已发布**，发布编号 `e205d7afc9fa453d876d6fd3ab817097`（released），正式库已核对存在两个过程与日志表。
2. BP/WG 数据源已由 `000037` 换成 `000008`（数码正式库 OrBitXIZC）；剩导入、发布两条对外 API（人工，ESB「指定数据源」）：
   - `POST /thirdparty/mes/PDOTInitQuery`
   - `POST /thirdparty/mes/PDOTOperate`
3. `APIBP_PDOTOperate` 恢复 `@SkipOperatorCheck = 0`（工号在职校验）。
   - 2026-12-08：两个过程都已改为 `0`，等发布时生效。
4. 确认 OA 通知是否启用（当前已注释）。
5. 真机联调：扫码入网格 → 批量盘点 → 重复盘点提示。
6. 通信若纳入范围，先评估并补建固定资产盘点表与插件。

## 参考资料

- 交付目录：`tasks/shuma-mes-prod/dev/pdot-pda-api/`（`README.md` 接口契约、`变更说明.md` 流水号、`总装测试记录.md` 验证结论、`00_交付清单.md`）。
- 数码现有盘点 APP 对象（供对照）：固定资产 `PanDianOpretor`、原材料仓 `STCP/STCPX`、成品 `FGST`、全厂 `PDAStockCycle`、盘点扫描 `CYPDA/STQPA`。
- 测试 APP 只连总装测试库，数据准备不写数码正式库。

> 需求池记录，待确认目标库后启动。
