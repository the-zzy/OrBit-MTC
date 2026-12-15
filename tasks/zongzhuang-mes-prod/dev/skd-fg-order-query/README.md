# SKD 成品订单查询（总装 MES 正式库）

- 目标库：`zongzhuang-mes-prod`（172.16.8.31 / OrBitXIZC）
- 插件：`SKD19`，名称「SKD成品订单查询」，`PluginFileName='Plugin Query.dll'`
- 元对象：`SKDOrderQuery`（`SOB1000000TO`，只读查询）
- 取数过程：`dbo.Query_SKDOrderQueryDoMethod`
- 菜单：`SKD查询组` / 用户组 `SKD专线使用扫码出库`（与 SKDQ、PWUQ 等查询报表同组，序号 `06`）

## 口径

- 条件：`CreateTimeFrom` 开始时间、`CreateTimeTo` 结束时间（`SKDOrderInfo.CreateTime`）、
  `Customer` 客户（模糊包含）、`AssemblyType` 组装类型。
- 组装类型：`SO.AssemblyType` 非空取它，否则按 `SOName` 前缀映射 FG/SKD/CKD（空保留为空）。
  传 `空` 只查组装类型为空的订单；不填表示全部。
- 结果：一单一行，仅查 `ProductsCode LIKE '745%'` 的成品订单；列与 TreeView 基本一致：
  订单号、客户、组装类型、尺寸、国家、编制人、成品编码、订单完成状态（末尾附 `SKDOrderInfoId` 供子查询传参）。
- 子部件（子订单）：查询表单子查询配置（`SysMetadataMethod.IsRunSubQuery=1`，
  `SubQuerySQLMethod=Query_SKDOrderSubQueryDoMethod`，`SubQueryParameter=SKDOrderInfoId`），
  选中主查询的 745 成品订单后，从同一张表 `SKDOrderInfo` 取同 `SOName` 下挂的其他子订单
  （排除本条、排除 745 成品订单）。

## 文件

- `proc/Query_SKDOrderQueryDoMethod.sql`
- `config/ReportMetadata.insert.sql.tpl`（插件 + 元对象 + 页签 + 条件 + 按钮 + 文案）
- `config/ReportMenu.insert.sql.tpl`（走 `SysMenuSaveData` 挂菜单）
- `config/gen_config.py`（按目标库实时取号）
- `config/generated/zongzhuang-mes-prod.ReportMetadata.sql`
- `config/generated/zongzhuang-mes-prod.ReportMenu.sql`
- `rollback/rollback.sql`（按主键回滚）

## 本次生成的主键

| 对象 | 主键 |
|---|---|
| SysPlugIn | `SPI10000035M` |
| SysMetadata | `MTD1000002H3` |
| SysMetadataFieldGroup | `MFG1000002ZW` |
| SysMetadataQuery | `SMQ1000001YA` ~ `SMQ1000001YD` |
| SysMetadataMethod | `SMM1000003B9` |
| SysMenu | `SMU10000066J` |
| SysText | `STX10000BA6T` ~ `STX10000BA6W` |
