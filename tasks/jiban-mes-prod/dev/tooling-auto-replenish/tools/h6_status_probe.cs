using System;
using System.Collections.Generic;
using System.Data;
using System.Reflection;

// 统计：有生产数量的行里，总产列(K=11)的取值分布；以及状态异常行在日期列上的贡献
class H6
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

        DataTable dt = (DataTable)mRead.Invoke(inst, new object[] { file, "正表" });
        int hr = (int)mHeader.Invoke(null, new object[] { dt });
        int cPrd = (int)mHeaderCol.Invoke(null, new object[] { dt, hr, "品号" });
        int dr = (int)mDateRow.Invoke(null, new object[] { dt, hr, cPrd });

        Dictionary<string, int> statusCount = new Dictionary<string, int>();
        Dictionary<string, int> statusCells = new Dictionary<string, int>();
        for (int r = hr + 1; r <= dt.Rows.Count; r++)
        {
            string prd = (string)mGetText.Invoke(null, new object[] { dt, r, cPrd });
            if (prd == "") continue;
            string st = (string)mGetText.Invoke(null, new object[] { dt, r, 11 });
            int cells = 0;
            for (int c = 26; c <= 65; c++)
            {
                object qv = mGetCell.Invoke(null, new object[] { dt, r, c });
                if (qv == null) continue;
                double q;
                if (!double.TryParse(Convert.ToString(qv), System.Globalization.NumberStyles.Any,
                        System.Globalization.CultureInfo.InvariantCulture, out q)) continue;
                if (q > 0) cells++;
            }
            if (cells == 0) continue;
            if (!statusCount.ContainsKey(st)) { statusCount[st] = 0; statusCells[st] = 0; }
            statusCount[st]++;
            statusCells[st] += cells;
        }
        Console.WriteLine("总产列取值 -> 有生产数量的行数 / 这些行在日期列上的数量个数合计");
        List<KeyValuePair<string, int>> list = new List<KeyValuePair<string, int>>(statusCount);
        list.Sort(delegate(KeyValuePair<string, int> a, KeyValuePair<string, int> b) { return b.Value.CompareTo(a.Value); });
        for (int i = 0; i < list.Count && i < 25; i++)
            Console.WriteLine("  [" + list[i].Key + "] 行数=" + list[i].Value + " 数量格=" + statusCells[list[i].Key]);
    }
}
