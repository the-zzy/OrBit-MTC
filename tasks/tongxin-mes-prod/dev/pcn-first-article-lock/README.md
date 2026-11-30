# PCN 送还首件 · 通信侧（跨库锁定同步目标库）

> 来源：OA 变更单 · 变更主题「PCN 送还首件开发」
> 状态：**已解决**（2026-10-19 结清）｜ 通信侧需求 4 已上
> 主体卡（基板正式侧）：`tasks/jiban-mes-prod/dev/pcn-first-article-lock/`
> **衍生需求**：`tasks/requirements/req2-pcn-lock-aups-push.md`（PCN 锁定批号在总装上线扫描 AUPS 时群推送）—— **AUPS 就在本库**
> 原卡：`e:/work/15-Tasks/_archive/2026-09-23-oqcf-oqa-pcn/TASK.md`
> **口径（2026-11-23）**：任务业务上已完成。本卡以**库内实际存储过程与对象为准**，文档文字若与库内不一致，一律以库内为准。下方遗留项仅作历史记录，不再跟踪。

## 一句话

通信侧是 PCN 首件锁定的**跨库同步目标库**：基板侧把首件锁定状态推过来，通信上线扫描对被锁批号实施拦截。

## 库内现状（2026-11-23 复核通信正式 `OrBitXICH` @ `192.168.0.246`）

| 对象 | 实测 |
|---|---|
| `dbo.PCNFirstArticle_Lock` | 表存在，**62 行**（有 `IsLocked` / `IsAssembly` / `CreateDate` 默认约束） |
| 主键 | `PK_PCNFirstArticle_Lock` |
| 其它 PCN 相关对象 | 无（推送在通信侧不需要过程，锁状态由基板侧写过来） |

> 说明：通信侧 62 行 vs 基板侧 `PCNFirstArticle` 124 行 —— 约一半。**基板侧推送过程 `PCN_Lock_PushToTX` 至今未部署**（基板卡遗留第 2 条），这 62 行的来源需现场确认是历史手工灌入还是别的路径。
> ⇒ **通信侧的锁定拦截目前没有可靠的上游保证**。⚠️ master 2026-11-23 定：**PCN 变更不做定时任务**（基板侧 `PCN_LockList_SyncWithTX` 定时对账不做）⇒ 跨厂一致性只靠实时推送链路，链路断则不会自动补齐。

## 关键结论

- ⭐ **跨厂按 `MOId` 关联，不按 `MOName` 字符串** —— 通信工单号 10 位、基板 12 位左补零，字符串比对必 0 命中。
- ⛔ 通信侧已同步的锁定数据**不删除**（避免状态丢失）；如需撤销只停用功能、不清数据。
- 通信上线扫描对被锁批号拦截 ⇒ 若误锁，在 PDA 界面即时解锁，5 分钟内恢复生产。

## 交付物实体位置

| 内容 | 路径 |
|---|---|
| 通信侧交付件（`109*` / `111` / `116` / `118` / `119` / `120`） | `e:/work/10-Projects/szmtc-jb/2026-09-23-oqcf-oqa-pcn/deliverables/` |
| 通信写通道（仅建表） | `e:/work/10-Projects/szmtc-tx-prod/src/txapply.sh` |

## 后续改动怎么落

- 通信正式 MCP（`tongxin-mes-prod`）只有 `query`，**不能写**；要写库走一次性直连脚本，执行前确认连的是 `192.168.0.246`（不是基板 `172.16.9.111`、不是总装 `172.16.8.31`）。
- 脚本走 `scripts/proc_sql.ps1 -Env tongxin-mes-prod -Action get|put -File <路径> [-DryRun]`。
