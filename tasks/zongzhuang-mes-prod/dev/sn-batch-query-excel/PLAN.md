# 需求3 · SN 批量查询 MES 并自动回填 Excel —— 口径确认与静态事务对象实施方案

> 状态：口径已全部核实；交付形态改为 **MES 静态事务对象（PC 端）**；页面件/存储过程待按本方案实施。
> 本目录另有 `sn_batch_query.py`（本地 tkinter 工具，**旧口径**：按采集项 SN 匹配），只作取数口径的旁证与临时工具，不是最终交付。

## 一、已核实的口径（2026-12-02）

### 1. 查询对象是整机 SN（= 批号 LotSN）

参照总装 MES「采集项查询」元对象 `ASQU` / `DataChainAssemblyQuery`，过程 `dbo.DataChainAssemblyQueryDoMethod` 的 **@LotSN 分支**：

```text
Lot(LotSN = @SN, LotStatus='1') → LotId
  → DataChainAssembly(LotId=…, IsCancel=0, ItemName='解码板') → 采集时间 / 线体
  → MO(MOId=…)                    → 订单号 SOName
  → OrderFieldSetting(SOName=…)   → 订单数量 Quantity
```

「解码板」不是独立的表或字段，是**采集项名** `DataChainAssembly.ItemName`，取值在 `CollectSN`。
采集项名必须**精确匹配**，不用 LIKE 模糊。

### 2. 输出字段来源

| 输出列 | 来源 | 说明 |
|---|---|---|
| 订单号 | `MO.SOName` | 销售订单号，如 `2010142773` |
| **订单数量** | **`OrderFieldSetting.Quantity`** | 订单行数量（decimal），如 `1904.00` |
| 生产线体 | `Workcenter.WorkcenterName` | 如深圳 `Z301`、越南 `T104`、墨西哥 `M14` |
| 生产时间 | `DataChainAssembly.AssemblyTime` | 该采集项的采集时间 = 需求里的「解码板采集时间」 |

**订单数量不是工单数量**：同一条数据 `MO.MOQtyRequired = 100`（工单需求数），而 `OrderFieldSetting.Quantity = 1904`（订单数量），两者不是一个口径。取 `MO` 的工单数量是错的。

### 3. 三地映射与差异（全部已核实）

| 站点 | 库 / 地址 | 采集项名 | 备注 |
|---|---|---|---|
| 深圳 | `OrBitXIZC` @ `172.16.8.31`（MTCS8030） | `解码板` | 采集值 `SN/工单号-序号` |
| 越南 TV | `OrBitXIZC` @ `10.254.2.39`（实例 VNS2037，账号 zhuozheny） | `一体板（解码板与电源板）` | 采集值纯 SN |
| 墨西哥 | `TV` @ `10.250.9.38`（MX9037） | `解码板` | 采集值 `SN/工单号-序号` |

- 三地的 `DataChainAssembly`（22 列）、`Lot`、`MO`、`Workcenter`、`OrderFieldSetting`（`OrderName` / `SOName` / `Quantity` / `MOName` / `MOId`）**结构一致**，`IX_OrderFieldSetting_SOName`、`IX_DataChainAssembly_CollectSN`、`IX_DataChainAssembly_LotId_Item_IsCancel` 索引都在。
- **深圳总装库里已有到越南、墨西哥的链接服务器**（`sys.servers` 含 `10.254.2.39` 与 `10.250.9.38`），且四部分名直连已实测通：
  `[10.254.2.39].OrBitXIZC.dbo.Workcenter` ✅ `[10.250.9.38].TV.dbo.Workcenter` ✅
  ⇒ **一个存储过程放在深圳总装库就能一次查三地**，页面只需一次查询。

### 4. 规模与安全（红线已核对）

| 表 | 深圳 | 越南 | 墨西哥 | 级别 |
|---|---|---|---|---|
| `DataChainAssembly` | 亿级 | 8930 万 | 1.07 亿 | P0 → 只走 `LotId`/`CollectSN` 索引等值 |
| `Lot` | 2 亿级 | 744 万 | — | P0 → 只走 `LotSN` 等值 |
| `OrderFieldSetting` | 小 | 1 行级 | 1 行级 | 可等值 |

查询必须：`Lot.LotSN = @SN` 等值、`DataChainAssembly.LotId = @LotId` 等值、`OrderFieldSetting.SOName = @SOName` 等值；
禁止 `LIKE '%…%'`、禁止裸 TOP、禁止整表扫。跨库用 `OPENQUERY` 时：远端每列唯一别名、过滤写进远端 SQL、先聚合再取明细、中文别名不进本地 `ORDER BY`/`JOIN`。

### 5. 采集只发生一次

业务确认同一个 SN 只采集一次，不会出现多次采集，所以不需要「取最早/最晚」的选择逻辑，取到即用。

## 二、交付形态：MES 静态事务对象（PC 端）

页面流程：

```text
打开「SN批量查询回填」页
  → [选择 Excel]（客户端脚本弹 OpenFileDialog，读 SN 列）
  → 列表格显示待查 SN（隐藏字段缓存）
  → [查询]（按钮 → 存储过程 → 结果刷到网格）
  → 网格：SN / 订单号 / 订单数量 / 生产线体 / 生产时间 / 站点 / 状态
  → [导出回填 Excel]（客户端脚本把网格结果写回原 Excel 新增列，或另存 xlsx）
```

### 对象构成（按 `.claude/skills/dev-static-txn` 实施）

| 件 | 位置 | 说明 |
|---|---|---|
| 存储过程 | `SnBatchQueryDoMethod` | 14 个固定接口参数 + `@SNList`（换行分隔）+ `@SiteFilter`（深圳/越南/墨西哥/全部）；本地查询 + 两个链接服务器 `OPENQUERY`；返回网格 7 列，列名全英文 |
| 静态事务对象 | `MESTxnObject`（`MESTxnObjectType='50'`） | 参数：Excel 路径、SN 列表、站点选择；网格：查询结果；按钮：选择文件、查询、导出 |
| 客户端脚本 | `MESTxnObject.ObjectScript` | `OpenFileDialog` 读 Excel → 拼 `@SNList` → `Scripter.RunMethod("查询")` → 导出 |
| 文案 | `SysText`（`TextOwner='[Public Text]'`） | 参数名/方法名/网格名 → 简体中文 |
| 插件与参数映射 | `SysPlugIn`（`PluginFileName='PluginMESStaticTxn.dll'`，5 位命令）+ `SysParameter`（`[MESTXN:对象名][N]`） | 菜单与权限交业务侧在客户端手工分配 |
| 数据源 | `db/catalog/vietnam-mes-prod` + `secrets/vietnam-mes-prod.env` + `.mcp.json` | 越南 TV 正式环境已登记 |

### 实施顺序（未执行，待做）

1. 读 `.claude/skills/dev-static-txn/references/proc-interface.md`（14 个固定接口参数、`@I_Sender` 语义）与 `references/columns.md`、`references/templates.md`（33 列参数表 / 27 列方法表全列模板）。
2. 照 `.claude/skills/stored-procedure-rules` 写 `SnBatchQueryDoMethod.sql`（空壳 + ALTER，TRY/CATCH，禁显式事务，返回 `0`/`-1`，消息带 `ServerMessage:`，注释块放在第一个 `SET` 之前）。
3. 照同类型既有对象写页面件 SQL（`sn_batch_query_page.sql`，**新增行逐列写全、不留 NULL**，插完逐列查 NULL），并写回滚脚本。
4. 部署：`scripts/proc_sql.ps1 -Env zongzhuang-mes-prod -Action put -File …`（先 `-DryRun`）；页面件只在正式库做。
5. 验收：参数行/方法行落地且无 NULL、SysText 有翻译、过程用真实 SN 跑通、客户端重新登入后网格与按钮正常、页面无空白控件。

### 未做的部分（不在本轮）

- 存储过程与页面件 SQL 尚未落盘（本轮只完成口径核实与方案，实施需先读上面三份 reference）
- 未在客户端验证 `ObjectScript`（服务端无脚本编译校验，必须客户端登入后编译）
- 未做菜单与权限分配（脚本造不出，交业务侧）

## 三、待确认清单

1. **订单数量口径**：已定为 `OrderFieldSetting.Quantity`。若业务指的是别的（如 `ShipmentScheduling.Qty` 出货排程量、`MXGTVContainerItem.LotQty` 墨西哥集装箱数量），需再确认一次。
2. **越南采集项名**：越南现役机型是「一体板（解码板与电源板）」，解码板与电源板合一次采集。若越南还有旧机型的「解码板」单独采集项，需确认是否也要一起匹配（配置上可多列）。
3. **Excel 回填方式**：是在原文件追加列另存，还是只导出结果网格？客户端脚本实现方式（Excel COM vs 写 CSV）待现场环境确认（是否装了 Excel、是否有权限）。
4. **静态事务对象挂哪个入口**：挂在深圳总装（可一次查三地）还是三地各建一份？建议深圳一份 + 链接服务器查另两地。
5. **三地是否都要登录**：越南、墨西哥现场人员是否直接用深圳 MES 的这个页面？涉及权限与菜单分配。
6. **SN 列表规模**：一次粘贴/导入多少个 SN（决定要不要分批与进度提示）。
