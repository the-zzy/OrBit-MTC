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
| 怎么生成 | 脚本插 `SysPlugIn` 一行 | 脚本调 `CreateOrDriodPluginDoMethod`（§2.1），或客户端插件管理页的「Create OrDriod Plugin」按钮 |

两边命令各自唯一，不是同一张表。`KDYN`（PC 标准元）和 `CKDYN`（PDA）只差一个字母，查错表会得到空行。

对象本体：

| `PluginFileName` | 对象技能 |
|---|---|
| `Plugin Standard.dll` | `dev-standard-metadata` |
| `Plugin Query.dll` | `dev-report-metadata` |
| `PluginMESStaticTxn.dll` | `dev-static-txn` |
| `PluginMESMobile.dll` | `dev-mobile-txn` |
| `Plugin Workflow.dll` | 没有对应技能，停下说明 |

`PluginFileName` 对不上就停，不按命令名猜。

## 1. 先查标准插件

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/query_meta.ps1 `
  -Env {MCP名} -Action plugin -Key {命令}
```

**插件查找只查标准插件 `SysPlugIn`**：标准插件占绝大多数，排查时不需要 OrDroid 插件。比较命令时两边都 `RTRIM`。

- 目标表 0 行：可以新建。命令先跟用户确认，5 位以内，不足补尾空格。
- 目标表多行：停下列出来问。
- 命令已在：复用这一行的 ID，不再插一行。要改 `PluginFileName`（等于换成另一类对象）先停下来问。
- 只加页面、插件已经在：不新建插件行。标准元子页面用 `ParentMetadataId`；PDA 多页用已有 `OrDroidPluginId`。

查不到就是没有：`-Action plugin` 返回 `found=false` 就直接回「库里没有这个插件」，不要再用 `%关键词%` 去各张表扩展搜一遍。

## 2. 生成插件的合法路径

| 需求 | 走哪条路 |
|---|---|
| 「生成插件」「注册插件」「加个插件入口」 | **默认就是标准插件**：`SysPlugIn` 一行，按 §3 插 |
| 要 PDA 端的 OrDroid 插件 | **特殊需求**：脚本调平台过程 `CreateOrDriodPluginDoMethod`（见 §2.1），不手写 INSERT |

OrDroid 插件的合法路径：MES 客户端的**插件管理**页（插件命令 `PLUG`，元对象 `SysPlugIn`）上的按钮 **「Create OrDriod Plugin」**，过程 `CreateOrDriodPluginDoMethod`。这个过程一次做完：

1. 只接受 `PluginType='5'`（移动事务对象）的插件；不是就报「非移动事务对象类型，不可生成OrDroid插件」。
2. 同一命令已经有 `OrDroidPlugin` 行 → 拒绝重复生成（「已生成，请勿重复生成」）。
3. 插 `OrDroidPlugin` 一行（`OrDroidPluginType='1'`、`IsActivity=1`、`OrDroidPluginFileName` 是空串）。
4. 按 `SysParameter` 里 `[MOBILETXN:]` 的顺序插 `OrDroid_MobileObject` 页面映射行。
5. 插 `SysText` 一行（`TextOwner='[Public Text]'`）。

**编码（插件命令）必须一致**：`OrDroidPlugin.OrDroidPluginCommand` 原样取 PC 插件的 `SysPlugIn.PluginCommand`，不另取号、不加前缀后缀、不改大小写。按钮生成天然如此（过程直接把 `PluginCommand` 抄过去），两边同命令，PDA 端才对得上。

所以：

- 交付脚本里**不出现** `INSERT INTO dbo.OrDroidPlugin`。要 OrDroid 插件，走 §2.1 的过程调用。
- 生成后用 `-Action mobile -Key 命令` 核对：能取到 `OrDroid_MobileObject` 的页面映射，命令和 PC 插件一致。
- 只往已有 OrDroid 插件加页面时，不重新生成插件。页面行 `OrDroid_MobileObject`（`OrDroidPluginId`、`MobileObjectId`、`MobileObjectSequence`）和组是否已满，按 `dev-mobile-txn` 做。
- PC 侧若还要一个普通插件入口，另插一行 `SysPlugIn`，`PluginFileName='PluginMESMobile.dll'`、`PluginType='5'`。这是第二行，不是把 OrDroid 那一行改到 `SysPlugIn`。

### 2.1 脚本生成 OrDroid 插件（不用现场点按钮）

客户端那个「Create OrDriod Plugin」按钮背后就是过程 `CreateOrDriodPluginDoMethod`，
**脚本可以直接调它**（2026-12-01 在基板正式库验证过：普通插件 + OrDroid 插件一次装完）：

```sql
DECLARE @Msg NVARCHAR(MAX) = N'';
DECLARE @Fld NVARCHAR(100) = N'';
EXEC dbo.CreateOrDriodPluginDoMethod
        @I_Sender = N'PLUG',
        @I_ReturnMessage = @Msg OUTPUT,
        @I_ExceptionFieldName = @Fld OUTPUT,
        @I_LanguageId = '1',
        @I_PlugInCommand = 'SMTK',          -- = SysPlugIn.PluginCommand 原样
        @I_OrBitUserId = '',
        @I_OrBitUserName = N'Agent',
        @I_ResourceId = '',
        @I_ResourceName = N'',
        @I_PKid = @PlugId,                  -- ← 关键：传新插件自己的 PluginId
        @I_ParentPKId = '',
        @I_Parameter = N'[MOBILETXN:组名]';
```

要点：

1. `@I_PKid` 传**这条插件自己的** `PluginId`。过程靠它去 `SysPlugIn` 取命令/名称/`PluginParameter`；
   传错会拿别人的插件生成 OrDroid 插件。
2. 过程自己按 `PluginParameter` 指向的 `SysParameter` 组、按 `ParameterValueEx` 顺序插页面映射 ——
   所以**先把 `[MOBILETXN:组名]` 的页签行插好，再调这个过程**，页面才挂得全。
3. 幂等：脚本侧套 `IF NOT EXISTS (SELECT 1 FROM dbo.OrDroidPlugin WHERE RTRIM(OrDroidPluginCommand)='命令')`；
   过程本身也会拒绝重复生成（返回「已生成，请勿重复生成」）。
4. 过程会自己插 `OrDroidPlugin` + `OrDroid_MobileObject` + `SysText` 三样，**脚本不要自己插**。
5. 回滚时脚本可以删干净这三样（页面映射 → `SysText` → `OrDroidPlugin` → `SysPlugIn`）。

## 3. 普通插件 `SysPlugIn`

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

移动事务的 PC 插件 `PluginType='5'`（`PluginMESMobile.dll` 那一类；`1` 是普通 PC 插件）。

绑定：

| 类型 | `PluginParameter` | 另外要写的 |
|---|---|---|
| 标准元、查询元 | 空。对象靠 `MetadataId` | 元对象技能负责 `SysMetadata` |
| 静态事务 | `[MESTXN:对象名]`，后缀原样抄：`[N]` `[NoToolBar]` `[NoLotScan]` `[NoSpecCheck]` | `SysParameter.ParameterName` 等于整串 `PluginParameter`，`ParameterValue` 等于对象名。映射行的插法在 `dev-static-txn` 的模板 §4.1 |
| 移动事务的 PC 插件 | `[MOBILETXN:对象名]` | PC **页签**不是这一行。页签是 `SysParameter` 组名 `[MOBILETXN:组名]`，见 `dev-mobile-txn` |

`AutoGeneratePlugInDoMethod` / `SysPluginSaveData` 写的是 `SysPlugin`。基板库没有这张表，不要调。

取号同一行只用一套。平台函数是 `EXEC dbo.SysGetObjectPKId @ObjectName = N'SysPlugIn'`。离线脚本用 `gen_config.py` 的 `SPI` 前缀，按目标库当前最大值 +1。测试库生成的 `PluginId` 不要拿到正式库执行。

命令占用时停下换命令，不覆盖原行。重复会 `NamingConflicts`。

**`PluginDescription` 惯例**：放**对象名**（`TPCK`→`ToolingPrepCheck`、`DJHQ`→`DianJianHstoryQuery`、`QUMR`→`MOLotOnRecord`），不是按钮名拼接。`PluginName` 放中文显示名。


### 3.1 插件名的中英文（客户端「插件多语言翻译」区）

客户端插件管理页底部那个「插件多语言翻译」区，读的是 `SysText` 里
**`TextModule = SysPlugIn.PluginId`**（插件主键，`SPI100000xxx`）那一行：

| 列 | 填什么 |
|---|---|
| `Text1` | 英文名（如 `SMT Kitting Audit Report`） |
| `Text2` | 简体中文 |
| `Text3` | 繁体中文 |

**口径来自 `dbo.SysPluginMainView`（`PLUG`「插件管理」的 MainView）源码，不要靠反查老插件猜**：

```sql
LEFT OUTER JOIN SysText ON SysPlugIn.PluginId = SysText.TextModule
```

关联键是**插件主键 `PluginId`**，不是 `PluginName`、不是 `PluginDescription`、不是元对象名。
拿不准就 `procedure_pull` 把 `SysPluginMainView` 拉到 var/procs/{MCP名}/ 再读文件确认，别猜。

**发布插件时这一行必须一起写**，否则客户端那一区整片空白。

⚠️ **客户端插件管理页的栏位名是反直觉的**（元对象 `SysPlugIn`，字段组 `MFG100000046`）：

| 客户端栏位 | 实际字段 |
|---|---|
| **插件名** | `PluginCommand`（5 位命令码） |
| **插件编号** | `PluginName`（中文名） |

截图里「插件名」那栏显示的是命令码。看图时先分清这两栏，别把 `PluginName` 当成命令。


踩坑记录（同一个功能连错三版）：

| 日期 | 用的关联键 | 结果 |
|---|---|---|
| 2026-12-03 | `TextModule = PluginName` | 翻译区空 |
| 2026-12-04 | `TextModule = PluginDescription` | 还是空 |
| 2026-12-04 | **`TextModule = PluginId`** | ✅ |

⚠️ **v2 为什么"看着对"**：按 `PluginDescription` 反查时，`SysText` 里碰巧有同名行
（`ToolGroup` / `ToolManage` / `TurnoverTool` 那些是给**元对象界面**用的），跟插件翻译区无关。
**拿巧合当证据，没读 MainView** —— 这是这次绕三圈的根因。

```sql
DECLARE @PluginId NVARCHAR(12);
SELECT @PluginId = RTRIM(PluginId) FROM dbo.SysPlugIn WITH(NOLOCK) WHERE PluginCommand = N'你的命令';

IF NOT EXISTS (SELECT 1 FROM dbo.SysText WHERE TextModule = @PluginId)
    INSERT INTO dbo.SysText (SysTextId, TextOwner, TextModule, TextControl,
                             Text1, Text2, Text3, Text4, Text5, Text6, Text7, Text8,
                             CreateDate, Protected)
    VALUES (SUBSTRING(CONVERT(char(36), NEWID()), 1, 12), N'[Public Text]', @PluginId, N'',
            N'English Name', N'插件中文名', N'插件繁體', N'', N'', N'', N'', N'', GETDATE(), 0);
```

- `TextModule` 填 **`SysPlugIn.PluginId`**，先按 `PluginCommand` 查出主键再插，别硬编码。
- ⚠️ **别用 `SysTextSaveModuleValue`**：它内部 `SysGetObjectPKId` 取号的序列落后于实际数据，
  会撞已有行主键（2026-12-04 实测撞上别的功能刚建的 `STX10000D9O9`）。主键用 `NEWID()` 派生，
  与 `SysText` 表默认值一致。
- 发布后必查（**照 MainView 的关联方式**）：
  ```sql
  SELECT p.PluginCommand, p.PluginName, RTRIM(p.PluginId) AS PluginId,
         t.Text1, t.Text2, t.Text3
  FROM dbo.SysPlugIn p LEFT OUTER JOIN dbo.SysText t ON p.PluginId = t.TextModule
  WHERE RTRIM(p.PluginCommand) = N'你的命令';
  ```
  `Text1/Text2/Text3` 三列任一为空 = 没写全；整行不存在 = 没插。
- 库里老插件也有只填了 `Text1`、`Text2` 空着的（历史欠账）——新建的三个都要填。
- 同一份插件脚本里顺手把**查询条件标题、页签名**的 `SysText` 也写了（`TextModule` = 字段名 / 组名），
  缺了界面上的标题就是英文名，见 `dev-report-metadata`。

## 4. 普通插件的菜单

只给标准元和查询元插菜单。移动事务的 PC 页签不走 `SysMenu`。

### ⭐ 走标准 SaveData 过程，不要手写 INSERT（2026-12-04 查证修正）

**旧结论「静态事务的 `SysMenu.AccessList` 是加密签名，脚本不插，交客户端」是错的。**
正式库 `dbo.SysMenuSaveData` 的 `@AccessList` 收的是**明文**（NVARCHAR），过程内部调
`dbo.fn_EncryptString(@AccessList)` 加密后写 `SysMenu.AccessList`；反解用 `dbo.fn_DecryptString`。
所以**标准元、查询元、静态事务都能脚本挂菜单**，一律走这个过程：

```sql
DECLARE @mid CHAR(12);
EXEC dbo.SysGetObjectPKId @ObjectName = N'SysMenu', @PKID = @mid OUTPUT;

DECLARE @msg NVARCHAR(MAX) = N'', @isNew BIT = 0, @errf NVARCHAR(100) = N'';
EXEC dbo.SysMenuSaveData
     @I_ReturnMessage      = @msg  OUTPUT,
     @I_IsNewRow           = @isNew OUTPUT,
     @I_ExceptionFieldName = @errf OUTPUT,
     @I_PKId               = @mid,          -- 新菜单行主键
     @I_ParentPKId         = @MenuGroupId,  -- 菜单组
     @PlugInId             = @PluginId,
     @MenuSequence         = N'22',
     @AccessList           = N'(0)',         -- 明文！常见值 (0)
     @PluginName           = N'插件名',
     @PluginCommand        = N'命令',
     @AccessCode           = N'';
```

- `@AccessList` 明文：普通查询菜单一律 `(0)`；报表类才是长串 `-(COLS)-(DYZBH)…[-1][-3]…`。
- 过程自带命名冲突检查（`PlugInId + MenuGroupId` 已有行 → 返回 `NamingConflicts`）。
- `MenuId` 用 `SysGetObjectPKId 'SysMenu'` 实时取，不硬编码。

### 选菜单组：同名组要靠 UserGroupId 认

`SysMenuGroup` 里**不同 UserGroupId 下可能有同名 MenuGroupName**（如「B.Inquiry」有 4 个 MenuGroupId）。
查组时必须带上归属用户组，否则挂错组：

```sql
SELECT mg.MenuGroupId, mg.MenuGroupName, mg.UserGroupId, ug.UserGroupName
FROM   dbo.SysMenuGroup mg WITH(NOLOCK)
LEFT JOIN dbo.SysUserGroup ug WITH(NOLOCK) ON ug.UserGroupId = mg.UserGroupId
WHERE  ug.UserGroupName = N'TV 品质查询';
```

`SysMenuGroup.UserGroupId` 就是这个菜单组归属的用户组；`SysUser_UserGroup` 决定谁能看到。
组从 `SysMenuGroup` → `SysUserGroup` → `SysApplication` 查，MES / WMS 分开，组名先跟用户确认。

### 静态事务挂菜单的前提

| 前提 | 说明 |
|---|---|
| 插件类型 | `PluginType=1` + `PluginMESStaticTxn.dll`（正式库有 10+ 条同类菜单行，先查有没有先例） |
| 对象绑定串 | `SysPlugIn.PluginParameter = '[MESTXN:对象名][N]'` |
| 参数映射行 | `SysParameter` 里要有 `'[MESTXN:对象名][N]'` = 对象名 这一行，缺了客户端打不开页面 |

## 5. 交付和验收

| 文件 | 内容 |
|---|---|
| `config/plugin.insert.sql.tpl` | 只放 `SysPlugIn` 的插入，幂等。OrDroid 插件不在这文件里 |
| `config/menu.insert.sql.tpl` | 需要菜单时（走 `SysMenuSaveData`，标准元/查询元/静态事务都适用） |
| `README.md` | 命令、哪张表、菜单组；还要 OrDroid 插件时写明「请在客户端插件管理页点『Create OrDriod Plugin』」；没有改对象本体时写明 |

| 检查 | 判据 |
|---|---|
| 查标准插件 | `plugin` 动作能看到新行 |
| 命令 | `RTRIM` 后唯一；长度在 5 以内 |
| 类型 | `PluginFileName` 和对象技能一致 |
| 绑定 | 标准元/查询元的 `MetadataId` 指对本元对象；静态事务的 `PluginParameter` 在 `SysParameter` 里有同名行 |
| 菜单 | 走 `SysMenuSaveData` 建的行；`AccessList` 解密后与同组其它行一致（查询类 `(0)`）；菜单组归属的用户组对 |
| 多语言 | 插件中文名有 `SysText` 行（§3.1），`Text1`/`Text2`/`Text3` 都非空 |
| OrDroid | 脚本调 `CreateOrDriodPluginDoMethod` 生成（§2.1）；脚本里没有 `INSERT INTO dbo.OrDroidPlugin`；`OrDroidPluginCommand` 与 PC 插件的 `PluginCommand` 一致 |

## 6. 坑

1. 插件查找只查 `SysPlugIn`，不要顺手把 `OrDroidPlugin` 也拉一遍；查不到直接说没有，别用 `%关键词%` 扩展搜。
2. 「生成插件」默认生成标准插件；OrDroid 插件是特殊需求，脚本调 `CreateOrDriodPluginDoMethod`（§2.1），不出现 `INSERT INTO dbo.OrDroidPlugin`。调过程前**先插好 `[MOBILETXN:组名]` 的页签行**，否则页面挂不全。
3. 用 `SysPlugIn` 的列插入 `OrDroidPlugin`。
4. OrDroid 插件另取编码（加前缀、改长度）。编码必须和 PC 插件的 `PluginCommand` 一模一样。
5. 命令已存在仍再插一行。
6. 把查询元的 `SOPId`（12 空格）和静态事务的 `SOPId`（空串）抄混。
7. 移动事务 PC 页签插了 `SysMenu`。
8. 调用 `SysPluginSaveData`（表名少一个 I，基板库没有）。
9. 测试库的 `PluginId` 拿到正式库执行。
10. 子页面或 PDA 加一页时又新建一套插件。
