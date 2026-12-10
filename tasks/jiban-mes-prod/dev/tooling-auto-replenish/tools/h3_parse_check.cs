using System;
using System.Collections;
using System.Collections.Generic;
using System.Data;
using System.Reflection;

// 回归：正表解析
//  - 日期列：全部 → 第一轮星期一到星期日（11/9~11/15）
//  - 有效日期：列下面有生产数量（>0）
//  - 计划行数：品号/线别/工单号/订单号 + 数量
class H3
{
    static void Main(string[] args)
    {
        string dir = @"C:\OrBit Systems MOM\OrBit-Browser+\";
        AppDomain.CurrentDomain.AssemblyResolve += delegate(object s, ResolveEventArgs e)
        {
            string n = new AssemblyName(e.Name).Name;
            string p = System.IO.Path.Combine(dir, n + ".dll");
            if (System.IO.File.Exists(p)) { try { return Assembly.LoadFrom(p); } catch { } }
            return null;
        };
        Console.OutputEncoding = System.Text.Encoding.UTF8;
        string file = args[0];
        string dll = args[1];

        Assembly asm = Assembly.LoadFrom(dll);
        Type t = asm.GetType("ScriptProj.OrBitClass");
        object inst = Activator.CreateInstance(t);
        BindingFlags bf = BindingFlags.NonPublic | BindingFlags.Static | BindingFlags.Instance;

        MethodInfo mReadBest = t.GetMethod("ReadTargetSheet", bf);
        MethodInfo mHeader = t.GetMethod("FindHeaderRow", bf);
        MethodInfo mHeaderCol = t.GetMethod("FindHeaderCol", bf);
        MethodInfo mDateRow = t.GetMethod("FindDateRow", bf);
        MethodInfo mCols = t.GetMethod("BuildDateCols", bf);
        MethodInfo mFirstWeek = t.GetMethod("FirstWeekDates", bf);
        MethodInfo mFilter = t.GetMethod("FilterDatesWithProduction", bf);
        MethodInfo mGetText = t.GetMethod("GetText", bf);
        MethodInfo mGetCell = t.GetMethod("GetCell", bf);
        MethodInfo mReadBatch = t.GetMethod("ReadBatchNo", bf);

        DataTable dt = (DataTable)mReadBest.Invoke(inst, new object[] { file, "正表" });
        if (dt == null) { Console.WriteLine("读不到 sheet"); return; }

        int hr = (int)mHeader.Invoke(null, new object[] { dt });
        int cPrd = (int)mHeaderCol.Invoke(null, new object[] { dt, hr, "品号" });
        int cLine = (int)mHeaderCol.Invoke(null, new object[] { dt, hr, "线别" });
        int cMo = (int)mHeaderCol.Invoke(null, new object[] { dt, hr, "工单号" });
        int cOrder = (int)mHeaderCol.Invoke(null, new object[] { dt, hr, "订单号" });
        string batch = (string)mReadBatch.Invoke(null, new object[] { dt, hr });
        int dr = (int)mDateRow.Invoke(null, new object[] { dt, hr, cPrd });
        var allCols = (System.Collections.IDictionary)mCols.Invoke(null, new object[] { dt, dr });
        var dateCols = (System.Collections.IDictionary)mFirstWeek.Invoke(null, new object[] { allCols });
        var validDates = (System.Collections.IDictionary)mFilter.Invoke(null, new object[] { dt, hr, cPrd, dateCols });

        Console.WriteLine("sheet 行数=" + dt.Rows.Count + " 列数=" + dt.Columns.Count);
        Console.WriteLine("表头行=" + hr + " 品号列=" + cPrd + " 线别列=" + cLine + " 工单号列=" + cMo + " 订单号列=" + cOrder);
        Console.WriteLine("批次号(制表日期)=" + batch + " 日期行=" + dr);
        Console.WriteLine("全部日期列=" + allCols.Count + " → 第一轮星期一到星期日=" + dateCols.Count);

        List<string> drop = new List<string>();
        foreach (object key in dateCols.Keys)
        {
            if (!validDates.Contains(key))
                drop.Add(Convert.ToString(dateCols[key]));
        }
        Console.WriteLine("有效日期（有生产数量）=" + validDates.Count + (drop.Count > 0 ? " 无效=" + string.Join(",", drop.ToArray()) : ""));

        int rows = 0;
        int badQty = 0;
        List<string> sample = new List<string>();
        foreach (DictionaryEntry kv in dateCols)
        {
            int c = (int)kv.Key;
            string planDate = Convert.ToString(kv.Value);
            for (int r = hr + 1; r <= dt.Rows.Count; r++)
            {
                string prd = (string)mGetText.Invoke(null, new object[] { dt, r, cPrd });
                if (prd == "") continue;
                object qv = mGetCell.Invoke(null, new object[] { dt, r, c });
                if (qv == null) continue;
                double qty;
                if (!double.TryParse(Convert.ToString(qv), out qty)) { badQty++; continue; }
                if (qty <= 0) continue;
                rows++;
                if (sample.Count < 5)
                {
                    string line = (string)mGetText.Invoke(null, new object[] { dt, r, cLine });
                    string mo = (string)mGetText.Invoke(null, new object[] { dt, r, cMo });
                    string order = (string)mGetText.Invoke(null, new object[] { dt, r, cOrder });
                    sample.Add(planDate + " | 线=" + line + " | 工单=" + mo + " | 订单=" + order + " | 品号=" + prd + " | 量=" + qty);
                }
            }
        }
        Console.WriteLine("解析出计划行数 = " + rows + "（数量列非数字而跳过的单元格 " + badQty + " 个）");
        foreach (string s in sample) Console.WriteLine("  样例 " + s);
    }
}
