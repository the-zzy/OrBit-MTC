using System;
using System.Collections.Generic;
using System.Data;
using System.Reflection;

// 计划表是不是「按日期分块」排的：每个日期列的数量落在哪些行；一行里有没有多个日期列的数量
class H8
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
        MethodInfo mStop = t.GetMethod("IsStoppedRow", bf);

        DataTable dt = (DataTable)mRead.Invoke(inst, new object[] { file, "正表" });
        int hr = (int)mHeader.Invoke(null, new object[] { dt });
        int cPrd = (int)mHeaderCol.Invoke(null, new object[] { dt, hr, "品号" });
        int dr = (int)mDateRow.Invoke(null, new object[] { dt, hr, cPrd });
        var dc = (System.Collections.IDictionary)mCols.Invoke(null, new object[] { dt, dr });

        List<int> cols = new List<int>();
        Dictionary<int, string> cname = new Dictionary<int, string>();
        foreach (System.Collections.DictionaryEntry e in dc)
        { cols.Add((int)e.Key); cname[(int)e.Key] = Convert.ToString(e.Value); }
        cols.Sort();

        // 每个日期列：正数格的行范围 + 是否连续
        foreach (int c in cols)
        {
            List<int> rows = new List<int>();
            for (int r = hr + 1; r <= dt.Rows.Count; r++)
            {
                string prd = (string)mGetText.Invoke(null, new object[] { dt, r, cPrd });
                if (prd == "") continue;
                if ((bool)mStop.Invoke(null, new object[] { dt, r, 11, 13 })) continue;
                object qv = mGetCell.Invoke(null, new object[] { dt, r, c });
                if (qv == null) continue;
                double q;
                if (!double.TryParse(Convert.ToString(qv), System.Globalization.NumberStyles.Any,
                        System.Globalization.CultureInfo.InvariantCulture, out q)) continue;
                if (q > 0) rows.Add(r);
            }
            int gaps = 0;
            for (int i = 1; i < rows.Count; i++) if (rows[i] != rows[i - 1] + 1) gaps++;
            Console.WriteLine(cname[c] + " 列" + c + " 个数=" + rows.Count
                + " 行范围=" + (rows.Count > 0 ? rows[0] + ".." + rows[rows.Count - 1] : "-")
                + " 断点数=" + gaps);
        }

        // 一行里有几个日期列有数量
        int one = 0, multi = 0;
        List<string> multiSample = new List<string>();
        for (int r = hr + 1; r <= dt.Rows.Count; r++)
        {
            string prd = (string)mGetText.Invoke(null, new object[] { dt, r, cPrd });
            if (prd == "") continue;
            if ((bool)mStop.Invoke(null, new object[] { dt, r, 11, 13 })) continue;
            List<string> hit = new List<string>();
            foreach (int c in cols)
            {
                object qv = mGetCell.Invoke(null, new object[] { dt, r, c });
                if (qv == null) continue;
                double q;
                if (!double.TryParse(Convert.ToString(qv), System.Globalization.NumberStyles.Any,
                        System.Globalization.CultureInfo.InvariantCulture, out q)) continue;
                if (q > 0) hit.Add(cname[c]);
            }
            if (hit.Count == 0) continue;
            if (hit.Count == 1) one++;
            else
            {
                multi++;
                if (multiSample.Count < 8)
                    multiSample.Add("行" + r + "=" + string.Join("+", hit.ToArray()));
            }
        }
        Console.WriteLine("只有一个日期列有数量的行=" + one + " 多个日期列都有数量的行=" + multi);
        foreach (string s in multiSample) Console.WriteLine("  " + s);
    }

    static object dcDummy(object o) { return o; }
    static object dc0() { return new System.Collections.Hashtable(); }
}
