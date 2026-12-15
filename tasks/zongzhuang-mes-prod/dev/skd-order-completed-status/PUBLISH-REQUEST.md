# SQL 发布请求 · SKD11 订单状态「已完成」

## 环境与范围

- 目标环境：`zongzhuang-mes-prod`（总装 MES 正式 OrBitXIZC @ 172.16.8.31）
- 执行顺序：`deploy/01_SKDOrderInfoTreeView.completed-status.sql` → `deploy/02_update-order-status-completed.sql`
- 发布包总影响：存储过程 修改 1 个；表 修改 227 行（预检基线：MainState `1` 184 条、空 43 条 → `7`）

## 文件与类别

| 顺序 | 文件 | 类别 | 作用 |
|---|---|---|---|
| 1 | `tasks/zongzhuang-mes-prod/dev/skd-order-completed-status/deploy/01_SKDOrderInfoTreeView.completed-status.sql` | 存储过程-修改 | 订单状态增加 `7 -> 已完成`（单行/全量两个分支） |
| 2 | `tasks/zongzhuang-mes-prod/dev/skd-order-completed-status/deploy/02_update-order-status-completed.sql` | 数据更新（表-修改） | 最近一个月满足完成口径的订单 MainState 置 `7` |

## expected_result（逐文件）

### 01_SKDOrderInfoTreeView.completed-status.sql

- `dbo.SKDOrderInfoTreeView` 增加 `MainState = '7'` 映射为 `已完成`；其余状态、列、过滤、排序、参数和返回码不变。
- 增加 TRY/CATCH，异常写 `dbo.SqlProcedureIssueLog`，返回 `-1` 且消息带 `ServerMessage:`。
- 预期影响行数：0（只改定义）。

### 02_update-order-status-completed.sql

- 更新最近一个月（`CreateTime >= DATEADD(month,-1,GETDATE())`）满足条件、且 `MainState <> '7'` 的订单：非 508 开头的明细，其「已包装数量」=「元件总数」，有明细且元件总数 > 0，`MainState` 置 `'7'`。
- 预检影响行数：227 条（`1 -> 7` 184 条，空 -> `7` 43 条）；以执行时点数据为准。
- 幂等：已为 `'7'` 的不会被重复更新；重复执行影响 0 行。

## 回滚

- 回滚文件：
  - `tasks/zongzhuang-mes-prod/dev/skd-order-completed-status/rollback/01_SKDOrderInfoTreeView.completed-status.rollback.sql`
  - `tasks/zongzhuang-mes-prod/dev/skd-order-completed-status/rollback/02_update-order-status-completed.rollback.sql`
- 数据回滚：按主键 `SKDOrderInfoId` 精确恢复 227 条的原 `MainState`，并限定当前 `MainState = '7'`。
- 过程回滚：恢复改动前定义（去掉 `7 -> 已完成`）。

## 证据（evidence）

- [x] 旧定义：`rollback/01_SKDOrderInfoTreeView.completed-status.rollback.sql`
- [x] 回滚脚本全文：`rollback/02_update-order-status-completed.rollback.sql`
- [x] 排查记录：`README.md`
- [x] 语法检查：`validate_sql_parse` 两个部署文件及两个回滚文件均通过

## 自检

- [x] 每个文件只有一个类别，过程脚本和纯数据脚本分开
- [x] `paths` 只有执行文件，回滚和证据在 `evidence`
- [x] 数据回滚按主键恢复
- [x] `procedures` 填写改过的过程 `dbo.SKDOrderInfoTreeView`
- [x] 用户已明确要求「完成直接发布就行」

## 追加发布（2026-12-15）

- 环境：`zongzhuang-mes-prod`
- 文件：`deploy/03_SKDOrderInfoTreeView.last3months.sql`（存储过程-修改）
- 改动：全量列表分支加 `WHERE a.CreateTime >= DATEADD(month, -3, GETDATE())`；按用户要求去掉 TRY/CATCH；保留 `MainState='7' -> 已完成` 映射。预期影响行数 0。
- 回滚：`rollback/03_SKDOrderInfoTreeView.last3months.rollback.sql`
- 发布回执：`663e211ac26647478cb5c78b9bf710e2`（released）

## 追加发布（2026-12-15 · SKD4 装箱回写状态）

- 环境：`zongzhuang-mes-prod`
- 文件：`deploy/04_Txn_SKDBulkMaterialBoxPacking.auto-completed-status.sql`（存储过程-修改）
- 改动：`GenerateBoxSN` 写完 `KDBoxItem` 且库存更新后、返回成功前，对当前 `@SKDOrderInfoId` 做一次集合判断：非 508 开头的明细全部满足已包装数量 = 元件总数且有明细时，把 `SKDOrderInfo.MainState` 置 `'7'`；已为 `'7'` 的订单先跳过。
- 预期影响行数：0（只改定义）；不改变现有返回结果和消息。
- 回滚：`rollback/04_Txn_SKDBulkMaterialBoxPacking.auto-completed-status.rollback.sql`
- 发布回执：`084612976bc243529bd06e24802ac0fb`（released）

## 追加发布（2026-12-15 · 订单完成时间 CompleteTime）

- 环境：`zongzhuang-mes-prod`
- 执行顺序：
  1. `deploy/05_add-SKDOrderInfo-CompleteTime.sql`（表-修改）：`dbo.SKDOrderInfo` 新增 `CompleteTime DATETIME NULL`（列存在则跳过）
  2. `deploy/06_Txn_SKDBulkMaterialBoxPacking.set-complete-time.sql`（存储过程-修改）：状态置 `'7'` 时同步 `CompleteTime = GETDATE()`
  3. `deploy/07_backfill-SKDOrderInfo-CompleteTime.sql`（表-修改数据）：`MainState='7'` 且 `CompleteTime IS NULL` 的 227 条，按最后一条未取消 `KDBoxItem.CreateDate` 回填
- 预期影响行数：05 结构变更 0 行；06 0 行（只改定义）；07 预检 227 行（幂等，已有值不更新）
- 回滚：
  - `rollback/05_add-SKDOrderInfo-CompleteTime.rollback.sql`
  - `rollback/06_Txn_SKDBulkMaterialBoxPacking.set-complete-time.rollback.sql`
  - `rollback/07_backfill-SKDOrderInfo-CompleteTime.rollback.sql`
- 发布回执：`cd2ecaa726384a48892274e9022dfb50`（released）

## 追加发布（2026-12-15 · 最近一个月回写）

- 文件：`deploy/08_backfill-last-month-completed.sql`（表-修改数据）
- 内容：最近一个月满足完成条件且非 `'7'` 的订单置 `MainState='7'`，`CompleteTime` 取最后未取消 `KDBoxItem.CreateDate`
- 预检/实际：2 条（`SKDM00000VFK`、`SKDM00000VFL`）
- 回滚：`rollback/08_backfill-last-month-completed.rollback.sql`
- 发布回执：`5a6e6eccb04f4ef7a8b3ad98ca55633e`（released）

## 追加发布（2026-12-15 · 今日完成订单邮件）

- 环境：`zongzhuang-mes-prod`
- 文件：`deploy/09_create-Auto_SKDOrderCompletedSendMail.sql`（存储过程-新增）
- 内容：新建 `dbo.Auto_SKDOrderCompletedSendMail`，沿用 SKD19 主查询口径（成品编码 745 开头），只取 `MainState='7'` 且 `CompleteTime` 为今天的订单，按主查询列生成 Excel（ExportType=1，模板复用 `未出散件物料信息.xlsx`），发送到 `zhuozhenyu@szmtc.com.cn`；今天没有订单时不发送并返回成功。
- 预期影响行数：0（只建过程）
- 回滚：`rollback/09_create-Auto_SKDOrderCompletedSendMail.rollback.sql`
- 发布回执：`13cba82c6815473291cbb5c730bb3a00`（released）

## 追加发布（2026-12-15 · 手动邮件发送）

- `deploy/10_modify-Auto_SKDOrderCompletedSendMail-date-param.sql`：增加可选 `@SendDate DATE = NULL`（默认今天），回执 `670e7c636609471e8d101d7163529c7d`
- `deploy/11_manual_send_20261214.sql`：以 `2026-12-14` 手动发送测试邮件，回执 `7bd902ac5d904b5b8a876880b750c364`
- 复核：export_excel 成功生成 `SKD成品订单查询_20261214.xlsx`，sendmail 返回邮件发送成功
- 模板对齐与今日发送：
  - `deploy/12_modify-Auto_SKDOrderCompletedSendMail-align-template.sql`（存储过程-修改）：模板改 `SKD成品订单查询.xlsx`、去掉 745 过滤，回执 `1c58572e33ca4e7db9e05d2f28e5f184`
  - `deploy/13_exec_today.sql`：执行今日邮件（2 条：SKDM00000VFK、SKDM00000VFC），回执 `682a34aa6c11459fa2b409e8479cc95d`；生成 `SKD成品订单查询_20261215.xlsx` 并发送成功

## 待发布（2026-12-15 · 成品订单 + 前一天）

- 环境：`zongzhuang-mes-prod`
- 文件：`deploy/14_modify-Auto_SKDOrderCompletedSendMail-fg-yesterday.sql`（存储过程-修改）
- 改动：
  - 恢复 `ProductsCode LIKE '745%'`，只取成品订单
  - `@SendDate` 不传时默认取前一天（编排每天 08:00 跑一次）
  - 保留 `MainState='7'` 与 `CompleteTime` 落在统计日内的过滤
- 预期影响行数：0（只改定义）
- 回滚：`rollback/14_modify-Auto_SKDOrderCompletedSendMail-fg-yesterday.rollback.sql`
- 发布回执：`c18625d7ad2d4f8280f741f66974e649`（released）

## 待发布（2026-12-15 · 第二封邮件 ONN/夏普 检查 515、514）

- 环境：`zongzhuang-mes-prod`
- 文件：`deploy/15_modify-Auto_SKDOrderCompletedSendMail-add-customer-check.sql`（存储过程-修改）
- 改动：同一过程内第一封保持不变，新增第二封（客户 ONN/夏普；列：订单号、客户、订单状态、是否包含515、是否包含514；检查同 SOName 散件子订单 SKDOrderItem.MtcPartNo 的 515/514 开头明细；模板 `SKD成品订单检查_515_514.xlsx`）
- 前置：共享目录放置模板 `template/SKD成品订单检查_515_514.xlsx`（已放到 `\\172.16.9.222\信息中心\04 MES组\10 Excel模板\SKD成品订单检查_515_514.xlsx`）
- 预期影响行数：0（只改定义）
- 回滚：`rollback/15_modify-Auto_SKDOrderCompletedSendMail-add-customer-check.rollback.sql`
- 发布回执：`515a9b301e094ffaa874cb5cf8c0600a`（released）
- 现网复核：过程定义包含 Has515 检查块与模板 `SKD成品订单检查_515_514.xlsx`
- 测试发送：`deploy/16_test_send_20261208.sql` 以 `@SendDate='2026-12-08'` 发送两封测试邮件，发布回执 `551928974d6d437a8e17b479db9ca68b`（released）；第一封 6 条，第二封 ONN 1 条（SL2130009630-2，515/514 均为否）

## 待发布（2026-12-15 · 收件人改为用户编码维护）

- 环境：`zongzhuang-mes-prod`
- 执行顺序：
  1. `deploy/17_create-UserCode-SKDOrderCompletedMailReceiver.sql`（表-新增数据）：`dbo.UserCode` 新增根节点「SKD成品订单完成邮件收件人」+ 初始子项 `zhuozhenyu@szmtc.com.cn`，预期影响 2 行
  2. `deploy/18_modify-Auto_SKDOrderCompletedSendMail-UserCode-receiver.sql`（存储过程-修改）：收件人改为读取该用户编码根节点下子项邮箱，未配置时返回 -1；两封邮件列调整为：第一封 订单号、成品编码、客户、业务、组装类型、尺寸、国家、编制人、订单完成状态、时间；第二封 订单号、成品编码、客户、业务、编制人、订单状态、时间、是否包含515、是否包含514；预期影响行数 0
- 模板：`template/SKD成品订单查询.xlsx`、`template/SKD成品订单检查_515_514.xlsx` 已覆盖共享目录同名文件
- 回滚：`rollback/17_create-UserCode-SKDOrderCompletedMailReceiver.rollback.sql`、`rollback/18_modify-Auto_SKDOrderCompletedSendMail-UserCode-receiver.rollback.sql`
- 发布回执：`9223d0d214644dfcacb59f4cf5f7db91`（released）
- 现网复核：UserCode 父节点 `URC1000003TL`「SKD成品订单完成邮件收件人」，子项 `URC1000003TM` = `zhuozhenyu@szmtc.com.cn`；过程已含 UserCode 查收件人、TRY/CATCH、业务/时间列
- 测试发送：`deploy/16_test_send_20261208.sql`，回执 `8890acfd47ce4ea9a96264f4ca39c3c7`（released）

## 删除测试收件人（2026-12-15）

- `deploy/19_delete-test-receiver-UserCode.sql`：删除用户编码组「SKD成品订单完成邮件收件人」下测试子项 `zhuozhenyu@szmtc.com.cn`，发布回执 `292b94435e3f4fa89861084b3e0f5e63`（released）；现网复核父节点 `URC1000003TL` 保留、子项 0 条
- 回滚：`rollback/19_delete-test-receiver-UserCode.rollback.sql`

## 定时任务编排

- 文件：`总装_SKD成品订单完成邮件_2612151523.bson`（每天 08:00，cron `0 0 8 * * ?`，SQL 节点执行 `dbo.Auto_SKDOrderCompletedSendMail`，`dbConnId=000037`）
- 说明：本机无 ESB 登录 token，`configId`（`ESB_FLOW_261215001`）与 24 位 hex 为本地生成；导入 ESB 前若平台要求流水号，用 `New-EsbScheduleIds.ps1` 重新取号替换 `configId`/`processId`/节点 `id`

## 第二封 515/514 判定改为 539Q 子订单（2026-12-15）

- `deploy/18_modify-Auto_SKDOrderCompletedSendMail-UserCode-receiver.sql`（存储过程-修改）：同 SOName 下只看 `ProductsCode LIKE '539Q%'` 子订单的 `SKDOrderItem.MtcPartNo`；发布回执 `bf79bedd78c449b29e9df76164b05ef2`（released）
- 回滚：`rollback/18_modify-Auto_SKDOrderCompletedSendMail-UserCode-receiver.rollback.sql`

## 待发布（2026-12-15 · 无数据也发邮件 + 正文摘要）

- 环境：`zongzhuang-mes-prod`
- 文件：`deploy/18_modify-Auto_SKDOrderCompletedSendMail-UserCode-receiver.sql`（存储过程-修改）
- 改动：两封邮件无数据也发送；有数据正文带摘要并带附件；无数据正文写「无」、不带附件（走 `API_SendMail`）
- 预期影响行数：0（只改定义）
- 回滚：`rollback/18_modify-Auto_SKDOrderCompletedSendMail-UserCode-receiver.rollback.sql`
- 状态：待发布
