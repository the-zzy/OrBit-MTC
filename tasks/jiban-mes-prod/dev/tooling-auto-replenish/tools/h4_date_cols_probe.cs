using System;
using System.Collections;
using System.Collections.Generic;
using System.Data;
using System.Reflection;

// 逐个日期列看内容：非空/正数单元格数、最大值、前几条（工单号 + 数量）
// 用来核对「哪些日期列下面真的有生产数量」
class H4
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
        MethodInfo mCols = t.GetMethod("BuildDateCols", bf);
        MethodInfo mGetText = t.GetMethod("GetText", bf);
        MethodInfo mGetCell = t.GetMethod("GetCell", bf);
        MethodInfo mFilter = t.GetMethod("FilterDatesWithProduction", bf);

        DataTable dt = (DataTable)mRead.Invoke(inst, new object[] { file, "正表" });
        int hr = (int)mHeader.Invoke(null, new object[] { dt });
        int cPrd = (int)mHeaderCol.Invoke(null, new object[] { dt, hr, "品号" });
        int cMo = (int)mHeaderCol.Invoke(null, new object[] { dt, hr, "工单号" });
        int dr = (int)mDateRow.Invoke(null, new object[] { dt, hr, cPrd });
        IDictionary dateCols = (IDictionary)mCols.Invoke(null, new object[] { dt, dr });
        IDictionary valid = (IDictionary)mFilter.Invoke(null, new object[] { dt, hr, cPrd, dateCols });

        List<int> cols = new List<int>();
        foreach (object k in dateCols.Keys) cols.Add((int)k);
        cols.Sort();

        foreach (int c in cols)
        {
            string ds = Convert.ToString(dateCols[c]);
            int nonEmpty = 0, positive = 0, zero = 0, bad = 0;
            double max = 0;
            List<string> sample = new List<string>();
            for (int r = hr + 1; r <= dt.Rows.Count; r++)
            {
                string prd = (string)mGetText.Invoke(null, new object[] { dt, r, cPrd });
                if (prd == "") continue;
                object qv = mGetCell.Invoke(null, new object[] { dt, r, c });
                if (qv == null) continue;
                double q;
                if (!double.TryParse(Convert.ToString(qv), System.Globalization.NumberStyles.Any,
                        System.Globalization.CultureInfo.InvariantCulture, out q))
                { bad++; continue; }
                nonEmpty++;
                if (q > 0)
                {
                    positive++;
                    if (q > max) max = q;
                    if (sample.Count < 3)
                        sample.Add((string)mGetText.Invoke(null, new object[] { dt, r, cMo }) + "=" + q);
                }
                else zero++;
            }
            Console.WriteLine(ds + (valid.Contains(c) ? " [有效]" : " [无效]")
                + " 列=" + c + " 名=" + dt.Columns[c - 1].ColumnName
                + " r3=[" + (string)mGetText.Invoke(null, new object[] { dt, dr, c }) + "]"
                + " r4=[" + (string)mGetText.Invoke(null, new object[] { dt, dr + 1, c }) + "]"
                + " r5=[" + (string)mGetText.Invoke(null, new object[] { dt, hr, c }) + "]"
                + " 非空=" + nonEmpty + " 正数=" + positive + " 零=" + zero + " 非数字=" + bad
                + " 最大=" + max + " 样例=" + string.Join(",", sample.ToArray()));
        }
    }
}
