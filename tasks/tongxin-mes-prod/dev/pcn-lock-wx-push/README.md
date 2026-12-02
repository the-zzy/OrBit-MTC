# 需求2：PCN 锁定批号在总装上线扫描（AUPS）时群推送

> 来源：需求池 `tasks/requirements/req2-pcn-lock-aups-push.md`（PCNQR 已锁定批号，AUPS 扫描时群推送 + @ 对应人员）
> 状态：**已上线并结清**（2026-12-02 通信正式 `OrBitXICH` @ `192.168.0.246`）
> 交付目录：`tasks/tongxin-mes-prod/dev/pcn-lock-wx-push/`

## 一句话

AUPS 扫到被【中兴PCN变更首件】锁定的批号时，除了原来的红色拦截提示，再往企业微信群推一条通知并 @ 对应人员；推送失败绝不影响产线扫描。

## 落点

| 项 | 实测 |
|---|---|
| 扫描插件 | 通信正式 `AUPS`（`SPI1000000ZU`）→ 静态事务 `Assy UpLineScan`（`MTO10000003S`）→ 方法 02 → `dbo.Txn_AssyUpLineScanX` |
| 覆盖范围 | `AUPS` / `AUPS2` / `Assy UpLineScanX` **共用** `Txn_AssyUpLineScanX` ⇒ 改一处覆盖三个插件 |
| 拦截判定 | `dbo.PCNFirstArticle_Lock`（通信侧镜像表）`IsLocked=1 AND LotSN=@ItemValue` |
| 推送调用点 | `Txn_AssyUpLineScanX` 拦截块内，`RETURN -1` 之前（`tasks/.../Txn_AssyUpLineScanX.sql` 第 533~546 行） |
| 推送过程 | `dbo.PCN_Lock_SendWXPush`（新增） |
| 群机器人通道 | `dbo.API_SendWXGroupMsg`（2026-12-01 由基板迁移过来） |

## 改动清单（通信正式）

| # | 对象 | 改动 |
|---|---|---|
| 1 | `dbo.API_SendWXGroupMsg` | 从基板 `jiban-mes-prod` 迁移（群消息 + @工号）。依赖的 `Interface_CallAPIService` 通信库已有、签名一致 |
| 2 | `dbo.PCNFirstArticle_Lock` | 加列 `LastPushDate DATETIME NULL`（防重用）。基板侧跨库 INSERT 用显式列清单，不受影响 |
| 3 | `dbo.PCN_Lock_SendWXPush` | 新增推送过程 |
| 4 | `dbo.Txn_AssyUpLineScanX` | 拦截块内调用推送过程（双层 TRY/CATCH，推送异常静默） |
| 5 | `dbo.SysParameter` | 新增 4 条参数（下表） |

## 参数（`dbo.SysParameter`，通信库）

| ParameterName | 值 | 说明 |
|---|---|---|
| `PCNLockPushEnabled` | `1` | 推送开关，改 `0` 即停 |
| `PCNLockPushWXKey` | `95f428fd-9be0-44ef-89be-738fa1888221` | 群机器人 Key |
| `PCNLockPushWorkCodes` | `1003214` | 固定 @ 工号列表（逗号分隔） |
| `PCNLockPushIntervalMin` | `30` | 防重窗口（分钟），同批号窗口内不重复推 |

改开关/名单不用动过程，只改 `SysParameter`。

## 消息模板

```
中兴PCN变更首件总装上线锁定通知

事件类型：批号锁定禁止总装上线扫描
批号：{批号}
订单号：{基板订单号}
工单号：{基板工单号}
锁定原因：中兴PCN首件未送客户检验
总装扫描时间：{扫描时间}
请尽快处理！@{工号}
```

## @ 人员来源（两路合并去重）

1. **锁定人工号** —— 跨库取基板 `[172.16.9.111].[OrBitXIZC].[dbo].[PCNFirstArticle].LockPersonNumber`（`IsLocked=1 AND Iscancel=0`）。通信库实测有该 linked server，直连可读。
2. **固定责任人工号** —— `SysParameter.PCNLockPushWorkCodes`。

> 通信侧镜像表 `PCNFirstArticle_Lock` **没有** `LockPersonNumber` 列，所以走跨库读，不 ALTER 镜像表、不改基板推送链路。
> 实测 10 条锁定行的锁定人工号都是 `2000052`（黄小勤 / OQA），所以当前每条推送实际 @ 两个人：锁定人 + 固定名单。

## 关键设计取舍

| 取舍 | 做法 | 理由 |
|---|---|---|
| 推送失败 | 双层 TRY/CATCH，异常写 `SqlProcedureIssueLog` 后吞掉 | 提醒功能不能阻断产线扫描 |
| 重复扫描 | `LastPushDate` + 30 分钟窗口 | 同一批号反复扫描会刷屏 |
| Key 存放 | `SysParameter`，不硬编码进过程正文 | 可随时改/停用；基板 SMT 套料推送同款做法 |
| 群机器人通道 | 迁移 `API_SendWXGroupMsg`（文本 + @工号） | 通信原有 `API_SendWXGroupImage` 只能发图片表格，**带不出 @ 人**；`SendMsgToOADoMethod` 是按人直推、无群 |

## 上线验证（2026-12-02）

| 检查 | 结果 |
|---|---|
| 三个过程在库 | `API_SendWXGroupMsg`（12-01 10:02）、`PCN_Lock_SendWXPush`（12-02 10:23）、`Txn_AssyUpLineScanX`（12-02 10:25） |
| 4 条参数 | 全部就位 |
| `LastPushDate` 列 | 存在 |
| 端到端调推送过程 | `RetVal=0`，真实锁定批号 `515TF6705M15/1011226458-06379` 已推，`LastPushDate` 已写入 |
| `SqlProcedureIssueLog` | 无新异常 |
| 群消息实收 | 手动推送已确认送达（群内 @ 效果待现场反馈） |

> ⚠️ 2026-12-02 调试期间向真实群误发了多条测试消息（`批号：x / 订单号：y / 工单号：z`），原因是为定位 `EXEC` 语法错误反复真调推送过程。已修复正文的 `@` 丢失问题（见「踩过的坑」第 2 条），此后验证一律只做编译校验或纯 SELECT 复算。测试消息无法撤回，如造成困扰请多包涵。

## 踩过的坑（复用时注意）

1. **⚠️ 不要用真实群做测试推送** —— 2026-12-02 上线调试时，反复调用 `PCN_Lock_SendWXPush` 做语法定位，每次调用都真发了一条群消息，群里收到多条 `批号：x / 订单号：y / 工单号：z` 的测试消息。**验证推送过程只能做编译校验（dry-run）或纯 SELECT 复算，不要真调**。要真调必须先临时把 `PCNLockPushEnabled` 置 `0`。
2. **`STUFF` 会把第一个字符当分隔符删掉** —— `STUFF(..., 1, 1, '')` 删的是首字符。原写法 `SELECT N'@' + Code` 会把 `@` 删掉，正文只剩裸工号（`请尽快处理！1003214`）。改成 `SELECT N',@' + Code`，分隔符用逗号。已修复并上线。
3. **`EXEC` 参数里不能直接写函数** —— `EXEC p @ScanTime = GETDATE()` 报 `Incorrect syntax near ')'`，字面量可以、函数不行。改成先落局部变量再传参。
4. **`STRING_SPLIT` 的列名是 `value`** —— `CROSS APPLY` 后要写 `s.Value`（原写 `C.value` 报 `Invalid column name 'value'`）。
5. **建列必须先于建过程** —— 过程里引用 `LastPushDate`，列不存在时过程编译不过。
6. **`sys.sql_modules` 没有 `modify_date`** —— 查过程修改时间要用 `sys.objects.modify_date`。

## 交付件

| 文件 | 说明 |
|---|---|
| `API_SendWXGroupMsg.sql` | 群推送过程（迁移版，2026-12-01 已上线） |
| `PCN_Lock_SendWXPush.sql` | 推送过程（新增） |
| `PCNFirstArticle_Lock_LastPushDate.sql` | 镜像表加列 + 字段注释 |
| `SysParameter_PCNLockPush.sql` | 4 条参数（幂等，按 ParameterName 判重） |
| `Txn_AssyUpLineScanX.sql` | 改后完整过程（`ALTER PROCEDURE`） |
| `Deploy_PCNLockPush_All.sql` | 一次性合并部署脚本 |

## 回退

```bash
# ① 最快：关推送（不动过程）
UPDATE dbo.SysParameter SET ParameterValue = '0' WHERE ParameterName = 'PCNLockPushEnabled';

# ② 彻底回退：还原扫描过程（去掉拦截块里的推送调用）
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env tongxin-mes-prod -Action put -File tasks/tongxin-mes-prod/ops/aups-pcn-lock-message-show-order-mo/Txn_AssyUpLineScanX.sql
```

`PCNFirstArticle_Lock.LastPushDate` 列可保留（无副作用），也可按需 `ALTER TABLE ... DROP COLUMN`。

## 未完成 / 待确认（结清时点）

1. **AUPS3 未覆盖** —— `AUPS3`（`SPI10000024T`）参数写 `[MESTXN:AUPS3]`，但库内 `MESTxnObject` 无此名；`Assy UpLineScan3/4` 走 `Txn_AssyUpLineScan3/4`，这两个过程**当前根本没有 PCN 拦截块**。AUPS3 要推送，得先补它的拦截逻辑（范围更大，另开需求）。
2. **群内 @ 是否真高亮** —— 手动推送已确认送达，@ 的人是否在群里能被 @ 到（企微要求被 @ 者是群成员），待现场反馈。
3. **`@` 名单口径** —— 模板写的是 `@(工号)@(工号)@(工号)` 三个，当前实现是「锁定人 + 固定名单」两路合并。若业务要求固定三个责任人，把 `PCNLockPushWorkCodes` 配成三个即可，不用改过程。
4. **附件 `PCN.png`** —— 需求原件附件仍未拿到，只影响文档留档，不影响功能。
5. **无测试库** —— 通信只有正式库，本次改动全程在正式库做（每步 dry-run + 提交），未在测试环境走过。

## 结清前最后一次核查（2026-12-02 11:06）

| 检查 | 结果 |
|---|---|
| 上线记录自增 | 12-02 逐小时 09 点 24,249 / **10 点 21,931（发布所在小时）** / 11 点 2,614，发布前后无断档，最新一条 11:06:28 |
| 组装上线量（`SPE100000183`） | 09 点 7,494 / 10 点 7,607 / 11 点 839，与发布前持平 |
| 异常日志 | 通信、基板 `SqlProcedureIssueLog` 发布后均 **0 条** |
| 镜像表行数 | 36 行，发布后新增 **0 行**（无异常自增） |
| 锁定行数变化 | `IsLocked=1` 10 → 8，是 12-01 晚 PDA 还首件流程正常解锁（`SendFirstDate`/`ReturnFirstDate` 有记录），与本次发布无关 |
| 推送真实触发 | `LastPushDate` 全空 —— 12-02 无真实 AUPS 扫到锁定批号，推送真实路径尚未验证 |
