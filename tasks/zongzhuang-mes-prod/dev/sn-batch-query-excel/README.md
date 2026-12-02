# SN 批量查询 MES 并自动回填 Excel 工具（需求3）

> 需求卡：`tasks/requirements/req3-sn-batch-query-excel.md`
> 状态：**工具已成型并跑通（深圳 + 墨西哥两站）**；越南站点待接入（缺库连接与凭据）

## 数据来源（口径已核实）

参照总装 MES 的「采集项查询」查询元对象：

| 项 | 值 |
|---|---|
| 插件命令 / 元对象 | `ASQU` / `DataChainAssemblyQuery`（查询元对象，`SysMetadata` + `SysMetadataQuery` + `SysMetadataMethod`） |
| 取数过程 | `dbo.DataChainAssemblyQueryDoMethod`（`OrderAssemblyQueryDoMethod` / `AssemblyVagueQueryDoMethod` 同属一组） |
| 主表 | `DataChainAssembly`（采集项明细） |
| 关联表 | `Lot`（批号）、`MO`（订单/工单）、`Workcenter`（线体） |

「解码板」是**采集项名称**，落在 `DataChainAssembly.ItemName`，取值落在 `DataChainAssembly.CollectSN`。
采集项名称一律**精确匹配**，不用 LIKE 模糊，避免串号。

字段口径（本工具回填的列）：

| 输出列 | 来源 |
|---|---|
| 订单号 | `MO.SOName`（销售订单号，如 2010144606） |
| 订单数量 | `MO.MOQtyRequired`（工单需求数量） |
| 生产线体 | `Workcenter.WorkcenterName`（如 Z301） |
| 生产时间 | `DataChainAssembly.AssemblyTime`（该采集项的采集时间 = 需求里的「解码板采集时间」） |
| 命中站点 | 查到的站点名（深圳 / 越南 / 墨西哥） |
| 查询状态 | `命中` / `未查到` / `查询失败` |

补充列（默认不输出，需要可在 `config.json` 的 `output_columns` 里加）：工单号 `MO.MOName`、批号 `Lot.LotSN`、匹配条数。

## 匹配规则（重要）

库里的采集值是**多码合一**格式，形如 `515C55860M06/1010872171-03309`（采集项SN + `/` + 工单号-序号）。
所以一个 Excel 里的纯板 SN（`515C55860M06`）不会和 `CollectSN` 严格相等，匹配分两步：

1. **等值**：`CollectSN = SN`（走索引 `IX_DataChainAssembly_CollectSN`，seek）
2. **前缀**：`CollectSN LIKE 'SN/%'`（只查等值没命中的 SN；前缀 LIKE 仍可走同一索引，**不是**前导通配符）

`config.json` 的 `match_mode`：`exact`（只等值）/ `prefix`（只前缀）/ `both`（默认，先等值后前缀）。
含 `%`、`_` 之类特殊字符的 SN 只做等值匹配，避免 LIKE 通配符误命中。

同一条 SN 命中多行时，`pick` 控制取哪一条：`earliest`（默认，取最早一次采集）/ `latest`（取最后一次）。

## 站点

| 站点 | 连接 | 状态 |
|---|---|---|
| 深圳 | `zongzhuang-mes-prod` → `OrBitXIZC` @ `172.16.8.31` | ✅ 已跑通 |
| 墨西哥 | `mexico-mes-prod` → `TV` @ `10.250.9.38` | ✅ 已跑通（表结构与深圳一致，DataChainAssembly 1.07 亿行） |
| 越南 | 待定 | ⛔ **待确认**：是总装库里的独立厂区（按线体/工厂过滤），还是另一套实例？现场截图的客户端连的是 `172.16.8.33(OrBitXIZC)`，用深圳账号连不上，需要独立凭据 |

站点在 `config.json` 的 `sites` 里配：`name` / `env`（对应 `db/catalog/{env}` 与 `secrets/{env}.env`）/ `enabled` / `note`。

## 用法

图形界面（现场同事用）：

```bat
run_gui.bat
```

界面三步：选 Excel → （可选）另存为 → 开始查询并回填。进度和日志在窗口里，查询不中断。

命令行（调试/批量）：

```bash
.venv/Scripts/python.exe -I tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/sn_batch_query.py \
  --excel <输入.xlsx> [--out <输出.xlsx>] [--config config.json]
```

规则：

- 支持 `.xlsx` / `.csv`（csv 编码 utf-8-sig / gbk 自动判）。表头里有 SN 列即可，列名候选见 `config.json` 的 `sn_column_candidates`。
- 默认输出到原文件旁的 `xxx_回填.xlsx`，**不覆盖原文件**，行序和原有列不动，只在右侧追加结果列。
- 单个站点连不上或查询报错不会中断整体流程，该站点的 SN 标 `查询失败`，其余站点照查。

## 扩展

需求里要的「后续新增查询项不改核心逻辑」按下面几处配置即可：

- 换/加采集项：`config.json` 的 `collect_items`，例如 `["解码板", "电源板", "T-con板"]`
- 换输出列：`output_columns`
- 加站点：`sites` 加一条
- 换字段口径：改 `sn_batch_query.py` 里 `SELECT_SQL` 的 SELECT 列表（MO / Workcenter / Lot 字段）

## 待确认

1. **越南站点**：库地址 + 凭据 + 是否与深圳同实例。
2. Excel 里的条码是**纯板 SN**（`515C55860M06`）还是完整采集值（`515C55860M06/1010872171-03309`）——当前实现两种都支持（先等值后前缀）。
3. 「订单数量」取 `MO.MOQtyRequired` 是否符合业务口径（备选：`MOQtyDone` 完工数、`Order` 销售订单数）。
4. 一个 SN 多次采集时取最早还是最晚（当前默认最早）。
5. 交付形态：现在是仓库内脚本 + tkinter 界面。是否要打成 exe 给现场（需要 `pip install pyinstaller`）。
