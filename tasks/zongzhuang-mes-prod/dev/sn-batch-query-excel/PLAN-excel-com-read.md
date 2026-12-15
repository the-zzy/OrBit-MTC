# SNBQ 读 Excel 改走 Excel COM —— 方案（2026-12-14）

## 目标

去掉 `Microsoft.ACE.OLEDB.12.0`（以及 `.xls` 用的 `Jet.OLEDB.4.0`）这条现场硬依赖，
读取 Excel 改用脚本**已经引用**的 `Microsoft.Office.Interop.Excel`（回填那半段本来就在用它）。

改完现场不需要装任何 Access 引擎/驱动，只要求本机有 Microsoft Excel —— 而这个功能原本就必须有
（导出回填走 `new Excel.Application()`，没 Excel 那个按钮也点不了）。

## 契约（关键：调用方零改动）

`ReadExcelData(string fileUrl, string sheetName)` 签名与返回值不变：

- 返回 `DataSet`，内含**一张** `DataTable`；
- 列名 `F1..Fn`，n 是 **Excel 绝对列号（1 基）**；
- 行 = 工作表第 1 行到最后一个非空行，**不跳过表头**（复刻 `HDR=NO` 语义）；
- 单元格值 = 显示文本（数字不使用科学计数法，日期转 `yyyy-MM-dd HH:mm:ss`）。

因此 `SnBatchQueryStart` 里的表头定位、`snColName.Substring(1)` 取列号、
`SnBatchColIndex` 写回，全部不用改；导出回填段（`ObjectScript.cs:745`）也不用改。

附带修掉的老坑：OleDb 读 xlsx 会**省略空列**导致列号错位（`README-fix-2026-12-04.md` 记过），
按绝对列号命名后天然对齐；`UsedRange.Value2` 也不受列宽影响，不会出现 `###`。

## 改动清单

| 位置 | 动作 |
|---|---|
| `ObjectScript.cs:1048-1097` `ReadExcelData` | 整段替换 |
| `ObjectScript.cs` 新增 `ToCellText` / `IsEmptyRow` | 两个静态 helper |
| `ObjectScript.cs:4` `using System.Data.OleDb;` | 删除（已无引用） |
| 调用方 `SnBatchQueryStart`、`SnBatchExportExcel` | 不动 |
| 文件选择框 `dlg.Filter`（`:213`） | 可选加 `*.xlsb`，COM 能读 |

## 新实现

```csharp
/* ---------- 读 Excel（首个工作表）：走 Excel COM，不依赖 ACE 引擎 ---------- */
/* 契约与旧 OleDb 版一致：列名 F{绝对列号}，F1 起，行含表头，值为显示文本。
 * 这样 SnBatchQueryStart 的 Substring(1) 取列号、SnBatchColIndex 回填都不用改。 */
private DataSet ReadExcelData(string fileUrl, string sheetName)
{
    DataSet ds = new DataSet();
    Excel.Application excel = null;
    Excel.Workbook book = null;
    Excel.Worksheet sheet = null;

    try
    {
        try
        {
            excel = new Excel.Application();
        }
        catch (Exception ex0)
        {
            MessageBox.Show("本机没有可用的 Microsoft Excel，读不了 Excel 文件。\r\n"
                          + "（本功能读写 Excel 都用本机 Excel，不需要装 Access 数据库引擎）\r\n\r\n"
                          + ex0.Message, Scripter.PlugInCommand);
            return ds;
        }

        excel.Visible = false;
        excel.DisplayAlerts = false;
        excel.ScreenUpdating = false;

        try
        {
            /* 单参数调用与导出段保持一致：客户端那份旧 PIA 认不到 Missing/可选参数 */
            book = excel.Workbooks.Open(fileUrl);
        }
        catch (Exception ex1)
        {
            MessageBox.Show("Excel 打不开这个文件，可能正被 Excel 打开着，关掉后重试：\r\n"
                          + fileUrl + "\r\n\r\n" + ex1.Message, Scripter.PlugInCommand);
            return ds;
        }

        if (book == null || book.Worksheets.Count < 1)
        {
            MessageBox.Show("Excel 里没有工作表！", Scripter.PlugInCommand);
            return ds;
        }

        /* 与导出回填一致：固定第一个工作表（sheetName 保留在签名里，暂不使用） */
        sheet = book.Worksheets[1] as Excel.Worksheet;
        if (sheet == null)
        {
            MessageBox.Show("Excel 打不开工作表！", Scripter.PlugInCommand);
            return ds;
        }

        Excel.Range used = sheet.UsedRange;
        int firstCol = used.Column;
        int colCount = used.Columns.Count;
        int rowCount = used.Rows.Count;

        /* 一次 COM 调用把整块取回来，比逐格读快两个数量级 */
        object raw = used.Value2;
        object[,] vals = raw as object[,];
        if (vals == null)
        {
            /* 只有一格的工作表，Value2 不返回二维数组 */
            vals = new object[2, 2];
            vals[1, 1] = raw;
            rowCount = 1;
            colCount = 1;
        }

        DataTable dt = new DataTable();
        for (int c = 0; c < colCount; c++)
        {
            /* 绝对列号：F1 就是 Excel 的 A 列 */
            dt.Columns.Add("F" + (firstCol + c), typeof(string));
        }

        /* UsedRange 尾部常带一大片空白行（格式残留），从后往前砍掉 */
        int lastRow = rowCount;
        while (lastRow > 0 && IsEmptyRow(vals, lastRow, colCount))
            lastRow--;

        for (int r = 0; r < lastRow; r++)
        {
            DataRow dr = dt.NewRow();
            for (int c = 0; c < colCount; c++)
            {
                /* Value2 返回的数组是 1 基 */
                dr[c] = ToCellText(vals[r + 1, c + 1]);
            }
            dt.Rows.Add(dr);
        }

        ds.Tables.Add(dt);
    }
    catch (Exception ex)
    {
        MessageBox.Show("读 Excel 失败：" + ex.Message, Scripter.PlugInCommand);
    }
    finally
    {
        /* 一定要关干净，否则客户端进程里会留一个看不见的 EXCEL.EXE */
        try { if (book != null) book.Close(false); } catch { }
        try { if (excel != null) excel.Quit(); } catch { }
        try { if (sheet != null) System.Runtime.InteropServices.Marshal.FinalReleaseComObject(sheet); } catch { }
        try { if (book != null) System.Runtime.InteropServices.Marshal.FinalReleaseComObject(book); } catch { }
        try { if (excel != null) System.Runtime.InteropServices.Marshal.FinalReleaseComObject(excel); } catch { }
    }

    return ds;
}

/* Value2 → 文本：数值型条码不能变成 2.01E+15 */
private static string ToCellText(object v)
{
    if (v == null || v is DBNull)
        return "";
    if (v is string)
        return ((string)v).Trim();
    if (v is double || v is float || v is decimal)
    {
        double d = Convert.ToDouble(v);
        if (Math.Abs(d - Math.Round(d)) < 1e-9 && Math.Abs(d) < 1e15)
            return Math.Round(d).ToString("0");
        return d.ToString("R");
    }
    if (v is DateTime)
        return ((DateTime)v).ToString("yyyy-MM-dd HH:mm:ss");
    return Convert.ToString(v).Trim();
}

/* 判断 UsedRange 里的某一行是不是全空（rowNo 为 1 基） */
private static bool IsEmptyRow(object[,] vals, int rowNo, int colCount)
{
    for (int c = 1; c <= colCount; c++)
    {
        if (!String.IsNullOrEmpty(ToCellText(vals[rowNo, c])))
            return false;
    }
    return true;
}
```

## 与旧实现的行为差异（须知）

| 项 | 旧（OleDb） | 新（COM） |
|---|---|---|
| 现场依赖 | ACE 12.0（+ Jet 4.0 读 .xls） | 本机 Excel |
| 空列 | 被省略 → 列号错位 | 保留，列号 = 绝对列号 |
| 表头识别 | 靠 `HDR=NO` + 前 20 行扫 | 同（数据全量读回后扫） |
| 列宽影响 | 无 | 无（用 Value2，不用 Text） |
| 速度 | 快（几百毫秒） | 打开文件占大头，5000 行 × 20 列约 1-3 秒 |
| 界面 | 不卡 | 读的时候界面会停一下（无进度条） |
| `.xls` | Jet 通道 | 同一个通道，支持 |

## 风险与对策

1. **Excel 未安装 / 只有 WPS**：`new Excel.Application()` 抛 `REGDB_E_CLASSNOTREG` → 已给明确文案，不会再冒出 ACE 报错。WPS 没有 `Excel.Application`，只能装 Office。
2. **文件正被用户打开**：`Workbooks.Open` 可能弹只读提示或抛错，`DisplayAlerts=false` 挡掉提示，异常已转成「关掉后重试」。
3. **残留 EXCEL.EXE**：`finally` 里 `Close(false)` + `Quit()` + `FinalReleaseComObject`。禁止用 `Process.Kill` 杀（会误杀用户自己开的 Excel）。
4. **超过 15 位的数值 SN**：用户把 SN 存成数值时 Excel 自身已丢精度（显示 2.01E+19），读什么都救不回来 → 文档要求 SN 列设文本格式（导出回填段本来就是 `NumberFormat="@"`）。
5. **非交互会话**（服务/计划任务里跑）：COM 起不来。客户端是桌面程序，正常场景没问题。
6. **性能**：读一次比 OleDb 慢，但只在点【批量查询】时发生一次；分页/暂停那套逻辑不涉及读文件。

## 回归用例

1. 表头在第 5 行、前几行是标题/日期的老表 → 找到 SN 列，`SnBatchColIndex` 等于真实列号 - 1。
2. 表里包含空列 → 回填列不与 SN 列错位。
3. `.xls` 文件 → 能读（不再走 Jet）。
4. 文件正被 Excel 打开 → 提示明确，不崩。
5. 没装 Excel 的机器 → 提示「本机没有可用的 Microsoft Excel」。
6. 三站全勾 / 只勾越南 / 只勾深圳 / 只勾墨西哥 四组端到端（对齐 `FIX-MX-LOTSN.md` 的回归口径）。
7. 5000 行表：计时 + 确认界面只停一次。

## 部署步骤

1. 替换 `ObjectScript.cs` 的 `ReadExcelData`，加两个 helper，删 `using System.Data.OleDb;`。
2. 用客户端目录 DLL 离线编译（`Microsoft.Office.Interop.Excel.dll` + `Infragistics4.*.v16.2.dll`），要求 exit 0。
3. 重新生成 `deploy_objectscript.sql`（单引号双写）与 `deploy/03_object_script.sql`。
4. **先备份线上脚本**：`SELECT ObjectScript FROM dbo.MESTxnObject WHERE MESTxnObjectName=N'SnBatchQuery'`（当前在线 39509 字符）另存到 `tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/backup/`。
5. 写总装正式库 `OrBitXIZC @ 172.16.8.31` 的 `MESTxnObject.ObjectScript`——**正式库写操作，需管理员确认后执行**。
6. 现场不需要装驱动；只需确认机器有 Excel。
7. 回滚 = 用第 4 步的备份再写回去。

## 未解决/待确认

- 现场那台机器是否装了 Microsoft Excel（不是 WPS）。没装则此方案不成立，退回「装 32 位 ACE 2010」或「纯托管解 xlsx」。
- 是否需要保留 `.xls` 支持：保留即可，COM 通吃；若想强制 xlsx，可在选文件时挡掉。