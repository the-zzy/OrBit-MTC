---
title: 需求2：PCN 锁定批号在总装上线扫描时群推送
status: 未完成
type: 功能优化
library: 待确认
recorded: 2026-11-23
derived_from: tasks/jiban-mes-prod/dev/pcn-first-article-lock/
derived_note: 衍生自「PCN 送还首件开发」——锁定状态源、拦截链路都是那次变更的产物
---

# 需求2：PCN 锁定批号在总装上线扫描时群推送

> 需求池记录，尚未启动。来源：开发需求申请表单截图（2026-11-23 记录）。
> **衍生需求**：本需求不新造锁定机制，直接复用「PCN 送还首件开发」已落地的锁定数据与拦截链路。主体见 `tasks/jiban-mes-prod/dev/pcn-first-article-lock/`（基板侧）与 `tasks/tongxin-mes-prod/dev/pcn-first-article-lock/`（通信侧）。

| 字段 | 内容 |
|---|---|
| 申请主题 | 增加PCN锁定批号在总装上线扫描时进行群推送功能 |
| 申请类型 | 功能优化 |
| 系统名称 | MES系统（深圳） |
| 期望目标 | PCNQR（PCN首件历查询插件）的已锁定批号，在总装上线扫描（AUPS）插件扫描时，进行群推送功能，并且 at 对应人员 |
| 业务现状 | 无此专属提醒 |

## 方案措施

监控 PCNQR（PCN首件历查询插件）被 PCN 管控的已锁定批号；当总装上线扫描（AUPS）插件扫描到该批号时，进行群推送，并 at 对应人员。

推送格式：

```text
中兴PCN变更首件总装上线锁定通知

事件类型：批号锁定禁止总装上线扫描
批号：{批号}
订单号：{订单号}
工单号：{工单号}
锁定原因：中兴PCN首件未送客户检验
总装扫描时间：{扫描时间}
请尽快处理！@(工号)@(工号)@(工号)
```

## 已核实（2026-11-23 查库，基线）

### 落点：跨两个库，AUPS 在**通信**不是总装

| 角色 | 库 | 实证 |
|---|---|---|
| AUPS 插件 | **通信正式** `tongxin-mes-prod` | `SPI1000000ZU` 命令 `AUPS` 「组装上线扫描」，静态事务 `[MESTXN:Assy UpLineScan][NoToolBar][N]`。另有变体 `AUPS2` = `Assy UpLineScan2`（`SPI1000001Z0`）、`AUPS3` = `AUPS3`（`SPI10000024T`） |
| PCN 锁定状态源 | **基板正式** `jiban-mes-prod` | PCNQR = `SPI10000033P`「PCN首件历史查询」；锁定管理 = `SPI10000033S`「PCN首件锁定管理」；送还 = `SPI10000033J`「PCN首件送还」 |
| 锁定数据（基板） | `jiban-mes-prod.dbo.PCNFirstArticle` | 19 列；活行 31 条，其中 `IsLocked=1` 且未作废 **9 条**（`IsSendFirst=0`、`IsReturnFirst=0` 全 9 条；`IsPCNChange=1` 的 0 条） |
| 锁定数据（通信） | `tongxin-mes-prod.dbo.PCNFirstArticle_Lock` | 8 列（`LotId`/`LotSN`/`SOName`/`MOName`/`IsLocked`/`IsAssembly`/`CreateDate`），**62 行** |
| 企微群推送函数 | **只有基板有** | `jiban-mes-prod.dbo.API_SendWXGroupMsg`（68 个过程在用）；**通信正式无此过程**（`API_SendWXGroupMsg` / `API_SendWXMessage` 均为 NULL） |

### 锁定状态字段（推送模板各字段的来源）

| 模板字段 | 来源字段 | 库 |
|---|---|---|
| 批号 | `PCNFirstArticle.LotSN` / `PCNFirstArticle_Lock.LotSN` | 两侧都有 |
| 订单号 | `SOName` | 两侧都有 |
| 工单号 | `MOName` | 两侧都有 |
| 锁定状态 | `IsLocked`（bit） | 两侧都有 |
| **@ 对应人员工号** | 基板 `PCNFirstArticle.LockPersonNumber`（varchar(50)）/ `LockUserId` | **通信侧表里没有 ⇒ 需补列** |
| 锁定原因 | 固定文案「中兴PCN首件未送客户检验」 | — |
| 总装扫描时间 | 扫描当场 `GETDATE()` | 通信侧 |

### ⚠️ 母体变更的拦截其实没实装

- 通信正式库里**没有任何过程引用 `PCNFirstArticle_Lock`**（`sys.sql_modules` 里 `LIKE '%PCN%'` 命中 **0** 个过程）⇒ 表建了、灌了 62 行，但**通信侧 AUPS 扫描没有读它做拦截**。
- 基板侧推送过程 `PCN_Lock_PushToTX`（件 `105`）**至今未部署** ⇒ 通信那 62 行来源存疑（可能是早期手工灌入）。定时兜底 `PCN_LockList_SyncWithTX`（件 `106`）**不做**（master 2026-11-23 定：PCN 变更不需要定时任务）⇒ 跨厂一致性只靠实时链路。
- ⇒ 本需求（群推送）如果要「扫描到就提醒」，实际上得先补齐**判定数据到达通信侧**这一段，**不是纯加一条推送**。

### 可直接复用的件

- `dbo.API_SendWXGroupMsg(@Key, @Msg, @Workcode, @Type, @ReturnMessage OUTPUT)` —— 文本群消息 + @ 指定工号，`@Workcode` 逗号分隔，正好对上模板里的 `@(工号)`。基板已有，**通信侧没有，需先移植**（含机器人 Key 凭据，别把凭据写进仓库）。
- 企微 Key 从企业微信后台取；推送函数与凭据的处置照仓库红线：`secrets/` 里的凭据不进对话、不打印、不提交。

## 待确认

1. **库**：已定位为 **通信 `tongxin-mes-prod`**（AUPS 在这），锁定数据源在**基板 `jiban-mes-prod`**。待用户确认走「通信侧读通信本地锁定表」（需先修同步）还是别的路径。
2. **通信侧 `PCNFirstArticle_Lock` 补列**：加 `LockPersonNumber` / `LockUserId` / `LockDate`，否则推不出 @ 人员。
3. **拦截要不要一起做**：母体变更单承诺的「通信上线扫描对被锁批号实施拦截」未实装。本需求是只推送提醒，还是推送 + 拦截一起补？
4. **群推送渠道**：企业微信（现成函数 `API_SendWXGroupMsg`）还是别的；机器人 Key 与推送群由谁提供。
5. **AUPS 三个变体**：AUPS / AUPS2 / AUPS3 都扫，还是只 AUPS？三处都要挂推送就要改三个事务对象的主过程。
6. **锁定名单口径**：基板 9 条锁定行里 `IsPCNChange=0`（未标记 PCN 变更）也有 —— 推送判据是 `IsLocked=1` 就算，还是要加 `IsPCNChange=1`？
7. **附件 `PCN.png`** 尚未拿到。
