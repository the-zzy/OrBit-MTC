---
name: mes-db
description: >-
  按工厂、MES/WMS、测试/正式选定唯一数据库，只调用该库的工具。用户提到基板、总装、通信、光元、数码、MES、WMS、测试、正式、查表、存储过程时先读。
---

# 数据库

跟用户说明用中文。真正执行的 MCP 名和工具名用英文，方便下命令。一个 MCP 只连一个库，不能在参数里换库。

没写系统时也是 MES。只有仓储写成 WMS。

| 环境 | 库 | 能做的事 |
|---|---|---|
| 基板 MES 测试 | `192.168.0.21` / `JIBAN` | 查表、执行存储过程、表增改、过程拉取与新增更新 |
| 基板 MES 正式 | `172.16.9.111` / `OrBitXIZC` | 查表、执行存储过程、表增改、过程拉取与新增更新 |
| 总装 MES 测试 | `172.16.9.112` / `TV` | 查表、执行存储过程、表增改、过程拉取与新增更新 |
| 总装 MES 正式 | `172.16.8.31` / `OrBitXIZC` | 查表、表增改、过程拉取与新增更新 |
| 通信 MES 正式 | `192.168.0.246` / `OrBitXICH` | 查表、表增改、过程拉取与新增更新 |
| 光元 MES 正式 | `172.16.8.244` / `OrBitXIZC` | 查表、表增改、过程拉取与新增更新 |
| 光元 WMS 正式 | `172.16.9.244` / `OrBitXIZC` | 查表、执行存储过程、表增改、过程拉取与新增更新 |
| 数码 MES 正式 | `172.16.8.111` / `OrBitXIZC` | 查表、表增改、过程拉取与新增更新 |

## 执行名

查表是 `query`，执行存储过程是 `execute`。**没有直接返回过程正文的工具** —— 看过程正文只能先找到对应的功能，再用 `procedure_pull` 拉到本地文件读。工具全名是 `mcp__{MCP名}__{动作}`，例如 `mcp__jiban-mes-test__query`。以下列出常用动作，当前注册以 `.mcp.json`、`db/catalog/<MCP名>` 和会话工具清单为准。服务端启动时会为支持 `query` 的库注册 `list_tables` 和 `describe_table`。

写库动作：`table_insert`（表增）、`table_update`（表改）、`table_delete_sql`（只生成 DELETE 语句，不执行）、`procedure_pull`（拉过程到 `var/procs/{MCP名}/` 落地文件）、`procedure_create`（新建过程）、`procedure_update`（更新过程，更新前校验本地版本与库内现网版本一致，不一致直接拒绝）。只读档不注册这些。

| 环境 | MCP | 可用动作 |
|---|---|---|
| 基板 MES 测试 | `jiban-mes-test` | `query` `execute` `table_insert` `table_update` `table_delete_sql` `procedure_pull` `procedure_create` `procedure_update` |
| 基板 MES 正式 | `jiban-mes-prod` | 同上 |
| 总装 MES 测试 | `zongzhuang-mes-test` | 同上 |
| 总装 MES 正式 | `zongzhuang-mes-prod` | `query` `table_insert` `table_update` `table_delete_sql` `procedure_pull` `procedure_create` `procedure_update` |
| 通信 MES 正式 | `tongxin-mes-prod` | 同上（无 `execute`） |
| 光元 MES 正式 | `guangyuan-mes-prod` | 同上（无 `execute`） |
| 光元 WMS 正式 | `guangyuan-wms-prod` | 同上（含 `execute`） |
| 数码 MES 正式 | `shuma-mes-prod` | 同上（无 `execute`） |
| 墨西哥 MES 正式 | `mexico-mes-prod` | 同上（无 `execute`） |
| 越南 MES 正式 | `vietnam-mes-prod` | 同上（无 `execute`） |

## 调用

1. 先确定工厂、系统、测试还是正式，只选上面的一套。
   - **按支线定默认**：`/ops` 运维排错 → **默认正式**（现场问题就发生在正式库）；`/dev` 开发功能 → **默认测试**（测试环境只用于开发功能验证）。
   - 用户明确说了测试/正式就照用户说的；这套库没有对应环境（表里只有正式）才用现有的。
   - 工具描述里写明了库名、地址和阶段，调用前核对一眼，别只看工具名后缀。
   - `execute` 会写数据：执行前先说明目标是哪套库，写正式库前必须确认。
   - 写工具（`table_insert` / `table_update` / `procedure_create` / `procedure_update`）同样先说清是哪套库、是测试还是正式；`table_delete_sql` 只出语句，让用户自己执行。
   - `procedure_update` 更新前会校验修改前版本与库内现网版本，不一致直接拒绝 —— 被拒说明库里被改过，先 `procedure_pull` 同步再改。
2. 只调用这一套的英文工具名。
3. 要查另一套库，换 MCP，不在参数里改地址或库名。
4. 别用其他对话里的库。这个对话查哪套，就只调哪套。
5. 默认账号是 `AIAssistant`；数码 MES 正式使用 `zhuozy`。凭据在 `secrets/{MCP名}.env`，不读进对话。

工具未出现或报找不到时，按当前客户端的工具清单核对服务器和动作。工具支持按需发现时，先发现该库的工具，再核对服务器是否获批、已启动，以及当前档位是否开放该动作。保留用户选定的目标库。若只是核对元数据，优先使用同库的 `scripts/query_meta.ps1` 对应只读动作。

过程报找不到或参数不匹配时，先找到对应的功能，再用同库的 `procedure_pull` 把过程拉到 `var/procs/{MCP名}/` 读文件，或 `query_meta.ps1 -Action proc -Key schema.过程名` 核对定义。按实际签名确认参数名、默认值和 OUTPUT 方向，再按本项目的 [MCP 参数规则](../../rules/mcp-execute-params.md) 决定执行方式。遇到超时或断线，先确认原调用是否结束及写入是否已提交，再决定后续动作。

架构表（`SysPlugIn`、`SysMetadata`、`MESTxnObject`、`MobileObject` 等）字段固定，快速查询用 `mes-meta-query` 技能和只读脚本 `scripts/query_meta.ps1`，不经过 MCP。

执行任何业务表 SQL（`SELECT` / `INSERT` / `UPDATE` / `DELETE`）前，先读 `sql-query-safety` 技能：查表规模、分级处置、红线，以及禁止直接写入的表。

## 改过程 / DDL

- 首选项目虚拟环境：`.venv/Scripts/python.exe -I scripts/proc_tool.py get|put --source <MCP名> ...`。
- 系统 `python` 在这台机器上是 WindowsApps 的别名桩：任何调用都**退出码 49、无输出**；系统环境也没装 `pymssql`。看到这种结果先怀疑解释器，不要怀疑库或凭据。
- 没有 venv、或要一次执行多条批处理时用 `scripts/proc_sql.ps1 -Env <MCP名> -Action get|put -File <路径> [-DryRun]`。整个脚本在一个事务里执行，`-DryRun` 校验后回滚。
- 改正式库的顺序：`get` 把当前定义备份到 `tasks/{库}/{类别}/{功能}/<过程名>.rollback.sql` → 改脚本 → `put -DryRun` → `put` → 查 `OBJECT_DEFINITION` 确认已生效。
