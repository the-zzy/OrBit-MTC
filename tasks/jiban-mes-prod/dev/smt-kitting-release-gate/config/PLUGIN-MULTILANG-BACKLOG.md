# 插件多语言翻译欠账清单（2026-12-03 扫描）

扫描口径：`SysPlugIn` 里 `CreateDate >= 2026-11-01` 的插件，左连 `SysText`
`TextOwner='[Public Text]' AND TextModule = SysPlugIn.PluginName`，看 `Text1/Text2/Text3` 是否齐。

## 已修（本轮）

| 库 | 命令 | PluginName | 状态 |
|---|---|---|---|
| zongzhuang-mes-prod | SNBQ | SN批量查询MES并回填Excel | ✅ 已补 `STX10000BA5S` |
| zongzhuang-mes-test | SNBQ | SN批量查询MES并回填Excel | ✅ 已补 |
| jiban-mes-prod | SMTK | （新）SMT套料核对 | ✅ 已补 `STX10000D9O5` |
| jiban-mes-test | SMTK | （新）SMT套料核对 | ✅ 已补 |

修复脚本（幂等，可重跑）：
- `tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/deploy/fix_plugin_multilang.sql`
- `tasks/jiban-mes-prod/dev/smt-kitting-release-gate/config/fix_plugin_multilang.sql`

同时把这条 EXEC 折进了各自的发布模板（`sn_batch_query_page.sql` Step 6、`Plugin.insert.sql.tpl` F 段），
以后重跑部署不会再掉。

## 仍缺（历史欠账，本轮未动）

| 库 | 命令 | PluginName | 备注 |
|---|---|---|---|
| jiban-mes-prod | ACLWB | 老化柜负载维保统计 | 2026-11-02 |
| jiban-mes-prod | DPBS | AB面采集绑定(捷豹) | 2026-11-05 |
| jiban-mes-prod | SRMP | SMT料盘合盘 | 2026-11-11 |
| jiban-mes-prod | SRMQ | SMT料盘合盘查询 | 只有 Text1，Text2/Text3 空 |
| jiban-mes-prod | SRMR | SMT料盘补印与撤销 | 2026-11-13 |
| jiban-mes-prod | STSQ | C料库存更新查询 | 2026-11-18 |
| jiban-mes-test | SRMP / SRMQ / SRMR | 同上三个 | 测试库 |
| zongzhuang-mes-prod | TPDD | 温湿度数据查询 | 2026-11-03 |
| zongzhuang-mes-prod | TVHE | 线体小时效率 | 2026-11-06 |
| zongzhuang-mes-prod | ZC10 | ZC出货计划导入BJOI | 2026-11-13 |
| zongzhuang-mes-prod | FGBXS | 小资产按柜扫码发货 | 2026-11-17 |
| zongzhuang-mes-prod | BJJH | 小资产已装箱计划调量 | 2026-11-17 |
| zongzhuang-mes-prod | MXSP | 墨西哥备品工单 | 2026-11-25 |
| zongzhuang-mes-test | BJJH / MXSP | 同上两个 | 测试库 |

## 补法

跟已修的两条一样，一行：

```sql
EXEC dbo.SysTextSaveModuleValue
     @TextModule = N'<插件中文名，原样抄 SysPlugIn.PluginName>',
     @Text1 = N'<English Name>',
     @Text2 = N'<简体中文>',
     @Text3 = N'<繁体中文>';
```

英文名和繁体中文需要业务确认用词，本轮没自己编。要补的话先按上表把插件中文名对齐，再定英文/繁体文案。
