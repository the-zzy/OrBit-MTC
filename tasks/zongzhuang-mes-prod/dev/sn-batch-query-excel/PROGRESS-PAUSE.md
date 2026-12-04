# 分批进度 + 暂停 + 首次命中即止（2026-12-04）

## 现状

| 层 | 状态 |
|---|---|
| 首次命中即止（深圳→墨西哥→越南） | ✅ 已部署并实测通过 |
| 物理表 `SnBatchQuery_ResultStage` | ✅ **已删除**（库内 drop + 建表脚本删除） |
| 服务端会话累积逻辑 | ✅ **已撤干净**（参数、累积块、清理段全删） |
| 页面件：进度参数 + 暂停按钮 | ✅ 已部署（`SnBatchProgress` 参数、`SnBatchPause` 方法） |
| 客户端 `ObjectScript.cs`：逐批循环 + 累积 + 进度 + 暂停/续跑 | ✅ 代码已写，**离线编译零错误**（2026-12-04） |
| 页面件：暂停按钮坐标 | ✅ 脚本已改（`LocationX|395 LocationY|58`），✅ **正式库已部署** |
| **正式库部署（页面件 + ObjectScript）** | ✅ **已完成 2026-12-04**：页面件 `committed`；ObjectScript 32695 字符；7 个方法回读无误，`SnBatchPause` 可见且带坐标 |
| 正式库跨站总闸 | ✅ 已开：`深圳,越南,墨西哥` |
| 测试库跨站总闸 | ⛔ **保持 `深圳`**（测试库无链接服务器，开了会失败 —— 用户 2026-12-04 明确要求） |
| 客户端实测 | ❌ 未做 |

---

## 一、首次命中即止（已实测通过）

### 口径

**站点顺序：深圳 → 墨西哥 → 越南**（用户 2026-12-04 指定）。深圳是本地库最快，先跑它能最大程度减少跨库工作量。

**每站只查前面没命中的**：

- 每批开始把本批 SN 全放进 `#Pending`
- 每跑完一个站，把该站命中的 SN 从 `#Pending` 剔掉
- 下一站只查剩下的；`#Pending` 空了就直接跳过剩余站点

例：100 个 SN，深圳命中 50 → 墨西哥只查 50 → 越南只查剩下没命中的。

**「未查到 / 查询失败」判定移到站点循环之后**：

- 三个站都跑完还在 `#Pending` → 「未查到」
- 跑的过程中有站点失败过（记在 `#FailedSN`）→ 「查询失败」

同时**删掉了后面那段按 `#SN` 补「未查到」的旧逻辑** —— 首发即止下，那段会给前面站点已命中的 SN 再补一条「未查到」。

### 实测（3 地各 1 条 + 1 条不存在的）

| SN | 站点 | 订单 | 数量 | 批号 | 线体 | 状态 |
|---|---|---|---|---|---|---|
| 515C55860M06 | 深圳 | 2010142773 | 1904 | LMC1V1JA3400012 | Z301 | 命中 |
| 515C55860M67002X | 墨西哥 | 2010176669 | 4992 | MMT6Z7BC4705023 | M14 | 命中 |
| 515Y96035M12VNXZSB0701216 | 越南 | 2010177067 | 3570 | DH20TEM0200D9SC22708 | T104 | 命中 |
| NOTEXIST0001 | — | — | 0 | — | — | 未查到 |

每个 SN 只出一个站点，无重复、无多余「未查到」行。耗时 **2.74 秒**（撤掉会话累积后比之前 4.73s 更快）。

### 一个口径要业务确认

**同一个 SN 在两个库都命中时，只显示排在前面的那个**（深圳优先）。原始人工流程是「深圳查不到才去越南」，所以按这个做的。如果业务要看到全部命中，需要改口径。

---

## 二、物理表已撤，改客户端累积

### 为什么撤

网格刷新是**替换**语义（已确认）。原本为了跨批累计建了物理表 `SnBatchQuery_ResultStage`，但：
- 要定时清理残留（暂停/中断的会话不清）
- 多一张表、多一套索引
- 客户端脚本本来就要改（进度、暂停、逐批循环），顺路做累积不增加工作量

所以改成**客户端 `DataTable.Merge()` 累积**。

### 撤掉的东西

| 项 | 处理 |
|---|---|
| 物理表 | 库内 `DROP TABLE`，`SnBatchQuery_ResultStage_MTable.sql` 删除 |
| 过程参数 | `@SnBatchSessionToken` / `@SnBatchIsLastBatch` 删除 |
| 累积块 | 整块删除（66 行） |
| 输出段会话分支 | 简化为单一 `ORDER BY b.SN` |
| 进度消息 | 改成 `ServerMessage:本批完成，本批 N 个 SN` |
| 最后一批清理段 | 删除 |

现在过程只负责「查本批、返回本批」，**不跨调用保留任何状态**。

---

## 三、客户端改了什么

### `SnBatchQueryStart()` —— 从「全量暂存后一次查」改成逐批

```
原来：全部 SN 分批暂存 → 一次 SnBatchRunQuery → 网格
现在：每批：StageSN → RunQuery → 快照进 master → 绑回网格 → 更新进度 → DoEvents
```

每批一个独立令牌（`Guid` 12 位），暂存和查询用同一个。

### 客户端累积

```csharp
DataTable batch = SnapshotGrid();                       // 本批网格数据快照
if (master == null) master = batch;
else master.Merge(batch, true, MissingSchemaAction.Add);  // 列并集（采集项动态列每批不同）
grid.DataSource = master;                                // 绑回网格
```

`SnapshotGrid()` 从 `grid.DisplayLayout.Bands[0].Columns` 取列（UltraGrid 没有 `Columns` 属性），逐行读 `row.Cells[key].Value`。

**导出逻辑不用改** —— 导出是从 `grid` 读的，网格绑的是累计结果。

### 进度

- `SnBatchProgress` 页面参数（只读可见，X=840）：每批写 `已查 / 总数（百分比）`
- `Scripter.ShowMessage` 每批报一次：`第 N 批完成：已查 X / Y 个 SN（Z%），累计 M 行`

### 暂停

- 静态标志 `_paused` / `_running`
- `SnBatchPause()` 页面按钮：运行中只置标志位（可反复切）；批次循环**开头**检查 `_paused`，暂停后保留已查结果、网格不清空，直接退出循环
- **`Application.DoEvents()` 每批必须调** —— 否则 UI 冻结，暂停按钮点不动

### 2026-12-04 修的两个问题

1. **`ButtonClick` 里没有 `SnBatchPause` 分支** —— 按钮点下去什么都不会发生。已补上分发。
2. **原来「暂停后只能从头再查」** —— 循环退出后 `_running=false`，再点暂停只提示「当前没有在跑的查询」。已改成真正的续跑：

| 静态字段 | 作用 |
|---|---|
| `_snList` | 本次 SN 清单 |
| `_nextIndex` | 断点：下一批起始下标，每批完成后更新 |
| `_master` | 已累计结果 |
| `_resumeFile` | 断点对应的 Excel 路径 |

- 批次循环抽成 `RunBatches(snList, startIndex, master, fileUrl)`，`SnBatchQueryStart` 调 `RunBatches(snList, 0, null, fileUrl)`
- 运行中点【暂停/继续】→ 置标志，本批查完退出，**断点留在静态字段里**
- 没在跑且有断点时点【暂停/继续】→ 从断点续跑，已累计结果不清
- 点【批量查询】→ **丢弃断点、从头开始**（换文件也会清断点）
- 全部跑完 → 清断点，再点【暂停/继续】只提示「没有可继续的暂停任务」

---

## 四、页面件新增

| 类型 | 名称 | 说明 |
|---|---|---|
| 参数 | `SnBatchProgress` | `DataType=C`、seq `11`、只读可见、标签 X=840 Y=5 / 控件 Y=22 宽 200 |
| 方法 | `SnBatchPause` | seq `16`、可见按钮、`SQLDoTxn` 留空（逻辑在客户端脚本）、UIStyle `LocationX|395 LocationY|58` 宽 120（与「选择Excel」X=5 /「批量查询」X=135 /「导出」X=265 同一行） |
| SysText | `SnBatchProgress` → 查询进度；`SnBatchPause` → 暂停/继续 | |

回退脚本 `sn_batch_query_page.rollback.sql` 已补删 `SnBatchProgress` 参数行。

---

## 五、离线编译：✅ 已通过（2026-12-04）

```bash
cp tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/ObjectScript.cs var/tmp_compile4/
cd var/tmp_compile4 && /c/Windows/Microsoft.NET/Framework64/v4.0.30319/csc.exe @build.rsp   # 零错误零警告
```

`build.rsp` 引用客户端真 DLL（`Infragistics2.Win.v9.1.dll` 基程序集、`OrBitScript.dll`、`Microsoft.Office.Interop.Excel.dll` 等）。含暂停/续跑改动的版本**编译零错误**。

**编译通过 ≠ 已部署**（当时）。2026-12-04 已按下面两条部署到正式库并回读核验；测试库**不要**跟着开跨库。命令留档：

```bash
# 1) 页面件（暂停按钮坐标）
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/proc_sql.ps1 -Env zongzhuang-mes-prod -Action put \
  -File tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/sn_batch_query_page.sql
# 2) 客户端脚本（暂停分发 + 续跑）
powershell -NoProfile -ExecutionPolicy Bypass -File var/tmp_sn_script_load.ps1 -Env zongzhuang-mes-prod
```

---

## 六、测试步骤

```sql
-- 1) 开三站总闸（当前是「深圳」，我测完关回去了）
UPDATE dbo.SysParameter
SET    ParameterValue = N'深圳,越南,墨西哥'
WHERE  ParameterName = N'[SN Batch Query Sites]';
```

2. 客户端重新登入 → B.Inquiry → TV 品质查询 → 打开「SN批量查询MES并回填Excel」
3. 选 `sample/sample_sn_100.xlsx`（100 条全在深圳，能验证「越南/墨西哥少查」）
4. 勾三个站 → 点【批量查询】
5. 看：进度是否每批更新、网格是否累计（不只剩最后一批）、点【暂停/继续】能否停住
6. 失败时查日志：

```sql
SELECT TOP 10 StepCode, Message, ErrNumber, ErrLine, ErrMessage, ParamBrief, CreateDate
FROM   dbo.SqlProcedureIssueLog WITH(NOLOCK)
WHERE  ProcName = N'SnBatchQueryDoMethod'
ORDER BY CreateDate DESC;
```

---

## 七、待确认 / 未完成

1. ~~客户端脚本未编译~~ —— ✅ 2026-12-04 编译零错误。
2. ~~正式库未部署本轮改动~~ —— ✅ 2026-12-04 已部署并回读核验（7 个方法、`SnBatchPause` 可见带坐标、ObjectScript 32695 字符）。
3. ~~客户端实测未做~~ —— ✅ **2026-12-04 用户实测通过**（进度、暂停/续跑、累积、中文表头）；实测期间服务端零报错。
4. **「同 SN 多库命中」口径** —— 2026-12-04 用户确认：**仅首次命中**（深圳优先，只显示一个站点），无需改。
5. **跨库工作量优化效果未实测** —— 需要一批「大部分在深圳」的 SN 看越南/墨西哥实际少查多少。`sample/sample_sn_100.xlsx`（`LMC1V1JA3400001`~`0100`，100 条深圳）是现成的候选，**没有重新生成/核对新 Excel**。
6. **跨站总闸** —— 正式库已开 `深圳,越南,墨西哥`；**测试库保持 `深圳`，不要开**（测试库没有越南/墨西哥链接服务器，开了必失败）。改总闸用 `var/tmp_sn_siteconfig.ps1 -Env <env> -Value <值>`，不给 `-Value` 只读。
7. ~~测试库 `zongzhuang-mes-test` 未同步~~ —— ✅ 2026-12-04 已同步（过程 / 页面件 / ObjectScript 36021 字符），总闸 `深圳`，跨站保持关闭（勾选框与总闸取交集，不发跨库 SQL）。
8. ~~远端过程归属~~ —— **已确认（2026-12-04）：三个库都由 OrBit 侧维护，不分地区**，`SnBatchQuery_Remote` 长期留在越南/墨西哥库。
9. **`SnBatchPause` 按钮坐标未在客户端确认** —— 给了 `X=395 Y=58` 宽 120，和其它三个按钮同一行；实际渲染位置要客户端看一眼，偏了再调。
