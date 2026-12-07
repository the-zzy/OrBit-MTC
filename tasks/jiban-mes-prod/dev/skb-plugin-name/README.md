# SKBP 插件：改命令 + 补多语言（基板正式库）

## 结论（2026-12-05 复核）

| 项 | 事实 | 证据 |
|---|---|---|
| 用户要的插件命令 | **SKBP** | 任务目录名 `skb-plugin-name`；用户 2026-12-05 截图确认「打错插件编码了」 |
| 库里实际建成的命令 | **SKRP** | `SysPlugIn.PluginCommand='SKRP'`（正式库/测试库都是） |
| 客户端截图里「插件名」栏显示 | `SKRP` | 客户端插件管理页的**「插件名」栏绑的是 `PluginCommand`**，「插件编号」栏绑的是 `PluginName` —— 见下 |
| 插件多语言区为什么全空 | 翻译行键建错了 | 库里只有 `TextModule='SMT套料检查报表'`（按插件名建的），而 MainView 关联键是 `PluginId` |

### 客户端「插件名/插件编号」栏对应关系（反直觉，已查证）

`SysMetadataField`（元对象 `SysPlugIn`，字段组 `MFG100000046`）：

| 字段 | 客户端标签 |
|---|---|
| `PluginCommand` | **插件名** |
| `PluginName` | **插件编号** |
| `PluginFileName` | 插件物理文件名 |
| `PluginParameter` | 插件运行参数 |
| `MetadataName` | 元对象名称 |
| `PluginType` / `PluginTypeName` | 插件类型 / 插件类型描述 |

所以截图那行 = 命令 `SKRP` + 名称「SMT套料检查报表」。

### 多语言翻译区的关联键（`dbo.SysPluginMainView` 源码）

```sql
LEFT OUTER JOIN SysText ON SysPlugIn.PluginId = SysText.TextModule
```

**键是插件主键 `PluginId`**，不是 `PluginCommand` / `PluginName` / `PluginDescription` / 对象名。
两个字段组：`MFG100000046`（插件默认组）、`MFG100000047`（Plugin Multi-language Description，Text1–Text8 对应英文/简中/繁中/日/韩/德/法/西）。

## 改动清单

| # | 改动 | 文件 |
|---|---|---|
| 1 | `SysPlugIn.PluginCommand`：`SKRP` → `SKBP` | `fix_plugin_command_and_multilang.sql` |
| 2 | 补一行 `SysText`：`TextModule = PluginId`（`SPI10000034M`），Text1/2/3 三列 | 同上 |
| 3 | 回滚 | `rollback.sql` |

不动的：菜单行 `SysMenu.PlugInId='SPI10000034M'`（按主键引用，改命令不影响）、元对象 `SMTKittingAuditReport`（`MTD1000002F4`）、3 个页签 / 14 条件 / 4 按钮 / 9 条文案（`TextModule` 是字段名/组名，与插件主键无关）。

## 影响面核查（已查，正式库）

| 检查 | 结果 |
|---|---|
| `sys.sql_modules` 里有 `'SKRP'` 的过程 | 0 行 |
| `SysParameter` 里含 `SKRP` | 0 行 |
| `SysMetadata` 里含 `SKRP` | 0 行 |
| `OrDroidPlugin.OrDroidPluginCommand='SKRP'` | 0 行 |
| `SysMenu.PlugInId='SPI10000034M'` | 1 行（`SMU1000005FX`，按主键引用，不受影响） |
| `SysPlugIn.PluginCommand='SKBP'` 是否被占 | 0 行（可占用） |

## 待确认

1. **`PluginDescription` 要不要一起改**：现在值是 `SMT套料放行门禁 核对流水/未闭环NG/按班汇总`（把按钮名拼一起了）。库内惯例是放**对象名**（对照 `TPCK`→`ToolingPrepCheck`、`DJHQ`→`DianJianHstoryQuery`、`QUMR`→`MOLotOnRecord`）。改成 `SMTKittingAuditReport` 更合惯例，但本次没动，等确认。
2. **旧的多语言行 `TextModule='SMT套料检查报表'`（`STX10000D9O9`）要不要删**：它接不上 MainView，是 2026-12-04 按插件名建错的那行。`TPCK` 那边同样情况的两行都留着，未清理。
3. **交付模板里写死的 `SKRP` 要同步改**（`tasks/jiban-mes-prod/dev/smt-kitting-release-gate/config/ReportMetadata.insert.sql.tpl`、`ReportMenu.insert.sql.tpl` 及 `config/generated/` 下 4 个生成物），否则重跑部署会再建一个 `SKRP`。本次未改。
4. 正式库执行需要按 `plans/sql-file-review.md` 走 SQL 文件审查（GPT‑6.2 Sol）+ 验证。
