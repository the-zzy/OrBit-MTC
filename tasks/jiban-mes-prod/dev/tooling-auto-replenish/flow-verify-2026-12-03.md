# 全链路跑通验证（2026-12-03）

> 脚本：`tools/simulate_import.py`（模拟 MES 客户端的「导入 Excel」动作，也是客户端脚本的契约）
> 库：基板 MES 正式 `jiban-mes-prod`

## 一、已上线的库内对象

| 对象 | 状态 | 备注 |
|---|---|---|
| `dbo.DIPPlan` 表 | ✅ 已建 | 序列 `DIPPlan_PK` 已有；`SysObject` 元对象登记**未做**（纯程序内部表，无界面维护） |
| `dbo.ToolingPlanImportDoMethod` | ✅ 已上线 | 导入：XML → `DIPPlan`，按 `BatchNo` 幂等覆盖 |
| `dbo.ToolingPrepCheckDoMethod` | ✅ 已上线 | 核对：单结果集，`RowType` = `SUM`/`DETAIL`/`MISS` |
| `dbo.ToolingToolType_ViewList` | ✅ 已上线 | 工装类型下拉，取值范围跟随 `ToolManage` 在用类型 |
| `ToolGroupItem.NeedQty` 列 + 三个存储过程 + 元数据字段 | ✅ 已上线 | 组合内每种工装的数量（存量全 1） |

## 二、跑通记录

```
批次号(制表日期): 2026-11-09
展开后的(日期×工单)行数: 1578
日期范围: 2026-11-09 ~ 2026-12-18  共 36 天
导入结果: ServerMessage:导入完成，共读取 1578 行，有效 1578 行，落库 1578 行（批次 2026-11-09）
DIPPlan 落库: 1578 行 / 18 条线体 / 329 个品号 / 2026-11-09~2026-12-18
```

核对 `2026-11-10`：**汇总 8 行 / 明细 73 行 / 未挂组合 6 行**。

### 核对结果（口径修正后 —— 汇总按工具类型跨组合合并）

| 工具类型 | 涉及品号 | 需求套数 | 可用 | 缺口 | 判定 |
|---|---:|---:|---:|---:|---|
| 套模 | 23 | 25 | 29358 | — | 满足 |
| 测试工装 | 21 | 23 | 678 | — | 满足 |
| **高压工装** | 15 | **17** | **7** | **+10** | **不满足** |
| 手压工装 | 8 | 8 | 787 | — | 满足 |

明细 73 行、未挂组合 6 行。**高压工装缺 10 套 —— 真实缺料信号**（现有可用仅 7 套，见 [tool-type-list.md](tool-type-list.md)）。

## 三、跑通过程中踩到并已修的坑

| # | 坑 | 现象 | 修法 |
|---|---|---|---|
| 1 | `DELETE` 目标表带 `NOLOCK` | `INSERT、UPDATE、DELETE 或 MERGE 语句的目标表不允许使用 NOLOCK 和 READUNCOMMITTED 锁提示` | 去掉 `WITH(NOLOCK)` |
| 2 | `CAST(@XMlData AS XML)` | `XML parsing: unable to switch the encoding`（XML 带 `encoding="utf-8"` 声明时） | 改成隐式赋值 `SET @x = REPLACE(@XMlData, N'<?xml ...?>', N'')`，与参照对象 `ImportSMTToolDoMethod` 写法一致 |
| 3 | pymssql 默认开显式事务 | `3930: The current transaction cannot be committed...` | 模拟脚本改 `autocommit=True`（**MES 客户端本身无显式事务，不受影响**） |
| 4 | 汇总行按「类型×组合」拆开 | 同一类型的需求被拆成多行，每行都拿全类型可用数去比 → 低估需求 | 汇总改为**按工具类型跨组合合并**后再比；组合维度放到 `DETAIL` 行 |

## 四、客户端 XML 契约（`ObjectScript.cs` 必须照这个来）

```xml
<?xml version="1.0" encoding="utf-8"?>
<NewDataSet>
  <Table1>
    <PlanDate>2026-11-09</PlanDate>          <!-- Excel Z 列起的日期序列号转日期 -->
    <WorkcenterName>D01</WorkcenterName>     <!-- Excel F 列线别 -->
    <MOName>1011231651</MOName>              <!-- Excel G 列工单号 -->
    <ProductName>515CT950AM08</ProductName>  <!-- Excel E 列品号 -->
    <ModelName>32C0</ModelName>              <!-- Excel J 列机型 -->
    <PlanQty>8000</PlanQty>                  <!-- 该日期列的单元格值 -->
  </Table1>
  ...
</NewDataSet>
```

- 客户端用 `DataSet.GetXml()` 生成，元素名就是 DataTable 的列名 → **DataTable 的列名必须与上面完全一致**
- 客户端拼 SQL 时 XML 里的单引号要转义成 `''`（参照对象 `importData()` 就是字符串拼接）
- 参考样本：`tools/plan-import-sample.xml`（315 KB，1578 行）

## 五、还没做的

1. **静态事务页**（`ToolingPrepCheck`）：参数行 / 方法行 / `SysText` / `ObjectScript.cs` —— 未写
2. **`DIPPlan` 的 `SysObject` 登记** —— 未做
3. **96 个未匹配品号的组合挂载** —— 未做（71 个 TCONLESS 背光板 + 17 个转接板/内存条/高压板 + 6 个 monitor 主板 + 1 个老化线工装板 + 1 个脏数据，疑似不属于 DIP 工装范围，待工艺确认）
4. **规则待复核**：`主板组件B/C/D` 的类别字母 → 分体板/一体板的对应关系是按描述推断的，需工艺确认（清单见 `tools/tool-group-assignment.csv`）
5. `Product` 界面挂组合（改动 2）—— 未做
