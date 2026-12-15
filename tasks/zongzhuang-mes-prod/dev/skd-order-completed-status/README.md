# SKD11 散件订单「已完成」状态 · 交付记录（2026-12-15）

## 口径（用户确认）

- 复用订单状态字段 `dbo.SKDOrderInfo.MainState`，新增 `7 -> 已完成`。
- 更新范围：最近一个月创建的订单（`CreateTime >= DATEADD(month,-1,GETDATE())`），包含 `MainState` 为空。
- 明细完成判定：排除 `MtcPartNo` 以 `508` 开头的虚拟物料后，剩余明细「已包装数量」=「元件总数」。
- 无明细或 `TotalQty = 0` 的订单不标记。
- 不考虑后续自动更新，一次性更新存量订单状态。

## 已执行发布

- 环境：`zongzhuang-mes-prod`（总装正式）
- 发布 ID：`ce74e1a71800439aa9e7e353561156f1`，状态 `released`
- 文件：
  1. `deploy/01_SKDOrderInfoTreeView.completed-status.sql`（存储过程-修改）
     - `dbo.SKDOrderInfoTreeView` 两个状态 CASE 增加 `WHEN MainState='7' THEN '已完成'`
     - 增加 TRY/CATCH，异常写 `dbo.SqlProcedureIssueLog`
  2. `deploy/02_update-order-status-completed.sql`（表-修改 / 数据更新）
     - 将最近一个月满足条件的订单 `MainState` 置 `'7'`

## 现网复核

- 更新行数：227 条（发布前预检 184 条 `1 -> 7` + 43 条空 -> `7`）；现网最近一个月 `MainState='7'` 共 227 条。
- `sys.sql_modules` 中 `dbo.SKDOrderInfoTreeView` 已包含 `WHEN a.MainState = '7' THEN '已完成'`。
- 客户端页面展示尚未做人工验证。

## 回滚

- `rollback/01_SKDOrderInfoTreeView.completed-status.rollback.sql`
- `rollback/02_update-order-status-completed.rollback.sql`（按主键恢复 227 条原值）

## 追加变更（2026-12-15 第二次发布）

- 发布 ID：`663e211ac26647478cb5c78b9bf710e2`，状态 `released`
- 文件：`deploy/03_SKDOrderInfoTreeView.last3months.sql`（存储过程-修改）
  - 全量列表分支增加 `WHERE a.CreateTime >= DATEADD(month, -3, GETDATE())`，只查最近 3 个月订单
  - 按用户要求去掉 TRY/CATCH
  - 保留 `MainState='7' -> 已完成` 映射
- 现网复核：`HasTry=0`、`Has3Months=1`、`MainState = '7'` 映射存在。
- 回滚：`rollback/03_SKDOrderInfoTreeView.last3months.rollback.sql`

## 追加变更（2026-12-15 · SKD4 装箱回写状态）

- 文件：`deploy/04_Txn_SKDBulkMaterialBoxPacking.auto-completed-status.sql`
- 位置：`Txn_SKDBulkMaterialBoxPacking` 的 `GenerateBoxSN` 分支，写完 `KDBoxItem`、更新库存后、返回成功前
- 逻辑：当前订单非 508 开头的明细全部已包装数量 = 元件总数且有明细时，`SKDOrderInfo.MainState` 置 `'7'`；已是 `'7'` 先跳过
- 回滚：`rollback/04_Txn_SKDBulkMaterialBoxPacking.auto-completed-status.rollback.sql`
- 发布回执：`084612976bc243529bd06e24802ac0fb`（released）
- 现网复核：`HasStatusBlock=1`、`Has508=1`，过程定义长度 51159

## 追加变更（2026-12-15 · 今日完成订单邮件）

- `deploy/09_create-Auto_SKDOrderCompletedSendMail.sql`：新建 `dbo.Auto_SKDOrderCompletedSendMail`
  - 主查询口径来自 SKD19 `Query_SKDOrderQueryDoMethod`（成品编码 745 开头）
  - 只取 `MainState='7'` 且 `CompleteTime` 在今天的订单
  - Excel 数据为主查询列，ExportType=1，模板复用 `未出散件物料信息.xlsx`
  - 收件人：`zhuozhenyu@szmtc.com.cn`；今天无订单时不发邮件
  - 可直接给编排调用：`EXEC dbo.Auto_SKDOrderCompletedSendMail;`
- 回滚：`rollback/09_create-Auto_SKDOrderCompletedSendMail.rollback.sql`
- 发布回执：`13cba82c6815473291cbb5c730bb3a00`（released）
- 现网复核：`dbo.Auto_SKDOrderCompletedSendMail` 已存在；今天（2026-12-15）当前符合主查询口径的已完成订单 0 条

## 手动发送（2026-12-15）

- `deploy/10_modify-Auto_SKDOrderCompletedSendMail-date-param.sql`：过程增加可选 `@SendDate DATE = NULL`（不传默认今天），发布回执 `670e7c636609471e8d101d7163529c7d`
- `deploy/11_manual_send_20261214.sql`：手动以 `@SendDate='2026-12-14'` 执行，因今天符合主查询口径的已完成订单为 0，用最近有数据的 12-14（2 条）发测试邮件；发布回执 `7bd902ac5d904b5b8a876880b750c364`
- 网关复核：export_excel 生成 `SKD成品订单查询_20261214.xlsx`；sendmail 返回 `state=true / 邮件发送成功`，收件人 `zhuozhenyu@szmtc.com.cn`，时间 2026-12-15 11:50:56

## 模板对齐与今日发送（2026-12-15）

- 新建共享模板：`\\172.16.9.222\信息中心\04 MES组\10 Excel模板\SKD成品订单查询.xlsx`
  - 第 1 行表头：订单号、客户、组装类型、尺寸、国家、编制人、成品编码、订单完成状态；数据从第 2 行起
- `deploy/12_modify-Auto_SKDOrderCompletedSendMail-align-template.sql`：切换新模板；去掉成品编码 745 限制；发布回执 `1c58572e33ca4e7db9e05d2f28e5f184`
- `deploy/13_exec_today.sql`：执行今日完成订单邮件，发布回执 `682a34aa6c11459fa2b409e8479cc95d`
- 当日口径：`MainState='7'` 且 `CompleteTime` 在今天；共 2 条（SKDM00000VFK / SKDM00000VFC）
- 网关复核：export_excel 生成 `SKD成品订单查询_20261215.xlsx`（14:10:48）；sendmail 返回邮件发送成功（14:10:49）

## 后续（2026-12-15 用户提出）

- 下一步考虑订单状态完成后的**邮件推送**；待确认触发时机、收件人来源（Mailbox / 固定邮箱）、邮件主题与正文内容。

## 追加变更（2026-12-15 · 订单完成时间 CompleteTime）

- `deploy/05_add-SKDOrderInfo-CompleteTime.sql`：`dbo.SKDOrderInfo` 新增 `CompleteTime DATETIME NULL`
- `deploy/06_Txn_SKDBulkMaterialBoxPacking.set-complete-time.sql`：`GenerateBoxSN` 装箱完成置 `MainState='7'` 时同时写入 `CompleteTime = GETDATE()`
- `deploy/07_backfill-SKDOrderInfo-CompleteTime.sql`：227 条已完成订单按最后一条未取消 `KDBoxItem.CreateDate` 回填
- 回滚见 `rollback/05~07_*`
- 发布回执：`cd2ecaa726384a48892274e9022dfb50`（released）
- 现网复核：`CompleteTime` 列已存在（datetime）；`MainState='7'` 当前 226 条且 CompleteTime 全部有值（2026-11-17 08:50:55 ~ 2026-12-15 09:12:17）；`Txn_SKDBulkMaterialBoxPacking` 已含 `CompleteTime = GETDATE()`

## 追加回写（2026-12-15 · 最近一个月）

- 发布 ID：`5a6e6eccb04f4ef7a8b3ad98ca55633e`（released）
- 文件：`deploy/08_backfill-last-month-completed.sql`
- 回写 2 条：`SKDM00000VFK`（SL2130009777-2，空→7，CompleteTime 2026-12-15 10:24:37）、`SKDM00000VFL`（SL2130009777-3，1→7，CompleteTime 2026-12-12 14:42:00）
- 复核：最近一个月满足条件仍未标记的订单 0 条
- 回滚：`rollback/08_backfill-last-month-completed.rollback.sql`

## 成品订单 + 前一天口径（2026-12-15）

- 口径：邮件只发成品订单（`ProductsCode LIKE '745%'`）且 `MainState='7'`、`CompleteTime` 在统计日的订单
- 编排每天 08:00 执行，不传 `@SendDate` 时默认统计**前一天**（`DATEADD(DAY,-1,CAST(GETDATE() AS DATE))`）；`@SendDate` 仍可手工指定
- 文件：`deploy/14_modify-Auto_SKDOrderCompletedSendMail-fg-yesterday.sql`（存储过程-修改）
- 回滚：`rollback/14_modify-Auto_SKDOrderCompletedSendMail-fg-yesterday.rollback.sql`
- 发布回执：`c18625d7ad2d4f8280f741f66974e649`（released）
- 现网复核：过程定义包含 `DATEADD(DAY, -1, CAST(GETDATE() AS DATE))` 默认前一天和 `LIKE N'745%'` 成品订单过滤

## 第二封邮件：ONN / 夏普 成品订单检查 515、514（2026-12-15）

- 同一个存储过程 `dbo.Auto_SKDOrderCompletedSendMail` 内顺序发送两封邮件（定时任务编排时间相同）
- 第一封不变；第二封在第一封口径上限定客户为 `ONN` 和夏普（`UPPER(Customer) LIKE '%SHARP%'`，覆盖 `Sharp Consumer Electronics Poland sp. z o.o.` 与 `SHARP`）
- 第二封 Excel 列：订单号、客户、订单状态、是否包含515、是否包含514
- 515/514 判定：同一 `SOName` 下非 745 散件子订单的 `SKDOrderItem.MtcPartNo` 是否有 `515%` / `514%` 开头明细
- 第二封模板：`SKD成品订单检查_515_514.xlsx`（表头 1 行，数据从第 2 行起）；已从 `template/` 放到共享目录 `\\172.16.9.222\信息中心\04 MES组\10 Excel模板\`（PowerShell 可访问该共享）
- 文件：`deploy/15_modify-Auto_SKDOrderCompletedSendMail-add-customer-check.sql`（存储过程-修改）
- 回滚：`rollback/15_modify-Auto_SKDOrderCompletedSendMail-add-customer-check.rollback.sql`
- 发布回执：`515a9b301e094ffaa874cb5cf8c0600a`（released）
- 现网复核：过程定义包含 515/514 检查块与第二封模板名
- 测试发送：`deploy/16_test_send_20261208.sql`，`@SendDate='2026-12-08'`，发布回执 `551928974d6d437a8e17b479db9ca68b`（released）；第一封 6 条，第二封 ONN 1 条（SL2130009630-2，515/514 均为否）
- 模板样式修正：第二封模板表头对齐第一封样式（微软雅黑 11 加粗白字、深蓝底 `1F4E78`、居中、细边框、行高 22、冻结首行、列宽 20/24/12/14/14，sheet 名 `SKD成品订单检查`），已覆盖共享模板并重发测试邮件，回执 `def1fe71fb5c4f9aa084049dbd8e6fad`（released）

## 邮件收件人改为用户编码维护（2026-12-15）

- `deploy/17_create-UserCode-SKDOrderCompletedMailReceiver.sql`：`dbo.UserCode` 新增根节点「SKD成品订单完成邮件收件人」，初始子项 `zhuozhenyu@szmtc.com.cn`（卓镇宇）；客户在用户编码界面维护子项邮箱，多个用多行
- `deploy/18_modify-Auto_SKDOrderCompletedSendMail-UserCode-receiver.sql`：`dbo.Auto_SKDOrderCompletedSendMail` 收件人不再写死，改为读取该用户编码根节点下子项 `UserCodeName` 并用 `;` 拼接；未配置收件人时返回 -1 并提示
- 回滚：`rollback/17_*`、`rollback/18_*`
- 状态：已随 17+18 发布（见下）

## 两封邮件列调整（2026-12-15 · 合并在 18）

- 第一封列顺序：订单号、成品编码、客户、业务、组装类型、尺寸、国家、编制人、订单完成状态、时间
- 第二封列顺序：订单号、成品编码、客户、业务、编制人、订单状态、时间、是否包含515、是否包含514
- 成品编码移到订单号后（不再单独设「料号」列）；业务取 `SO.SalesName`（空就空）；时间取 `CompleteTime` 格式 `yyyy-MM-dd HH:mm:ss`；两封都带编制人 `Preparer`
- 模板：`template/SKD成品订单查询.xlsx`、`template/SKD成品订单检查_515_514.xlsx`，已同步覆盖共享目录同名文件
- 发布回执：`9223d0d214644dfcacb59f4cf5f7db91`（released，17+18）
- 现网复核：UserCode 父节点 `URC1000003TL`，子项 `URC1000003TM` = `zhuozhenyu@szmtc.com.cn`；过程含 UserCode 查收件人、TRY/CATCH、业务/时间列
- 测试发送：`8890acfd47ce4ea9a96264f4ca39c3c7`（released，@SendDate='2026-12-08'）

- 删除测试收件人：`deploy/19_delete-test-receiver-UserCode.sql`，回执 `292b94435e3f4fa89861084b3e0f5e63`（released）；父节点保留、子项 0 条
- 定时任务编排：`总装_SKD成品订单完成邮件_2612151523.bson`（每天 08:00，执行 `dbo.Auto_SKDOrderCompletedSendMail`）

- 第二封 515/514 判定调整：只看同一 SOName 下 `ProductsCode LIKE '539Q%'` 的子订单，其 `SKDOrderItem.MtcPartNo` 是否有 515/514 开头明细（原为所有非 745 散件）；发布回执 `bf79bedd78c449b29e9df76164b05ef2`（released）

## 最终状态（2026-12-15）

- 用户编码组「SKD成品订单完成邮件收件人」父节点 `URC1000003TL` 保留，测试收件人已删、当前子项 0 条（待客户在用户编码界面维护收件邮箱；未维护前过程返回 -1「未配置收件人」）
- 存储过程 `dbo.Auto_SKDOrderCompletedSendMail` 现网版本：默认统计前一天（`@SendDate` 可指定）；第一封全部 745 成品订单、第二封 ONN/夏普；两封列已对齐模板；第二封 515/514 只看同 SOName 下 `539Q` 子订单明细
- 定时任务编排：`总装_SKD成品订单完成邮件_2612151523.bson`（每天 08:00）；正式环境由用户在平台上手工新建（cron `0 0 8 * * ?`，数据源选总装 MES 正式库，SQL 调 `dbo.Auto_SKDOrderCompletedSendMail`）
- 数据核对：
  - `2026-12-08`：第一封 6 条；第二封 ONN 1 条 `SL2130009630-2`，无 539Q 子订单，是否包含515/514 均为「否」
  - `2026-12-14`（默认前一天）：第一封 2 条（VIZIO `SL2130009729-2`、JVC `SL2120003091-1`）；第二封 0 条
- 发布回执汇总：14 `c18625d7ad2d4f8280f741f66974e649`；15 `515a9b301e094ffaa874cb5cf8c0600a`；17+18 `9223d0d214644dfcacb59f4cf5f7db91`；19 `292b94435e3f4fa89861084b3e0f5e63`；18 修 539Q `bf79bedd78c449b29e9df76164b05ef2`；测试发送 `551928974d6d437a8e17b479db9ca68b`、`def1fe71fb5c4f9aa084049dbd8e6fad`、`8890acfd47ce4ea9a96264f4ca39c3c7`

## 无数据也发邮件 + 正文摘要（2026-12-15 · 待发布）

- `deploy/18_modify-Auto_SKDOrderCompletedSendMail-UserCode-receiver.sql` 再改：
  - 两封邮件就算当天没有数据也照发（不再提前 RETURN）
  - 正文有数据时写摘要（条数 + 订单号（客户）列表；第二封带 515/514 结果），并带附件
  - 没有数据时正文写「无」，不带附件（直接调 `dbo.API_SendMail`，`@FilePath=''`）
- 待发布

## 待确认 / 未完成

- 客户端 SKD11 列表打开后，`MainState='7'` 的订单显示「已完成」需现场/客户端确认。
- 「最近一个月」按 `CreateTime` 口径执行；若应按 `OrderDate`，需另行说明。
- 客户维护收件人后，首次编排执行结果待确认。
- 成品订单何时由业务写入 `MainState='7'` 与 `CompleteTime` 仍待确认（当前只有散件装箱自动回写）。
