using System;
using System.Collections.Generic;
using System.Data;
using System.Reflection;

// 抽样：总产=暂停 / #N/A 的行，看它们的数量落在哪个日期列
class H7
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
        MethodInfo mRead = t.GetMethod("ReadTargetSheet", bf);
        MethodInfo mHeader = t.GetMethod("FindHeaderRow", bf);
        MethodInfo mHeaderCol = t.GetMethod("FindHeaderCol", bf);
        MethodInfo mDateRow = t.GetMethod("FindDateRow", bf);
        MethodInfo mGetText = t.GetMethod("GetText", bf);
        MethodInfo mGetCell = t.GetMethod("GetCell", bf);
        MethodInfo mCols = t.GetMethod("BuildDateCols", bf);

        DataTable dt = (DataTable)mRead.Invoke(inst, new object[] { file, "正表" });
        int hr = (int)mHeader.Invoke(null, new object[] { dt });
        int cPrd = (int)mHeaderCol.Invoke(null, new object[] { dt, hr, "品号" });
        int dr = (int)mDateRow.Invoke(null, new object[] { dt, hr, cPrd });
        var dateCols = (System.Collections.IDictionary)mCols.Invoke(null, new object[] { dt, dr });

        Dictionary<int, string> cols = new Dictionary<int, string>();
        foreach (System.Collections.DictionaryEntry e in dateCols)
            cols.Add((int)e.Key, Convert.ToString(e.Value));

        int shownNA = 0, shownStop = 0;
        for (int r = hr + 1; r <= dt.Rows.Count; r++)
        {
            string prd = (string)mGetText.Invoke(null, new object[] { dt, r, cPrd });
            if (prd == "") continue;
            string st = (string)mGetText.Invoke(null, new object[] { dt, r, 11 });
            bool isNA = st == "#N/A";
            bool isStop = st == "暂停";
            if (!isNA && !isStop) continue;
            List<string> cells = new List<string>();
            foreach (KeyValuePair<int, string> kv in cols)
            {
                object qv = mGetCell.Invoke(null, new object[] { dt, r, kv.Key });
                if (qv == null) continue;
                double q;
                if (!double.TryParse(Convert.ToString(qv), System.Globalization.NumberStyles.Any,
                        System.Globalization.CultureInfo.InvariantCulture, out q)) continue;
                if (q > 0) cells.Add(kv.Value + "=" + q);
            }
            if (cells.Count == 0) continue;
            if (isNA && shownNA >= 6) continue;
            if (isStop && shownStop >= 6) continue;
            if (isNA) shownNA++; else shownStop++;
            Console.WriteLine((isNA ? "[#N/A] " : "[暂停] ") + "行" + r
                + " 品号=" + prd
                + " 线别=" + (string)mGetText.Invoke(null, new object[] { dt, r, 6 })
                + " 工单=" + (string)mGetText.Invoke(null, new object[] { dt, r, 7 })
                + " 机型=" + (string)mGetText.Invoke(null, new object[] { dt, r, 10 })
                + " 总产=" + st
                + " 批量=" + (string)mGetText.Invoke(null, new object[] { dt, r, 12 })
                + " 未接单=" + (string)mGetText.Invoke(null, new object[] { dt, r, 13 })
                + " → " + string.Join(",", cells.ToArray()));
        }
    }
}
