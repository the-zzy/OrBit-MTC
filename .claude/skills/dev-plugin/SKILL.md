---
name: dev-plugin
description: >-
  配置 MES 插件入口：普通插件表 SysPlugIn，和 OrDroid 插件表 OrDroidPlugin。
  含插件命令、PluginFileName、绑定串、PC 菜单。用户要「注册插件」「加插件」「挂菜单」「OrDroid 插件」「改插件命令」时用。
  对象本体仍走四类开发技能；只查插件走 mes-meta-query。
---

# 插件配置

> **调用契约（Agent）**：凡要**新建或改** `SysPlugIn`、`OrDroidPlugin`、以及普通插件的 `SysMenu` 行，**必须先完整 Read 本文件**。对象、字段、按钮、过程不在这里写。

插件是入口，不是页面本身。页面在四类对象技能里。

表名是 `OrDroidPlugin`（OrDroid，不是 OrDriod）。

## 0. 两张表

| | 普通插件 | OrDroid 插件 |
|---|---|---|
| 表 | `SysPlugIn` | `OrDroidPlugin` |
| 谁打开 | PC 客户端 | PDA / OrDroid |
| 命令列 | `PluginCommand` `char(5)` | `OrDroidPluginCommand` |
| 文件名列 | `PluginFileName` | `OrDroidPluginFileName` |
| 挂到界面 | 标准元、查询元走 `SysMenu` | 页面挂在 `OrDroid_MobileObject`，步骤在 `dev-mobile-txn` |

两边命令各自唯一，不是同一张表。`KDYN`（PC 标准元）和 `CKDYN`（PDA）只差一个字母，查错表会得到空行。每次都两边都查。

对象本体：

| `PluginFileName` | 对象技能 |
|---|---|
| `Plugin Standard.dll` | `dev-standard-metadata` |
| `Plugin Query.dll` | `dev-report-metadata` |
| `PluginMESStaticTxn.dll` | `dev-static-txn` |
| `PluginMESMobile.dll` | `dev-mobile-txn` |
| `Plugin Workflow.dll` | 没有对应技能，停下说明 |

`PluginFileName` 对不上就停，不按命令名猜。

## 1. 先查两边

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/query_meta.ps1 `
  -Env {MCP名} -Action plugin -Key {命令}
```

`Channel=PC` 是 `SysPlugIn`，`Channel=OrDroid` 是 `OrDroidPlugin`。比较命令时两边都 `RTRIM`。

- 目标表 0 行：可以新建。命令先跟用户确认，5 位以内，不足补尾空格。
- 目标表多行：停下列出来问。
- 命令已在：复用这一行的 ID，不再插一行。要改 `PluginFileName`（等于换成另一类对象）先停下来问。
- 只加页面、插件已经在：不新建插件行。标准元子页面用 `ParentMetadataId`；PDA 多页用已有 `OrDroidPluginId`。

## 2. 普通插件 `SysPlugIn`

已交付脚本里出现过的列（查询元模板和静态事务模板的并集）：

`PluginId` `PluginCommand` `PluginName` `PluginDescription` `PluginType` `PluginFileName` `PluginImageURL` `SOPId` `PluginParameter` `MetadataId` `IsActivity` `Protected` `IsHidden` `WorkflowId` `IsUseWorkflow` `IsFullScreen` `CreateDate`

同一类插件抄同类既有行，不要把两类的空值混用：

| 列 | 查询元模板 | 静态事务模板 |
|---|---|---|
| `PluginType` | `'1'` | `N'1'` |
| `SOPId` / `WorkflowId` | 12 个空格 | `N''` |
| `IsFullScreen` | `NULL` | `0` |
| `MetadataId` | 元对象 ID | `N''`（对象不挂在这列） |
| `PluginParameter` | `''` | `[MESTXN:对象名][N]` |

`IsActivity=1`，`Protected=0`，`IsHidden=0`，`IsUseWorkflow=0`。标准元与查询元同一套列，`PluginFileName` 和 `MetadataId` 按 `dev-standard-metadata` 的差异表填。

绑定：

| 类型 | `PluginParameter` | 另外要写的 |
|---|---|---|
| 标准元、查询元 | 空。对象靠 `MetadataId` | 元对象技能负责 `SysMetadata` |
| 静态事务 | `[MESTXN:对象名]`，后缀原样抄：`[N]` `[NoToolBar]` `[NoLotScan]` `[NoSpecCheck]` | `SysParameter.ParameterName` 等于整串 `PluginParameter`，`ParameterValue` 等于对象名。映射行的插法在 `dev-static-txn` 的模板 §4.1 |
| 移动事务的 PC 插件 | `[MOBILETXN:对象名]` | PC **页签**不是这一行。页签是 `SysParameter` 组名 `[MOBILETXN:组名]`，见 `dev-mobile-txn` |

`AutoGeneratePlugInDoMethod` / `SysPluginSaveData` 写的是 `SysPlugin`。基板库没有这张表，不要调。

取号同一行只用一套。平台函数是 `EXEC dbo.SysGetObjectPKId @ObjectName = N'SysPlugIn'`。离线脚本用 `gen_config.py` 的 `SPI` 前缀，按目标库当前最大值 +1。测试库生成的 `PluginId` 不要拿到正式库执行。

命令占用时停下换命令，不覆盖原行。重复会 `NamingConflicts`。

## 3. 普通插件的菜单

只给标准元和查询元插菜单。静态事务的 `SysMenu.AccessList` 是加密签名，脚本不插，交客户端。移动事务的 PC 页签不走 `SysMenu`。

```sql
INSERT INTO dbo.SysMenu (MenuId, MenuGroupId, PlugInId, MenuSequence)
VALUES (@MenuId, @MenuGroupId, @PluginId, @MenuSequence);
```

不写 `AccessList`。`MenuSequence` 按字符串排序。组从 `SysMenuGroup` → `SysUserGroup` → `SysApplication` 查，MES / WMS 分开，组名先跟用户确认。同组同 `PlugInId` 已有行就复用。

`MenuId` 用 `SMU` 前缀或 `SysGetObjectPKId @ObjectName = N'SysMenu'`，同样只选一套。

## 4. OrDroid 插件 `OrDroidPlugin`

本仓库没有 `OrDroidPlugin` 的 INSERT 模板。不要拿 `SysPlugIn` 的列名去插这张表。

`query_meta.ps1 -Action mobile` 已经读到的列：

`OrDroidPluginId` `OrDroidPluginCommand` `OrDroidPluginName` `OrDroidPluginDescription` `OrDroidPluginFileName` `IsHorizontal`

新建前先 `-Action schema -Key OrDroidPlugin`，再抄同库一条既有 PDA 插件，INSERT 列和它对齐。`OrDroidPluginFileName` 抄那条既有行，不写成 `SysPlugIn.PluginFileName`。

`gen_config.py` 还没有这张表的前缀。既有 ID 形如 `OD0100000005`。先看同表字母头再取号，不用 `NEWID` 截断。

只往已有 OrDroid 插件加页面时，不插入新的 `OrDroidPlugin`。页面行 `OrDroid_MobileObject`（`OrDroidPluginId`、`MobileObjectId`、`MobileObjectSequence`）和组是否已满，按 `dev-mobile-txn` 做。

PC 侧若还要一个普通插件入口，另插一行 `SysPlugIn`，`PluginFileName='PluginMESMobile.dll'`。这是第二行，不是把 OrDroid 那一行改到 `SysPlugIn`。

## 5. 交付和验收

| 文件 | 内容 |
|---|---|
| `config/plugin.insert.sql.tpl` | 本次要动的那张插件表，幂等 |
| `config/menu.insert.sql.tpl` | 仅标准元、查询元需要菜单时 |
| `README.md` | 命令、哪张表、菜单组或 OrDroid 插件 ID、没有改对象本体时写明 |

| 检查 | 判据 |
|---|---|
| 查两边 | `plugin` 动作能看到新行，频道对 |
| 命令 | `RTRIM` 后唯一；长度在 5 以内 |
| 类型 | `PluginFileName` 和对象技能一致 |
| 绑定 | 标准元/查询元的 `MetadataId` 指对本元对象；静态事务的 `PluginParameter` 在 `SysParameter` 里有同名行 |
| 菜单 | 只出现在标准元或查询元上；没有写 `AccessList` |
| OrDroid | 列来自同表既有行，不是 `SysPlugIn` 的列 |

## 6. 坑

1. 只查 `SysPlugIn`，漏了 `OrDroidPlugin`。
2. 用 `SysPlugIn` 的列插入 `OrDroidPlugin`。
3. 命令已存在仍再插一行。
4. 把查询元的 `SOPId`（12 空格）和静态事务的 `SOPId`（空串）抄混。
5. 移动事务 PC 页签插了 `SysMenu`。
6. 调用 `SysPluginSaveData`（表名少一个 I，基板库没有）。
7. 测试库的 `PluginId` 拿到正式库执行。
8. 子页面或 PDA 加一页时又新建一套插件。
