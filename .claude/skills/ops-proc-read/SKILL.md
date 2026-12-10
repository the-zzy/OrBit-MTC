---
name: ops-proc-read
description: >-
  读 MES 存储过程的正确姿势：按需取到固定本地位置、先定位再跳读、不整份读大过程。
  用户要排查某个过程逻辑、找某个报错文案出自哪段、看校验条件、跟踪某张表的读写时用。
  改过程走 stored-procedure-rules；查表结构和索引走 mes-meta-query 的 schema。
---

# 读存储过程

MES 的过程动辄几千行、几十 KB。整份读进上下文既慢又贵，而且后面每一轮都会重复带上。按下面的顺序做。

**看过程正文的唯一路径**：先找到对应的功能（功能目录 `library/{plant}/{command}/` 里挂着过程名），再把过程拉到本地文件，然后读文件。库里没有「直接返回过程正文」的工具，也不该把正文贴进对话。

## 一、先取到固定位置

过程一律落到固定路径，取过一次就复用：

```text
var/procs/{MCP名}/{过程名}.sql
var/procs/{MCP名}/_index.tsv          过程名 <TAB> 修改时间
```

```powershell
.venv/Scripts/python.exe -I scripts/proc_local.py --source jiban-mes-prod --name Txn_AOIAutoScan_before
```

- 本地文件在、库里 `modify_date` 没变 → 打印 `cached`，直接 Read 本地文件。
- 库里改过 → 自动重拉，打印 `updated`。
- 要强制重拉加 `--refresh`。

也可以用库 MCP 的 `procedure_pull`（落到同一个 `var/procs/{MCP名}/` 路径），它会记下修改前版本的哈希，
`procedure_update` 更新过程时拿它做校验：库里现网和修改前版本不一致就直接拒绝。

**只取当前要看的那个过程，不要批量拉全库**（一套库一万多个过程、上百 MB）。需要看第二个时再取第二个。

`MCP名` 按 `mes-db` 的英文名。没有 `proc_local.py` 可用时退回 `scripts/proc_tool.py get --out var/procs/{MCP名}/{过程名}.sql`，或 `query_meta.ps1 -Action proc`（默认也落盘只返回路径，`-Full` 才回全文）。

## 二、先看大小，再决定怎么读

```powershell
(Get-Item var/procs/{MCP名}/{过程名}.sql).Length
```

| 大小 | 读法 |
|---|---|
| < 20 KB | 整份 Read 可接受；但**只需要其中 1~3 段时仍先 Grep 定位再跳读**，整份进上下文后每轮都要重复带上 |
| 20~60 KB | 先用 Grep 定位，只读命中行前后各 30~60 行 |
| > 60 KB | 必须 Grep 定位，**禁止整份读** |

## 三、定位，不要顺序读

按目标选一种入口，拿到行号后再 `Read offset/limit`：

| 要找什么 | Grep 什么 |
|---|---|
| 某句报错出自哪段 | 报错文案的前几个字（中文照样能搜） |
| 某张表在哪被读/写 | 表名（区分 `INSERT`/`UPDATE`/`FROM`） |
| 所有拦截点 | `RETURN -1`、`SET @I_ReturnMessage`、`RAISERROR` |
| 段边界 | `PRINT '数字'`（这类过程常用来标记步号）、`BEGIN TRY`、`IF @I_Sender` |
| 参数清单 | 过程头 `@` 开头的行 |
| 某面别/某状态分支 | `@Side`、`@LotSN`、`@I_OrBitUserName` |

```powershell
# 例：所有校验点，带行号
rg -n "SET @I_ReturnMessage|RETURN -1" var/procs/jiban-mes-prod/Xxx.sql
```

命中很多时只取前 20 行看分布，再挑要追的那几条。

## 四、读片段时带上上下文

- 一个校验通常是 `IF NOT EXISTS (...) BEGIN SET ... RETURN -1; END;` 五到十行，前后各带 20 行足够。
- 分支条件往往在前面几百行的变量赋值里。看到 `@WorkcenterId`、`@Side` 这类变量，先追它**最后一次被赋值**的位置（Grep `@WorkcenterId =`），再判断分支走不走得到。
- 同一个判断在多个过程里重复时（例：AB 面账号白名单散在 4 个过程），确认哪一个是当前页签真正调用的，别改错文件。

## 五、判断这段还生效吗

过程里大量死代码（注释块、前面已 `RETURN` 的分支）。判断一条判断是否生效：

1. 往上找最近的 `RETURN`/`RETURN -1`，看有没有无条件提前退出。
2. 找到达它的路径上的 `IF` 条件，确认这次调用能不能满足。

例：`Txn_AOIAutoScanBSide_before` 里 `@Side='AB'` 的判断，前面有 `IF @Side <> 'B' RETURN -1;`，所以永远走不到，是死代码。

## 六、不要做的事

- 不要为了看一段逻辑把 60 KB 过程整份读进来。
- 不要整读过程后只用其中两三段 —— 先 Grep 定位，只读要的那几段。
- 不要每轮都重新 `proc_local.py --refresh`，先让 `cached` 命中。
- 不要用 `proc_tool.py get` 重复取已经在 `var/procs/` 里的过程。
- 不要改过程 —— 读是读，改走 `stored-procedure-rules`，且先备份成 `.rollback.sql`。
- 不要一次取多个过程「备用」，用到再取。

## 和别处的分工

| 要做什么 | 走哪里 |
|---|---|
| 表有哪些列、什么类型、什么索引、多大 | `mes-meta-query` 的 `-Action schema` |
| 这条 SELECT 能不能跑 | `sql-query-safety` |
| 改过程 | `stored-procedure-rules` |
| 这个功能整体怎么用 | `ops` 对应梳理技能，最终落 `survey.md` |
