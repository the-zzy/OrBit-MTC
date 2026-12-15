# SN批量查询MES并自动回填Excel表格工具 · 变更说明

| 项 | 内容 |
|---|---|
| 申请主题 | SN批量查询MES并自动回填Excel表格工具 |
| 申请类型 | 数据报表 |
| 系统名称 | MES系统（深圳） |
| 目标库 | 总装 MES 正式库 `OrBitXIZC` @ `172.16.8.31`（跨链接服务器查越南、墨西哥） |
| 上线日期 | 2026-12-03 首次上线；2026-12-04 跨库优化与修复；2026-12-14 验收收口 |

## 一、需求

原方式需分别登录深圳、越南、墨西哥三地 MES，人工逐条复制 SN 查询再把订单号、订单数量、生产线体、生产时间等信息粘贴回 Excel，耗时且易错行。本次在 MES 客户端新增 PC 端工具，Excel 批量读 SN、一次查三地、结果自动回填原 Excel。

## 二、变更内容

**新增功能入口**：PC 端静态事务对象 `SnBatchQuery`（插件命令 `SNBQ`，插件名「SN批量查询MES并回填Excel」），挂在菜单组 `B.Inquiry`（TV 品质查询）下。

**操作流程**：
1. 选择 Excel（支持 `.xlsx`/`.xls`，识别 SN 列，不覆盖原文件）→
2. 勾选查询站点（深圳TV / 墨西哥TV / 越南TV）→ 批量查询（每 50 条一批，服务端分批查询，框选站点未勾不查）→
3. 网格展示全部结果（固定列 + 每个采集项一列）→
4. 导出回填 Excel：自选导出字段与保存路径，原文件右侧追加列另存 `xxx_回填.xlsx`，文本列按文本写入，避免长数字变科学计数。

**查询口径**：支持整机批号（`Lot.LotSN`）与采集项 SN（`DataChainAssembly.CollectSN`）两条匹配通道，同一 SN 首发即止只锁一个批号；结果字段：订单号 `MO.SOName`、订单数量 `OrderFieldSetting.Quantity`、工单号、产品名称、批号、生产线体、生产时间等，另按采集项展开动态列；未查到/查询失败均有明确状态标注，单个站点异常不影响其它站点。

**性能与安全**：全部为只读查询，不写业务表；P0 大表仅走索引等值/前缀查询，排序去重在临时表完成；站点失败写 `SqlProcedureIssueLog`。

## 三、涉及对象（总装正式库）

| 类型 | 对象 | 说明 |
|---|---|---|
| 表 | `dbo.SnBatchQuery_SnStage` | 新增，SN 分批暂存（查完自动清空） |
| 存储过程 | `dbo.SnBatchQueryDoMethod`、`dbo.SnBatchQuery_SiteList`、`dbo.SnBatchQuery_StageSN` | 新增，批量查询主过程 / 站点列表 / 分批暂存 |
| 存储过程（远端） | 越南 `OrBitXIZC.dbo.SnBatchQuery_Remote`、墨西哥 `TV.dbo.SnBatchQuery_Remote` | 新增，跨库查询下推到远端执行 |
| 页面件 | `MESTxnObject` `SnBatchQuery`（`MTO1000001B4`）、插件 `SNBQ`（`SPI10000035L`） | 新增页面参数、方法、按钮 |
| 菜单 | `SysMenu` `SMU10000066H`（`B.Inquiry` / TV 品质查询，序号 22） | 新增 |
| 参数/翻译 | `[SN Batch Query Sites]`=`深圳,越南,墨西哥`、`[SN Batch Query Batch Size]`=200、`[MESTXN:SnBatchQuery][N]`、SysText 中英文翻译 | 新增 |
| 客户端脚本 | `MESTxnObject.ObjectScript` | 选 Excel / 读 SN / 分批查询 / 导出回填 |

不改动任何既有业务表、既有存储过程及既有翻译。

## 四、上线与验证

- 2026-12-03 总装正式库四步部署完成（暂存表 → 存储过程 → 页面件 → ObjectScript）。
- 2026-12-04 跨库优化（远端过程 + `OPENQUERY`，避免跨库窗口函数拉全量）、墨西哥/越南整机批号通道修复、客户端导出选路径与结果汇总上线。
- 三地回归（总装正式库）：300 条 SN 三站全勾分 6 批 **300/300 命中**（深圳/墨西哥/越南各 100），客户端耗时约 10 秒；单站、三站、不存在 SN、重复 SN 用例均通过；期间 `SqlProcedureIssueLog` 无新增异常。
- 客户端实测通过（2026-12-04），服务端零报错。
- 对现网影响：只新增对象与只读查询，不修改既有流程，无需停机。

## 五、回退

- 立即停用：删除/停用菜单行 `SMU10000066H` 或停用插件 `SNBQ`，客户端入口即不可见。
- 完整回退：执行 `sn_batch_query_page.rollback.sql`（删除本功能新增的页面件、参数/方法、插件、参数映射、翻译及 3 个过程），另需删除暂存表 `dbo.SnBatchQuery_SnStage`、删除越南/墨西哥库的 `dbo.SnBatchQuery_Remote`；回退不影响既有对象和数据。

## 六、交付物

`tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/`：存储过程、页面件、回退脚本、客户端脚本 `ObjectScript.cs`、部署说明 `deploy/DEPLOY-正式库.md`、口径方案 `PLAN.md` 与验收记录 `README.md`。
