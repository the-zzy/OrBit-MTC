# 全部优化 —— 代码走查结论（2026-12-04）

> **状态（2026-12-04）：7 条全部改完，客户端脚本离线编译零错误，正式库已部署。**
> 正式库只发了两样：`SnBatchQueryDoMethod.sql`（6 批 `committed`，DryRun 通过）、
> `MESTxnObject.ObjectScript`（`updated rows: 1`，库内 36021 字符）。
> 页面件没动，测试库没动，跨站总闸没动。
> **部署后回归已跑通**（2026-12-04，三站全勾 / 只勾越南 / 只勾深圳 / 只勾墨西哥四组，详见 `FIX-MX-LOTSN.md`）。
> 回归时还发现并修掉了「墨西哥/越南查不到整机批号」——远端过程缺通道 A，同样见 `FIX-MX-LOTSN.md`。

走查范围：`SnBatchQueryDoMethod.sql`（818 行）、`ObjectScript.cs`（891 行）。
相关文档：`PROGRESS-PAUSE.md`（已部署状态）、`FIX-7357.md`（7357 已修）、`PLAN-7357-续.md`。

---

## 一、服务端 `SnBatchQueryDoMethod.sql`

### S1. 禁用的站点仍在白拼三次字符串（低风险，收益小）

**现状**：站点循环里，每批对每个站点都先拼 `@SNInList` / `@LikeOr` / `@SNText`
（三次 `FOR XML PATH` 扫 `#Pending`），之后才判断 `Enabled` 和链接服务器是否存在。
只勾深圳时，墨西哥、越南两个站每批各白拼一遍。

**改法**：把 `Enabled = 1` 和 `sys.servers` 两道判断提到三次拼接之前，不满足就 `CONTINUE`。

### S2. 第 1 段 B 在 P0 表上直接开窗（**最该改的一条**）

**现状**（本地深圳分支，采集项 SN 口径）：

```sql
FROM dbo.DataChainAssembly seed WITH(NOLOCK)
WHERE seed.IsCancel = 0 AND seed.LotId IS NOT NULL AND seed.ItemName = @Item
  AND (seed.CollectSN IN (...) OR (seed.CollectSN LIKE 'SN/%' OR ...))
) x WHERE x.rn = 1     -- ROW_NUMBER() OVER (PARTITION BY ... ORDER BY ...) 直接在 P0 表上
```

这违反 `.claude/rules/sql-query-safety.md` 的「禁止在 P0 表上排序/开窗」。
`CROSSSITE-PERF.md` 实测：一条 SN 的前缀命中量，深圳 **32414 行**、墨西哥 11933 行。
一批 200 条 SN 时，排序工作区可能上百万行，有 tempdb 溢出的风险（tempdb 是实例级共享，会拖累同实例其它库）。

**改法**（三段式不变，只把开窗挪到临时表）：

```sql
/* 1) 候选行原样落临时表，不排序不开窗 */
INSERT INTO #Seed (BaseSN, LotId, AssemblyTime, SeedId)
SELECT CASE WHEN CHARINDEX('/', seed.CollectSN) > 0
            THEN LEFT(seed.CollectSN, CHARINDEX('/', seed.CollectSN) - 1)
            ELSE seed.CollectSN END,
       seed.LotId, seed.AssemblyTime, seed.DataChainAssemblyId
FROM   dbo.DataChainAssembly seed WITH(NOLOCK)
WHERE  seed.IsCancel = 0 AND seed.LotId IS NOT NULL AND seed.ItemName = @Item
  AND  (seed.CollectSN IN (...) OR (...));

/* 2) 临时表上开窗取最早一条 → 唯一批号 */
INSERT INTO #HitLot (SiteName, BatchNo, InputSN, LotId)
SELECT @SiteLabel, @BatchNo, x.BaseSN, x.LotId
FROM (SELECT s.*, ROW_NUMBER() OVER (PARTITION BY s.BaseSN
             ORDER BY CASE WHEN s.AssemblyTime IS NULL THEN 1 ELSE 0 END, s.AssemblyTime, s.SeedId) AS rn
      FROM #Seed s) x
WHERE x.rn = 1;
```

`#Seed` 声明在批次循环外，每批 `DELETE` 清空。`DataChainAssemblyId` 列名以 `-Action schema` 回读为准（未查）。

### S3. 2627 `#Base` 重复键 —— 现行版本结构上不会产生

`#Item` 按 `(SN, 采集项)` 取 `rn = 1`，`#Base` 再按 `SN` 取 `rn = 1`；
`ROW_NUMBER() PARTITION BY` 和 `#Base` 主键用的是同一排序规则，两者对「相等」的判定一致，
所以不可能出现同一 SN 两行 `rn = 1`。

`SqlProcedureIssueLog` 里 10:17～10:18 那 3 条早于当前版本部署（10:33），部署后两次验证
`ProcName='SnBatchQueryDoMethod'` 且 `CreateDate > 11:06` 是 **0 条**（7357 和 2627 都没有）。
**结论：不需要改逻辑。** 想加保险的话，在 `#Base` 的 INSERT 上加一句
`AND NOT EXISTS (SELECT 1 FROM #Base x WHERE x.SN = b.SN)` 即可（临时表几十行，代价可忽略）。

### S4. `OrderFieldSetting` 每批整表聚合（待查索引再定）

第 2 段里：

```sql
LEFT JOIN (SELECT SOName, MAX(Quantity) AS Quantity FROM dbo.OrderFieldSetting WITH(NOLOCK) GROUP BY SOName) ofs
       ON ofs.SOName = m.SOName
```

每批都对整张 `OrderFieldSetting` 做一次 `GROUP BY`。`CROSSSITE-PERF.md` 记过远端这张表聚合
要拉回 1345 行 / 2.08 秒。

**是否值得改取决于 `OrderFieldSetting` 有没有 `SOName` 索引**（本轮未查）：
- 有索引 → 改成「先用本批 `#HitLot` 关联出本批的 `SOName`，再按 `SOName` 取 `MAX(Quantity)`」，只碰几十行，值得改。
- 没索引 → 两种写法都是每批扫一次全表，改了没收益，别动。

---

## 二、客户端 `ObjectScript.cs`

### C1. 运行中可重入（**最该改的一条**）

每批末尾 `Application.DoEvents()` 让 UI 能响应按钮，但也意味着**查询跑着的时候点【批量查询】
会再进一次 `SnBatchQueryStart`**，两个批次循环同时写网格和 `_master` / `_nextIndex`，
结果不可预期。【选择Excel】【导出回填Excel】同理。

**改法**：`SnBatchQueryStart` / `SnBatchSelectExcel` / `SnBatchExportExcel` 开头加守卫：

```csharp
if (_running)
{
    Scripter.ShowMessage("查询正在运行，请先点【暂停/继续】暂停。", false);
    return;
}
```

### C2. 网格重绑后中文表头会丢

`grid.DataSource = master` 之后，UltraGrid 按 `DataTable` 重建列，
框架原先按 SysText 设的中文表头会被英文列名（`SnBatchSN` / `SnBatchOrderNo` …）覆盖。
导出逻辑同时匹配 Key 和中文表头，所以导出不受影响，但**界面上表头会变英文**。

**改法**：首次快照前把 `col.Key → col.Header.Caption` 记进静态字典，
每次 `grid.DataSource = master` 之后按 Key 回写 `col.Header.Caption`。

### C3. 服务端空结果行会被并进累计

服务端「没有有效的 SN」「请至少勾选一个查询站点」两个分支都返回**一行空值**。
`SnapshotGrid()` 不过滤，会把这一行空白并进 `master`。

**改法**：快照时跳过 `SnBatchSN` 为空的行。

### C4. 最后一批被暂停会卡住

循环结束后用 `if (!_paused)` 判「跑完了」并清断点。若暂停请求恰好落在最后一批，
清理被跳过，`_nextIndex` 停在 `= total`；再点【暂停/继续】命中
`_nextIndex >= _snList.Count` 的判断，只提示「没有可继续的暂停任务」，状态卡住。

**改法**：改成按 `done >= total` 判完成并清断点，`_paused` 只影响提示文案。

### C5. `ReadExcelData` 异常时连接不关

`OleDbConnection` 只在正常路径 `Close()`，读失败抛异常时连接泄漏。
**改法**：用 `try / finally` 关连接并 `Dispose()`。

---

## 三、落地记录（2026-12-04）

| 项 | 状态 | 说明 |
|---|---|---|
| S1 禁用站点提前跳过 | ✅ 已改已部署 | `Enabled = 0` / 链接服务器不在 `sys.servers` 的判断提到三段字符串拼接之前 |
| S2 第 1 段 B 开窗挪到 `#Seed` | ✅ 已改已部署 | 候选行原样落 `#Seed`（只走 `IX_DataChainAssembly_CollectSN` seek），再在临时表上 `ROW_NUMBER()`；`#Seed` 在批次循环外建、每批 `DELETE`、结尾 `DROP` |
| S3 `#Base` 重复键兜底 | ✅ 已加已部署 | INSERT 加 `AND NOT EXISTS (SELECT 1 FROM #Base x WHERE x.SN = b.SN)`；原逻辑本来就不会产生 2627 |
| S4 `OrderFieldSetting` 按订单号取数 | ✅ 已改已部署 | 派生表整表 `GROUP BY` 改成 `OUTER APPLY (SELECT MAX(Quantity) ... WHERE ofs.SOName = m.SOName)`；已核实 `IX_OrderFieldSetting_SOName` 存在（表 54210 行 / 25 MB） |
| C1 防重入 | ✅ 已改已部署 | 【选择Excel】【批量查询】【导出回填Excel】开头加 `_running` 守卫 |
| C2 中文表头回写 | ✅ 已改已部署 | 每次快照前 `CaptureCaptions()`，重绑 `grid.DataSource` 后 `ApplyCaptions()`；新一次【批量查询】清空重记 |
| C3 空行不进累计 | ✅ 已改已部署 | `SnapshotGrid()` 跳过 `SnBatchSN` 为空的行 |
| C4 最后一批暂停卡住 | ✅ 已改已部署 | 完成判定由 `!_paused` 改成 `done >= total` |
| C5 OLEDB 连接泄漏 | ✅ 已改已部署 | `try / finally` 关连接并 `Dispose()` |
| 客户端脚本离线编译 | ✅ 零错误零警告 | `var/tmp_compile4/build.rsp`（客户端真 DLL） |
| `deploy/03_object_script.sql` | ✅ 已重新生成 | 36021 字符 |
| 正式库过程 | ✅ `committed`（6 批） | 先 `--dry-run` 六批全 ok、`rolled back`，再正式提交 |
| 正式库 ObjectScript | ✅ `updated rows: 1` | 库内长度 36021 |

改动前的依据（查过的元数据）：

- `dbo.OrderFieldSetting`：54210 行 / 25 MB，有 `IX_OrderFieldSetting_SOName`。
- `dbo.DataChainAssembly`：5.79 亿行 / 45 GB，`DataChainAssemblyId char(12)`（聚集主键），
  `LotId char(12)`、`CollectSN nvarchar(50)`、`AssemblyTime datetime`；
  `IX_DataChainAssembly_CollectSN (CollectSN, IsCancel)` 含 `DataChainAssemblyId, LotId, MOId, ItemName, AssemblyTime`，
  第 1 段 B 的候选行全部能从这个索引覆盖读出。

## 四、待确认 / 未完成

1. **部署后回归没跑** —— 打算用 `var/tmp_sn_batch_query_test.ps1` 跑用例 A（深圳 / 墨西哥 / 越南各 1 条 + 1 条不存在 + 1 条重复 SN），
   被中断，没执行。**你测之前最好先跑一次**，或直接客户端实测时看结果和日志：
   ```sql
   SELECT TOP 10 StepCode, Message, ErrNumber, ErrLine, ErrMessage, ParamBrief, CreateDate
   FROM   dbo.SqlProcedureIssueLog WITH(NOLOCK)
   WHERE  ProcName = N'SnBatchQueryDoMethod'
   ORDER BY CreateDate DESC;
   ```
   判据：4 行齐全、重复 SN 只出一行、站点标签正确、`NOTEXIST0001` 为「未查到」、日志 0 条新记录。
2. **只勾深圳的路径（S1）没实测** —— 逻辑上只是提前 `CONTINUE`，风险低，但没跑过。
3. **客户端实测**（你待会跑）：进度、暂停/续跑、累积、中文表头四项；`SnBatchPause` 按钮实际位置（X=395 Y=58）。
4. **跨库优化效果未实测** —— `sample/sample_sn_100.xlsx`（100 条深圳）勾三站，看越南/墨西哥实际少查多少。
5. **S2 的实际耗时没量** —— 只保证「不再在 P0 表上排序」，快慢要靠第 1、4 项实测。
6. ~~测试库 `zongzhuang-mes-test` 未同步~~ —— ✅ 2026-12-04 已同步，总闸 `深圳`，跨站关闭。
7. **页面件没动** —— 进度参数、暂停按钮沿用上一轮已部署的版本。
8. ~~`SnBatchQuery_Remote` 在越南/墨西哥库的归属~~ —— **已确认（2026-12-04）：三个库都由 OrBit 侧维护，不分地区**。
9. **文档未回写** —— `README.md`、`PROGRESS-PAUSE.md`、`tasks/README.md`、需求卡 `req3` 还没按本轮状态更新。
