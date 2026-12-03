# 老化柜负载维保统计（ACLWB）正式环境发布包

对象：查询元对象 `AgingCabinetLoadMaintStats`（插件命令 `ACLWB`，插件 `Plugin Query.dll`）
目标库：基板 MES 正式 `OrBitXIZC` @ `172.16.9.111`
交付形态：查询元对象（报表）+ 存储过程 + 日志表

## 一、正式库现状（2026-12-03 查证）

| 项 | 现状 |
|---|---|
| 插件 `SysPlugIn` | ✅ 在（`SPI100000345`，PluginCommand=`ACLWB`，PluginType=`1`，MetadataId=`MTD1000002EY`），2026-11-02 建 |
| 元对象 `SysMetadata` | ✅ 在（`MTD1000002EY`，IsTreeViewStyle=1，ObjectId=`SOB1000002QG`，TreeWidth=120） |
| 页签 `SysMetadataFieldGroup` | ✅ 在（`MFG1000002X7`，`AgingCabinetLoadMaintStats Default Group`，Height=300） |
| 查询条件 `SysMetadataQuery` | ✅ 4 条：AssetNum(C)/LoadCode(C)/DateFrom(D)/DateTo(D) |
| 按钮 `SysMetadataMethod` | ✅ 2 条：MaintSummary(05)/MaintDetail(10)，都跑 `Query_AgingCabinetLoadMaintStatsDoMethod` |
| 表 `AgingCabinetLoadMaintLog` | ✅ 在（8 列，BIGINT IDENTITY 主键，列注释齐全） |
| 过程 | ✅ 在，但正式库里是 `CREATE PROCEDURE` 写法 → **重复发布会报「对象已存在」** |
| **菜单 `SysMenu`** | ❌ **0 行 —— 插件没有任何菜单入口**，客户端只能从插件通用列表打开 |
| 文案 `SysText` | ✅ 本功能 6 条在（LoadCode / AgingCabinetLoadMaintStats / MaintSummary / MaintDetail / SPI100000345 / ReplaceCount） |

结论：**数据库侧对象已齐，缺的是「可重跑的发布脚本」和「菜单入口」**。本包把现状固化成幂等脚本，补菜单的做法在下面第四节。

## 二、交付物

| 文件 | 内容 | 幂等 |
|---|---|---|
| `AgingCabinetLoadMaintLog_MTable.sql` | 维保流水表（日志表分支：IDENTITY 主键、不建序列、不登记元对象）+ 8 列注释 + 索引 `IX_AgingCabinetLoadMaintLog_AssetDetailId_CreateDate` | ✅ 表不存在则建，已存在按列补，注释缺哪补哪 |
| `proc/Query_AgingCabinetLoadMaintStatsDoMethod.sql` | 取数过程，**空壳 + ALTER**，可重跑（正式库现版是 `CREATE PROCEDURE`，不可重跑） | ✅ |
| `config/AgingCabinetLoadMaintStats.insert.sql.tpl` | 元对象配置：插件 → 元对象 → 页签 → 4 个查询条件 → 2 个按钮，按**名字**判断存在与否 | ✅ 重跑不产生重复行 |
| `config/AgingCabinetLoadMaintStats.text.sql.tpl` | SysText 文案（用 `dbo.SysTextSaveModuleValue`，内部 upsert） | ✅ |
| `config/menu.sql.tpl` | 菜单挂载（`SysMenu` 行），目标菜单组与顺序由业务确认 | ✅ |
| `config/gen_config.py` | 按目标库实时算 ID（占位符 `{{SPI_ID}}` `{{MTD_ID}}` `{{MFG_ID}}` `{{SMQ_ID1..4}}` `{{SMM_ID1..2}}` `{{SMU_ID}}`） | — |
| `deploy.ps1` | **一键发布**：实时算 ID → 表 → 过程 → 元对象 → 文案 → 菜单，每步走 `scripts/proc_sql.ps1`（支持 `-DryRun` 全部回滚、`-SkipMenu` 跳过菜单） | ✅ |
| `var/aclwb_export.sql` | 正式库现状导出的幂等 INSERT 草案（**含引号 bug，勿直接执行**，以本包模板为准） | — |

> ID **必须按目标库实时算**：正式库与测试库计数器不同，硬编码会撞到别人的对象（例如 `MBO10000018X` 在正式库 = 老化柜负载维保）。
> `gen_config.py` 复用 `tasks/jiban-mes-prod/dev/smt-kitting-release-gate/config/gen_config.py`（同一套取号规则，复制一份到本目录即可自包含）。

## 三、发布步骤（正式库）

```bash
# 1) 生成按正式库算好的 ID（模板 → generated）
.venv/Scripts/python.exe -I tasks/jiban-mes-prod/dev/aging-cabinet-load-maint-stats/config/gen_config.py \
  jiban-mes-prod \
  tasks/jiban-mes-prod/dev/aging-cabinet-load-maint-stats/config/AgingCabinetLoadMaintStats.insert.sql.tpl \
  tasks/jiban-mes-prod/dev/aging-cabinet-load-maint-stats/config/generated/jiban-mes-prod.metadata.sql \
  tasks/jiban-mes-prod/dev/aging-cabinet-load-maint-stats/config/AgingCabinetLoadMaintStats.text.sql.tpl \
  tasks/jiban-mes-prod/dev/aging-cabinet-load-maint-stats/config/generated/jiban-mes-prod.text.sql \
  tasks/jiban-mes-prod/dev/aging-cabinet-load-maint-stats/config/menu.sql.tpl \
  tasks/jiban-mes-prod/dev/aging-cabinet-load-maint-stats/config/generated/jiban-mes-prod.menu.sql

# 2) 表
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env jiban-mes-prod -Action put \
  -File tasks/jiban-mes-prod/dev/aging-cabinet-load-maint-stats/AgingCabinetLoadMaintLog_MTable.sql -DryRun     # 先空跑
# 3) 过程（必须在元对象之前：按钮要挂过程）
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env jiban-mes-prod -Action put \
  -File tasks/jiban-mes-prod/dev/aging-cabinet-load-maint-stats/proc/Query_AgingCabinetLoadMaintStatsDoMethod.sql -DryRun
# 4) 元对象 + 文案 + 菜单
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env jiban-mes-prod -Action put \
  -File tasks/jiban-mes-prod/dev/aging-cabinet-load-maint-stats/config/generated/jiban-mes-prod.metadata.sql -DryRun
```

顺序：**表 → 过程 → 元对象 → 文案 → 菜单**。每步先 `-DryRun`（回滚验证），再实跑。

## 四、菜单入口（脚本只能建行，权限要在客户端补）

`SysMenu.AccessList` 是 varbinary 加密签名（既有行每条哈希都不同），**脚本造不出权限**，必须客户端补。

1. 选目标菜单组（基板常见：`B.Inquiry` 通用查询、`J.WareHouse` 基板仓库、`01.SMT`）：
   ```sql
   SELECT TOP 50 MenuGroupId, MenuGroupName FROM dbo.SysMenuGroup WITH(NOLOCK) ORDER BY MenuGroupName;
   ```
2. 用 `config/menu.sql.tpl`（占位符 `{{SMU_ID}}` + 目标 `MenuGroupId` + `MenuSequence`）插入 `SysMenu` 行（`PlugInId` = `ACLWB` 插件的 `PluginId`）；
3. **客户端重新登入**后到「插件管理」给该菜单项分配可见权限（生成 AccessList），再登入。

## 五、成功判据

```sql
SELECT PluginCommand, PluginName, MetadataId FROM dbo.SysPlugIn WITH(NOLOCK) WHERE PluginCommand = N'ACLWB';
SELECT MetadataName, ObjectId FROM dbo.SysMetadata WITH(NOLOCK) WHERE MetadataName = N'AgingCabinetLoadMaintStats';
SELECT FieldGroupName FROM dbo.SysMetadataFieldGroup WITH(NOLOCK) WHERE MetadataId = (SELECT MetadataId FROM dbo.SysMetadata WITH(NOLOCK) WHERE MetadataName=N'AgingCabinetLoadMaintStats');
SELECT FieldName, DataType FROM dbo.SysMetadataQuery WITH(NOLOCK) WHERE MetadataFieldGroupId = (SELECT MetadataFieldGroupId FROM dbo.SysMetadataFieldGroup WITH(NOLOCK) WHERE FieldGroupName=N'AgingCabinetLoadMaintStats Default Group');
SELECT MethodName, SQLDoMethod FROM dbo.SysMetadataMethod WITH(NOLOCK) WHERE MetadataFieldGroupId = (...);
SELECT COUNT(*) FROM dbo.SysMenu WITH(NOLOCK) WHERE PlugInId = (SELECT PluginId FROM dbo.SysPlugIn WITH(NOLOCK) WHERE PluginCommand=N'ACLWB');
```
最后一条应 ≥ 1。

## 六、口径（已核实，未改动）

- **数据源**：`AgingCabinetLoadMaintLog`（维保流水）JOIN `AssetDetail`（`TypeName='老化柜'`）；明细再 LEFT JOIN `AgingCabinetLoad`（取 LoadSeq）与 `PersonInfo`（取 PersonName）。
- **汇总查询**（`@I_Sender='MaintSummary'` 或空）：按设备资产条码 + 资产描述分组，统计 `维修 / 报废 / 更换` 三种 OpType 的次数 → `RepairCount / ScrapCount / ReplaceCount`。
- **明细查询**（`@I_Sender='MaintDetail'`）：逐条流水，输出资产条码、描述、负载编码、序号、操作类型、报废原因、操作员、检验员名称、操作时间。
- **时间范围**：默认近 3 个月（`@DateTo` = 明天 00:00，`@DateFrom` = 往前 3 个月），条件为 `CreateDate >= @DateFrom AND < @DateTo`。
- **过滤**：`@AssetNum`、`@LoadCode` 空值表示不过滤；两个条件都是「空则不过滤」写法。
- **按钮区分**：靠 `@I_Sender`（`MaintSummary` / `MaintDetail`）在过程内分支。

## 七、已知问题与待确认

1. ~~网格列文案与语义不符~~ → **已处理（2026-12-03，业务决定：换列名，不动公共翻译）**：
   | 原列名 | 原公共表头 | 新列名 | 新表头 |
   |---|---|---|---|
   | `ScrapCount` | 空 | `MaintScrapCount` | 报废次数 |
   | `ReplaceCount` | 替代料 | `MaintReplaceCount` | 更换次数 |
   | `OpType` | 出/入 | `MaintOpType` | 操作类型（维修/报废/更换） |
   | `OpTime` | 空 | `MaintOpTime` | 操作时间 |

   - 过程里的 SELECT 别名已改（汇总 2 列 + 明细 2 列），网格列由结果集决定 → 换名后网格表头自动跟着变；
   - 新增 4 条**本功能自己的** SysText（`MaintScrapCount` / `MaintReplaceCount` / `MaintOpType` / `MaintOpTime`）；
   - 全库公共翻译 `ScrapCount` / `ReplaceCount` / `OpType` **原样不动**（别的对象还在用）。
   - 仍然沿用公共翻译且语义大致对得上的：`AssetNum`(设备资产条码) / `LoadCode`(本功能自备) / `DateFrom` / `DateTo` / `Descriptionx`(资产描述) / `RepairCount`(当前维修次数) / `ScrapReason`(不良原因) / `Operator`(操作员) / `PersonName`(**检验员名称**，本功能是操作员姓名，公共翻译措辞略怪，属公共翻译不动)。
2. **菜单未挂**：正式库 `SysMenu` 0 行，客户端菜单树里没有入口；按第四节处理。
3. **依赖表不属于本功能**：`AssetDetail` / `AgingCabinetLoad` / `PersonInfo` 由老化柜功能提供，本包不重建；目标库若没有这三个表，报表会报错。
4. **正式库账号权限**：基板正式库当前账号有 ALTER 权限（可直改），但**发布前建议先 `-DryRun`**；若目标库账号无 DDL 权限，需 sa 执行。
5. 汇总网格一次列出 12 个结果列（含明细列），客户端网格列由结果集决定 —— 若业务只想要汇总那 5 列，需在元对象层做列定义调整（当前查询元以结果集为准）。
6. `IsFullReadOnly=0`（正式库现状）。查询元按惯例应为 1，但**现状如此且功能在用**，本包保持与现状一致，未擅自改。

## 八、一键发布（推荐用法）

```bash
# 1) 空跑：算 ID + 五个脚本全部事务回滚，只验证能不能过
powershell -NoProfile -ExecutionPolicy Bypass -File tasks/jiban-mes-prod/dev/aging-cabinet-load-maint-stats/deploy.ps1 -Env jiban-mes-prod -DryRun

# 2) 实跑（先把 config/menu.sql.tpl 里的 @MenuGroupId / @MenuSequence 填上，或加 -SkipMenu 先不挂菜单）
powershell -NoProfile -ExecutionPolicy Bypass -File tasks/jiban-mes-prod/dev/aging-cabinet-load-maint-stats/deploy.ps1 -Env jiban-mes-prod
```

`deploy.ps1` 做的事：调 `config/gen_config.py` 按**目标库实时算 ID** → 生成 `config/generated/{env}.metadata.sql` 与 `{env}.menu.sql` → 依次执行 表 → 过程 → 元对象 → 文案 → 菜单，每步用 `scripts/proc_sql.ps1 -Action put`（单步失败即停）。最后打印回读判据 SQL。

### 已在测试库验证（2026-12-03，`jiban-mes-test`）

| 检查 | 结果 |
|---|---|
| `-DryRun` 五步 | ✅ 全部 `dry-run: rolled back` |
| 实跑五步 | ✅ 全部 `committed` |
| 回读：插件 `ACLWB` | ✅ 在 |
| 回读：元对象 `AgingCabinetLoadMaintStats` | ✅ 在（ObjectId `SOB1000002QF`，目标库已有的公共查询对象） |
| 回读：页签 | ✅ `AgingCabinetLoadMaintStats Default Group`，Height=300 |
| 回读：查询条件 | ✅ AssetNum(C) / LoadCode(C) / DateFrom(D) / DateTo(D) |
| 回读：按钮 | ✅ MaintSummary(05) / MaintDetail(10)，都挂 `Query_AgingCabinetLoadMaintStatsDoMethod` |
| 表 + 过程 | ✅ `AgingCabinetLoadMaintLog`(USER_TABLE) + `Query_AgingCabinetLoadMaintStatsDoMethod`(PROC) |
| 菜单行数 | 0 —— 模板里 `@MenuGroupId` 未填，按设计只打印提示不插入 |

测试库实时算出的 ID（供对照，正式库不同）：`MTD1000002EZ` / `MFG1000002X8` / `SMQ1000001Z6~Z9` / `SMM100000375,376` / `SPI10000034B` / `SMU1000005F2`。

**正式库尚未执行**（等菜单组确认，或先 `-SkipMenu` 建对象、菜单后补）。

## 九、发布方式：不挂菜单，只发布到插件（业务决定）

**默认行为就是「不挂菜单」**：`deploy.ps1` 不加参数时**不插 `SysMenu` 行**，客户端从「插件」列表（插件通用入口）打开该功能。

```bash
# 默认：不挂菜单，只发布插件 + 元对象 + 过程 + 表 + 文案
powershell -NoProfile -ExecutionPolicy Bypass -File tasks/jiban-mes-prod/dev/aging-cabinet-load-maint-stats/deploy.ps1 -Env jiban-mes-prod

# 若将来要挂菜单：填好 config/menu.sql.tpl 的 @MenuGroupId / @MenuSequence，再加 -WithMenu
powershell -NoProfile -ExecutionPolicy Bypass -File tasks/jiban-mes-prod/dev/aging-cabinet-load-maint-stats/deploy.ps1 -Env jiban-mes-prod -WithMenu
```

`config/menu.sql.tpl` 保留在包里备用；不执行它就不会有 `SysMenu` 行。

## 十、踩过的坑

1. **`dbo.SysTextSaveModuleValue` 在同一批次里连续调用会取号撞主键**：
   ```
   违反 PRIMARY KEY 约束 "PK_SysText"。在对象 "dbo.SysText" 上重复键值 (STX10000D9BN)。
   ```
   该过程自己取号，同一事务内连续调多次会算出同一个 ID → 整批回滚。
   **对策**：文案改成直接 `INSERT dbo.SysText` + `{{STX_IDn}}` 占位符由 `gen_config.py` 实时算号（`SysText` 是 4 位 base36 计数器，`STX + 10000 + 4 位`）。
2. **UNION ALL 跨表会报排序规则冲突**（`Latin1_General_CI_AS_KS_WS` vs `Chinese_PRC_CI_AS`）：回读判据里如果 UNION 了 `sys.objects` 的列和业务表的中文列，要么分开查，要么统一加 `COLLATE`。
3. **`deploy.ps1` 的仓库根路径**：`$here` 要从 `$PSScriptRoot` 起算，上溯 4 级才是仓库根（`tasks/{库}/{类别}/{功能}` 结构固定深度）。
4. **`PowerShell` 没有 `[short]` 类型加速器**：脚本里写 `[short]` 会报「找不到类型 [short]」。
