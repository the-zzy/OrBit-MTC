using System;
using System.Collections;
using System.Collections.Generic;
using System.Data;
using System.Data.OleDb;
using System.IO;
using System.Reflection;

// 本地回归：用真文件跑 v2.1 的解析逻辑，输出解析出的计划行数与样例
class H3
{
    static string ClientDir = @"C:\OrBit Systems MOM\OrBit-Browser+\";

    static void Main(string[] args)
    {
        Console.OutputEncoding = System.Text.Encoding.UTF8;
        AppDomain.CurrentDomain.AssemblyResolve += delegate(object s, ResolveEventArgs e)
        {
            string n = new AssemblyName(e.Name).Name;
            string p = Path.Combine(ClientDir, n + ".dll");
            if (File.Exists(p)) { try { return Assembly.LoadFrom(p); } catch { } }
            return null;
        };
        string file = args[0];
        Assembly asm = Assembly.LoadFrom(args[1]);
        Type t = asm.GetType("ScriptProj.OrBitClass");
        object inst = Activator.CreateInstance(t);
        BindingFlags bf = BindingFlags.NonPublic | BindingFlags.Static | BindingFlags.Instance;

        MethodInfo mReadBest = t.GetMethod("ReadBestSheet", bf);
        MethodInfo mHeader = t.GetMethod("FindHeaderRow", bf);
        MethodInfo mHeaderCol = t.GetMethod("FindHeaderCol", bf);
        MethodInfo mDateRow = t.GetMethod("FindDateRow", bf);
        MethodInfo mCols = t.GetMethod("BuildDateCols", bf);
        MethodInfo mGetText = t.GetMethod("GetText", bf);
        MethodInfo mGetCell = t.GetMethod("GetCell", bf);
        MethodInfo mReadBatch = t.GetMethod("ReadBatchNo", bf);

        DataTable dt = (DataTable)mReadBest.Invoke(inst, new object[] { file, "正表" });
        if (dt == null) { Console.WriteLine("读不到 sheet"); return; }

        int hr = (int)mHeader.Invoke(null, new object[] { dt });
        int cPrd = (int)mHeaderCol.Invoke(null, new object[] { dt, hr, "品号" });
        int cLine = (int)mHeaderCol.Invoke(null, new object[] { dt, hr, "线别" });
        int cMo = (int)mHeaderCol.Invoke(null, new object[] { dt, hr, "工单号" });
        int cModel = (int)mHeaderCol.Invoke(null, new object[] { dt, hr, "机型" });
        string batch = (string)mReadBatch.Invoke(null, new object[] { dt, hr });
        int dr = (int)mDateRow.Invoke(null, new object[] { dt, hr, cPrd });
        IDictionary dateCols = (IDictionary)mCols.Invoke(null, new object[] { dt, dr });

        Console.WriteLine("sheet 行数=" + dt.Rows.Count + " 列数=" + dt.Columns.Count);
        Console.WriteLine("表头行=" + hr + " 品号列=" + cPrd + " 线别列=" + cLine + " 工单号列=" + cMo + " 机型列=" + cModel);
        Console.WriteLine("批次号(制表日期)=" + batch + " 日期行=" + dr + " 日期列数=" + dateCols.Count);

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
                    string model = (string)mGetText.Invoke(null, new object[] { dt, r, cModel });
                    sample.Add(planDate + " | 线=" + line + " | 工单=" + mo + " | 品号=" + prd + " | 机型=" + model + " | 量=" + qty);
                }
            }
        }
        Console.WriteLine("解析出计划行数 = " + rows + "（数量列非数字而跳过的单元格 " + badQty + " 个）");
        foreach (string s in sample) Console.WriteLine("  样例 " + s);
    }
}
