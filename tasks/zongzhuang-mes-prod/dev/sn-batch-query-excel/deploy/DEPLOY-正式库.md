# 需求3 正式库部署（业务侧 / DBA 一页纸）

> ✅ **2026-12-03 已部署完成**：总装正式库账号权限已放开，下面的四步已由本会话执行并核验通过（详见 `../README.md` 的「正式库」节）。本文件保留作重跑 / 复核参考。

**对象**：SN 批量查询 MES 并自动回填 Excel（静态事务对象 `SnBatchQuery`，插件命令 `SNBQ`）
**目标库**：总装正式 `OrBitXIZC` @ `172.16.8.31`
**为什么原需业务侧执行**：本会话的连接账号 `AIAssistant` 原没有 CREATE PROCEDURE 权限（2026-12-03 实测：`对数据库 'OrBitXIZC' 中的 'CREATE PROCEDURE' 权限不足`），权限已放开。

## 一、执行顺序（必须按顺序，SSMS 里逐个打开执行）

| 顺序 | 文件 | 说明 |
|---|---|---|
| 1 | `../SnBatchQuery_SnStage_MTable.sql` | 建暂存表 `dbo.SnBatchQuery_SnStage`（SN 分批暂存，日志表：不登记元对象、不建序列） |
| 2 | `../SnBatchQueryDoMethod.sql` | 存储过程 `dbo.SnBatchQueryDoMethod`（新增分批模式参数 `@SnBatchRunToken`）+ 值列表 `dbo.SnBatchQuery_SiteList` + 新过程 `dbo.SnBatchQuery_StageSN` |
| 3 | `../sn_batch_query_page.sql` | 页面件：SysParameter → SysPlugIn → MESTxnObject → 参数/网格 → 方法/按钮 → SysText（幂等，可重跑） |
| 4 | `03_object_script.sql` | 把客户端脚本写进 `MESTxnObject.ObjectScript` |

- 顺序不能反：第 2 个脚本开头会校验 `dbo.SnBatchQueryDoMethod` 是否存在，过程没建好直接 `RAISERROR` 返回。
- 第 1、2 个脚本都是幂等的，中途失败修好直接重跑即可，不会产生重复行。
- 第 3 个文件由 `deploy/build_object_script_sql.py` 从 `../ObjectScript.cs` 生成。若改了 `ObjectScript.cs`，先重跑生成脚本再执行本文件。

## 二、成功判据（第 3 步末尾会直接打印）

```sql
SELECT name, type_desc FROM sys.objects
WHERE name IN ('SnBatchQueryDoMethod','SnBatchQuery_SiteList','SnBatchQuery');
-- 期望 3 行

SELECT MESTxnObjectId, MESTxnObjectName, PluginType, MESTxnObjectType
FROM dbo.MESTxnObject WITH(NOLOCK) WHERE MESTxnObjectName = N'SnBatchQuery';
-- 期望 1 行，PluginType='1'，MESTxnObjectType='50'

SELECT LEN(ObjectScript) FROM dbo.MESTxnObject WITH(NOLOCK) WHERE MESTxnObjectName = N'SnBatchQuery';
-- 期望 18224 附近；**若是 27 就是占位注释，说明第 3 步没生效**，客户端会报「字符串的长度不能为零」
```

参数/方法行也要查一遍（逐列查 NULL，NULL 会在客户端打开页面时报错）：

```sql
SELECT p.TxnParameterName, p.DataType, p.ParameterSequence
FROM dbo.MESTxnObjectParameter p WITH(NOLOCK)
WHERE p.MESTxnObjectId = (SELECT MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK)
                          WHERE MESTxnObjectName = N'SnBatchQuery')
ORDER BY p.ParameterSequence;
-- 期望 5 行：SnBatchExcelPath / SnBatchSnList / SnBatchSiteFilter / SnBatchResultList / SnBatchColIndex

SELECT m.MESTxnObjectMethodName, m.SQLDoTxn, m.TxnParameter, m.RefreshGridParameter
FROM dbo.MESTxnObjectMethod m WITH(NOLOCK)
WHERE m.MESTxnObjectId = (SELECT MESTxnObjectId FROM dbo.MESTxnObject WITH(NOLOCK)
                          WHERE MESTxnObjectName = N'SnBatchQuery')
ORDER BY m.MethodSequence;
-- 期望 4 行：SelectExcel / RunQuery(SQLDoTxn=SnBatchQueryDoMethod) / ExportExcel / ClearQuery
```

## 三、站点开关（部署完默认只查深圳）

- `[SN Batch Query Sites]` 默认 `深圳` → 只查本库。
- 正式环境要一次查三地（深圳库里有到越南 `10.254.2.39`、墨西哥 `10.250.9.38` 的链接服务器）：

```sql
UPDATE dbo.SysParameter SET ParameterValue = N'深圳,越南,墨西哥'
WHERE ParameterName = N'[SN Batch Query Sites]';
```

- `[SN Batch Query Batch Size]` 默认 200，范围 1~500（服务端分批用，防止一次拼太多 SN 报 8623）。

## 四、回退

```bash
# 由有 DDL 权限的账号执行
sqlcmd -S 172.16.8.31 -d OrBitXIZC -i ../sn_batch_query_page.rollback.sql
```

回退脚本只删本功能新增的行并删两个过程，不动其他对象。

## 五、菜单挂载（**只能在客户端做，脚本造不出来**）

`SysMenu.AccessList` 是 varbinary 加密签名（既有行每条哈希都不同），脚本无法生成，**必须业务侧在客户端手工挂**：

1. 客户端「事务插件 / 插件管理」里找到 `SNBQ`（插件名「SN批量查询MES并回填Excel」）；
2. 挂到合适的业务菜单组（参考同类静态事务插件所在的组：`A.ASSY`、`L4.ASSY(TV)`、`70.售后查询组`、`I.Tools`）；
3. 分配可见权限；
4. **重新登入客户端**（页面件与脚本改完都要重新登入才生效）。

未挂菜单前，客户端只能从「事务插件」通用列表里打开（动态入口），页面功能本身正常。

## 六、验收步骤

1. 客户端重新登入 → 打开「SN批量查询MES并回填Excel」；
2. 点「选择Excel」，选 `sample/sample_sn_100.xlsx`（100 条 SN，表头 `SN`）→ 自动触发查询；
3. 网格应显示 **100 行 × 24 列**（10 固定列 + 14 个采集项列：COF板/RFID/T-con板/WIFI板/快安卡/电源板/电源适配器/机身SN核对/解码板/左底座/遥控器/螺丝包/附件包/右底座）；
4. 点「导出回填Excel」→ 同目录生成 `sample_sn_100_回填.xlsx`；
5. 打开回填文件，确认纯数字的采集值（快安卡 `2010142773000001`、订单号 `2010142773`）**显示为文本、不是 2.01E+15**；
6. 未命中的行最后一列标「未查到」。

⚠️ 已知限制：客户端传参有长度上限，**一次超过约 200 条 SN 会在客户端参数层被截断**（实测 400 条只回 236 行）。大批量需分批查，或由服务端直连过程。

## 七、需要现场确认的三件事

1. 客户端机器是否装了 Excel、是否有 COM 权限（回填用 `Microsoft.Office.Interop.Excel`）；
2. Excel 里的 SN 是**整机批号**还是**板 SN**（两条匹配通道都留了，实证现场给的是板 SN）；
3. 越南旧机型是否另有「解码板」单独采集项要一起匹配。
