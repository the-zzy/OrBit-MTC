# 查询元对象脚手架工具

脚本：`scripts/query_metadata_tool.py`（仓库级工具，任何库都能用）

## 为什么

查询元对象那套脚手架是固定的：5 张表 + `SysText` 翻译 + 传参开关 + 主键取号。
手写 SQL 每次都漏三样：

1. `SysText` 里插件那一行要按 **PluginId** 建（客户端「插件多语言翻译」区只认这一行，漏了整片空白），字段组按组名、查询条件按 `FieldName`；
2. `SysMetadataMethod.IsAcceptMainViewAsParameter` 必须是 **1**，否则查询条件不传给取数过程；
3. 主键号不能硬编码 —— 序列落后于表里现网主键，写死会撞号。

工具把这些不变的部分固化在代码里，每次只填「变的部分」。

## 三个动作

```bash
# 1) 只读库，生成幂等 SQL 文件（不改库）。正式库发布用这个文件走 publish_sql
.venv/Scripts/python.exe -I -X utf8 scripts/query_metadata_tool.py plan  --source jiban-mes-prod --spec <spec.json> --out var/xxx.sql

# 2) 现网自检：翻译行、传参开关、MainViewParameter 与过程入参是否对齐
.venv/Scripts/python.exe -I -X utf8 scripts/query_metadata_tool.py check --source jiban-mes-prod --spec <spec.json>

# 3) 直接执行（--dry-run 走事务回滚）
.venv/Scripts/python.exe -I -X utf8 scripts/query_metadata_tool.py apply --source jiban-mes-prod --spec <spec.json> --dry-run
```

`plan` / `check` 只读；`apply` 会写库 —— 正式库按项目规矩走发布入口，别直接 apply。

## spec 格式

见 `tasks/jiban-mes-prod/dev/solder-device-gateway-api/config/query-meta.json`（真实样例）。

```json
{
  "env": "jiban-mes-prod",
  "metadata_name": "SolderPasteDetailQuery",
  "metadata_desc": "锡膏流转明细",
  "object_id": "SOB10000016G",
  "plugin_command": "AYSD",
  "plugin_desc": "SolderPasteDetailQuery",
  "plugin_name": { "zh": "锡膏流转明细", "en": "Solder Paste Detail" },
  "field_group": { "name": "SolderPasteDetail Default Group", "zh": "锡膏流转明细", "en": "Solder Paste Detail", "sequence": "01", "height": 320, "columns": 1 },
  "conditions": [
    { "field": "AccessoryBarcodeScan", "type": "C", "sequence": "01", "zh": "辅料条码", "en": "Accessory Barcode" },
    { "field": "WorkcenterName", "type": "C", "sequence": "03", "value_list": "WorkcenterSMT_ViewList", "zh": "线体", "en": "Workcenter" }
  ],
  "method": { "name": "Refresh", "do_method": "SolderPasteDetailQueryDoMethod", "sequence": "01", "auto_run": true, "preview": true, "show_row_index": true }
}
```

- `conditions[].field` 必须和取数过程的**业务入参名**一致（`MainViewParameter` 就是按这个顺序拼出来的）。
- `conditions[].type`：`C` 字符 / `D` 日期 / `I` 整数 / `N` 数字。
- `value_list` 有值就写进 `SysMetadataQuery.ValueList` 并把 `IsValueListUsage` 置 1。

## 工具固化的不变部分

| 事项 | 工具的做法 |
|---|---|
| 主键取号 | 读 `SysObject.ObjectPKHeader` 拿主键头，按现网尾号反解出 36 进制序号，取没被占用的下一个；不用硬编码 |
| 幂等 | 全部按名字判断存在与否（`MetadataName` / `FieldGroupName` / `FieldName` / `SQLDoMethod` / `PluginCommand`） |
| 插件翻译行 | `SysText.TextModule = PluginId`（`TextOwner='[Public Text]'`，Text1 英文、Text2 简中、Text3 繁中） |
| 字段组翻译行 | `SysText.TextModule = FieldGroupName` |
| 查询条件翻译行 | `SysText.TextModule = FieldName` |
| 传参 | `MainViewParameter` = 条件清单逗号拼接；`IsAcceptMainViewAsParameter = 1` |
| 只读标志 | `SysMetadata.IsFullReadOnly = 1`、`IsTreeViewStyle = 1`、`TreeWidth = 120`、`TreeColumnCount = 1` |
| 插件类型 | `PluginType='1'`、`PluginFileName='Plugin Query.dll'` |

## 本次用它复现的问题

对 `jiban-mes-prod` 跑 `check`（AYSD / SolderPasteDetailQuery）得到：

```
- 插件没有翻译行：SysText.TextModule = PluginId（SPI10000APSW）
- 字段组没有翻译行：SysText.TextModule = SolderPasteDetail Default Group
- 查询条件没有翻译行：WorkcenterName
- IsAcceptMainViewAsParameter = 0，查询条件不会传给取数过程
· IsFullReadOnly = 0（参照对象是 1）
```

和客户端截图上的四个现象一一对应（插件无中英文 / 字段组不翻译 / 查询不会传参 / 查询无数据）。
「查询无数据」还差一环：取数过程里的「生产服务器请转报表服务器」守卫在 MTCS036 上直接 `RETURN -1`，
补丁见 `tasks/jiban-mes-prod/dev/solder-device-gateway-api/deploy/SolderPasteDetailQueryDoMethod.fix-2026-12-14.sql`。

## 待确认 / 未完成

- [ ] 生成的 SQL 还没跑 `scripts/validate_sql_parse.ps1` 语法验证（上一轮被中断）。
- [ ] `apply` 路径没在测试库验证过。
- [ ] 取数过程守卫的 A/B 两种改法没上库，客户端效果未验证。
- [ ] 工具暂不支持：多页签（一个元对象多个字段组）、`SysMetadataField`（标准元的字段表）、菜单挂载。这三块还是要手写。
