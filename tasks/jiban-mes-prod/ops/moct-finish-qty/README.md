# 炉后自动检查（DSSS）B 面完成数量超出需求数量 — 排查记录

- 库：jiban-mes-prod（深圳基板正式，MTCS035 / 172.16.9.111:1433 / OrBitXIZC）
- 页面：插件 `DSSS` → 事务对象 `DC StoveStation AutoScan`（MTO10000013I，炉后自动检查），面别 B → 过程 `Txn_AOIAutoScanBSide`（现网版本，修改时间 2026-11-06）
- 现场照片（2026-12-10 12:58）：工单号 1011282709、产品 515LTY954S20、线体 S02、A/B 面 B、需求数量 3000.0000、完成数量 5308
- 排查日期：2026-12-10，只读，未改库、未改过程

## 一、问题

### 问题 1：完成数量按记录行数计，重复扫描被重复计数（主因）

`Txn_AOIAutoScanBSide` 末尾：

```sql
SELECT @FinishQty = COUNT(FrameQnty)
FROM dbo.DCBotMinScan
WHERE MOId = @MOId AND Side = @Side;
```

- 页面显示的完成数量来自这条（`LotSN, FinishQty, HideList, WarnImage, ReturnValue` 结果集）；游标内那条 `SUM(FrameQnty) ... WHERE MOId = @MOId` 返回的是 `FrameSN` 字段，不是页面字段。
- 同一块板每扫一次写一行，计数就加一。B 面过程插入 `DCBotMinScan` 时没有防重；A 面过程 `Txn_AOIAutoScan` 有 `NOT EXISTS (LotSN + Side + SpecificationId)` 跳过逻辑。

按图中工单 + B 面重算（2026-12-10 16 时左右）：

| 项 | 值 |
|---|---|
| 记录行数 `COUNT(FrameQnty)` | 5564（照片 12:58 时 5308，同一个计数在涨） |
| 不同 `LotSN` | 428 |
| 时间范围 | 07:19:01 – 15:06:21，全部在 S02（`WKC100000053`） |

每块板的行数分布：76 块各 1 行；72 块各 2–5 行；216 块各 6–20 行；56 块各 21–50 行；8 块各 88 行。
例：`1011282709-01261`–`01268`（一托 8 块）各 88 行，12:27:55–12:43:58 每隔约 11 秒整托重扫一次。11–12 时约 43 行/分钟。

### 问题 2：写入时工单取的是页面选中的工单，不是批号自己的工单

`Txn_AOIAutoScanBSide` 里待扫清单这样填（`@MOId` 是页面参数）：

```sql
INSERT INTO @TempLotSN (LotId, LotSN, ..., MOId, ...)
SELECT ISNULL(b.LotId,''), parameter_Value, ..., @MOId, ...
FROM ConvertParameterToTable(@HideList, ';') a
LEFT JOIN dbo.Lot b ON b.LotSN = a.parameter_Value
WHERE parameter_Value <> '' AND parameter_Value <> 'SUBMIT';
```

- 之后插入 `DCBotMinScan`、生成 DataChain、过站都用这个 `@MOId`。
- 页面选了哪张工单，扫进来的批号就记到哪张工单下。操作员选错工单时，别的工单的批号会被记错工单，并带着错工单过站。
- A 面过程用的是批号自己的工单（`@PMOId`）。

### 问题 3：同一托被反复重扫，源头在 AOI 侧

- 客户端 ObjectScript（MTO10000013I，19257 字符）：「启用同步」起定时器读文件路径（`\\172.16.20.201\1`）下的 `*.txt` AOI 结果文件，文件里每块板调用一次 `AOIAutoScanBSide`，文件末尾以 `LotSN = 'SUBMIT'` 再调一次，处理完把文件移到 `\YD\` 并加 `_已读`。一个文件只处理一次。
- 同一托的板子反复出现，说明 AOI 侧对同一托反复出了结果文件。
- 这张工单不在 `MOLink` 里（查无 `MainMOId`/`LinkMOId = MOD10000KHYA`），所以不是 2026-11-06「AB 翻转工单 B 面只落记录不过站」那条分支。本工单的 16 位板码在 `Lot` 表里查不到（`LotId` 为空），规格为空，本来就只落记录、不过站。

## 二、修复逻辑（方案，未实施）

### 修复 1：完成数量按批号去重后再求和（建议先做，风险低）

最小修复交付件：`tasks/jiban-mes-prod/dev/dsss-bside-finish-qty/`，2026-12-10 已发布基板正式，编号 `e76cb75630c5437380d5d3a95fc01148`。按现数据本工单 B 面由 5564 变为 1208，其中 800 是误记的别的工单批号。

把末尾计数改成按 `LotSN` 去重后取每块板的最大 `FrameQnty` 求和：

```sql
SELECT @FinishQty = ISNULL(SUM(x.Qty), 0)
FROM ( SELECT LotSN, MAX(FrameQnty) AS Qty
       FROM dbo.DCBotMinScan
       WHERE MOId = @MOId AND Side = @Side
       GROUP BY LotSN ) x;
```

- 去重：同一块板扫多少次只算一次。
- 用 `SUM(FrameQnty)` 而不是 `COUNT(DISTINCT LotSN)`：`FrameQnty` 是这一行代表的板数，本工单的板码是 1，别的产品有 40 的（见异常数据），直接 COUNT 会少数。
- 口径与 A 面一致（A 面 2026-11-10 的修正就是「先按 LotId 去重再求和」）。
- 按现数据，本工单 B 面完成数量会从 5564 变成 408（去掉误记的 20 行）。
- 游标内那条 `SUM(FrameQnty) ... WHERE MOId = @MOId` 也应同步改成去重口径，避免提示和页面不一致。
- 影响面：ObjectScript 里没有引用 `FinishQty` 做判断，只显示；B 面过程没有把 `FinishQty` 传给下游（A 面传给 `CheckAndWarnMaterialLack`）。

### 修复 2：写入用批号自己的工单（需单独评估，未定）

- 待扫清单里 `MOId` 改成 `ISNULL(b.MOId, @MOId)`，插入 `DCBotMinScan` 和生成 DataChain 用每个批号自己的工单。
- `Lot` 表里查不到的 16 位板码没有工单，只能沿用页面工单（或按板码前 10 位反查工单，格式不一定成立，需确认）。
- 会改变 DataChain、过站、`PCBOnSMT`、`MOItemLot` 的行为，影响所有走这个页面的线体和工单，必须单独评估和回归。

### 修复 3：插入防重（可选，需现场确认）

- 像 A 面一样，插入前判断同 `LotSN + Side` 是否已有记录，有则跳过。
- 副作用：重扫记录只留第一次。是否需要保留重扫记录要现场定。

### 修复 4：AOI 侧为什么反复出结果文件

- 属机台/现场问题，MES 侧改不了；需要现场确认是机台重复测试还是同一文件被反复生成。

## 三、异常数据（本工单 B 面，已确认）

`MOId = MOD10000KHYA AND Side = 'B'` 共 5564 行，分两类：

| 类别 | 行数 | 说明 |
|---|---|---|
| 本工单板码 `1011282709-xxxxx` | 5544 | 408 块板，`LotId`/`SpecificationId`/`ResourceId` 为空，`DataChainId` 为 NULL，`FrameQnty = 1`；重复 5136 行 |
| 别的工单的批号 | 20 | `511LD1R0M02/01011265956-00492` 至 `-00513`，`LotId` 有值，规格 `SPE10000019B`，`FrameQnty = 40`，操作员 2026949，07:19:01–07:20:44；2026-12-10 已改归属到 `MOD10000KAKU`（工单 `001011265956`），回滚件见 `tasks/jiban-mes-prod/dev/dsss-bside-finish-qty/reattribute-misrecorded.rollback.sql` |

- 那 20 个批号属于工单 `001011265956` / `001011265957`（`MOD10000KAKU` / `MOD10000KAKV`，产品 `PRD10000J3RY`，需求各 2006），被记到了 `MOD10000KHYA` 下。
- 按过程源码，这 20 个批号在 `Lot` 表里、规格是 `SPE10000019B`，会走 `TxnBase_DataChainMainLine` 和 `TxnBase_LotMove`（本工单不在 `MOLink`），DataChain 的工单写的是 `MOD10000KHYA`。即它们可能已带着错工单过站。DataChain 里的实际记录没查（`DataChain` 是 P0 表）。
- `SUM(FrameQnty)` = 6344 = 5544×1 + 20×40。

## 待确认 / 未完成

- 口径：完成数量按板数（去重后 `SUM(FrameQnty)`）还是按批号数；需现场确认后再出 SQL。
- 异常数据范围：其它工单、其它日期是否有同样的重复和误记，没查。`DCBotMinScan` 是 P0（约 7129 万行 / 17.5 GB），范围查询需逐条授权，拟用语句见 `scope-check.sql`。
- 那 20 个批号在 `DataChain` / 过站记录里的实际工单（`DataChain`、`Lot` 是 P0 表，需授权）。
- 16 位板码与 `Lot` 的关系：为什么板码不在 `Lot` 表里，未查（`Lot` 是 P0 表）。
- AOI 侧为什么对同一托反复出结果文件。
- 异常数据是否清理（删重复行、改误记行的归属）：删除没有执行入口，只能生成 SQL 交用户跑；未生成。

## 根因（逻辑层面，2026-12-10 复核）

已确认（代码可证）：

1. 计数按行不去重：`COUNT(FrameQnty) FROM DCBotMinScan WHERE MOId=@MOId AND Side=@Side`。已改为按批号去重求和。
2. B 面写入无防重：拼板扫满后扫提交条码，每扫一次提交写 8 行（同一 `@now`）；A 面有 `NOT EXISTS (LotSN + Side + SpecificationId)` 跳过，B 面没有。
3. 写入工单取页面参数 `@MOId`，不是批号自己的工单。数据已改归属，逻辑未改。
4. 客户端同步模型：每个 AOI 结果文件逐板调用（累积到拼板数），再以 `SUBMIT` 调一次写 8 行；文件生成 1 分钟后才处理，处理完移到 `\YD\` 加 `_已读`。所以同一托出现 N 次 = 机台对同一托出了 N 个结果文件。

重复的规模（按清理前的 5136 行还原）：642 次提交，每次正好 8 行、流水号连续，即一托；51 托里 44 托被重复扫（每托多扫 1–87 次，中位 11 次），7 托只扫了 1 次；同一托连续重扫、间隔约 11 秒，不与其它托交替。每次提交都写满 8 行并返回「过站扫描成功」。

未确认（需现场 / 机台）：

5. 机台为什么对同一托反复出结果文件。MES 侧这些 16 位板码不在 `Lot` 表里，B 面不过站，没有能让板子离开工位的过站动作，与「板子一直留在机台里被反复检测」吻合，但本工单不在 `MOLink` 里，原因要现场确认。
6. 客户端另一条可能路径：某一步返回非 0 时不搬文件，下一轮会重读同一文件。数据上每次提交都成功并写满 8 行，与这条路径不符。

## 备查

- 现网过程源码：`var/procs/jiban-mes-prod/Txn_AOIAutoScanBSide.sql`（2026-11-06）、`Txn_AOIAutoScan.sql`（2026-11-24）、`Txn_PcbCollectAutoScanNew.sql`（2026-11-05）。
- `DCBotMinScan` 本次查询都带 `MOId`（+ `Side`）等值条件，走 `IX_DCBotMinScan_MOId (MOId, Side) INCLUDE (FrameQnty)` 或 `IX_DCBotMinScan_Lotsn`。
- 目录名 `moct-finish-qty` 是最初按「工单清尾」起的，与实际页面不符，沿用未改。`probe.sql` 是最初按「工单清尾」写的查询，对本页不适用，保留作记录。
