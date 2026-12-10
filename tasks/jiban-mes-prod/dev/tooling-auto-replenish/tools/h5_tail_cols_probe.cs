using System;
using System.Collections.Generic;
using System.Data;
using System.Reflection;

class H5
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

        int[] cols = new int[] { 59, 62, 65 };
        string[] names = new string[] { "12/12", "12/15", "12/18" };
        for (int k = 0; k < cols.Length; k++)
        {
            int c = cols[k];
            Console.WriteLine("=== " + names[k] + " 列 " + c + " r3=" + (string)mGetText.Invoke(null, new object[] { dt, dr, c }) + " ===");
            List<int> rowNums = new List<int>();
            int shown = 0;
            for (int r = hr + 1; r <= dt.Rows.Count; r++)
            {
                object qv = mGetCell.Invoke(null, new object[] { dt, r, c });
                if (qv == null) continue;
                double q;
                if (!double.TryParse(Convert.ToString(qv), System.Globalization.NumberStyles.Any,
                        System.Globalization.CultureInfo.InvariantCulture, out q)) continue;
                if (q <= 0) continue;
                rowNums.Add(r);
                if (shown < 5)
                {
                    shown++;
                    Console.WriteLine("  行" + r
                        + " 品号=" + (string)mGetText.Invoke(null, new object[] { dt, r, 5 })
                        + " 线别=" + (string)mGetText.Invoke(null, new object[] { dt, r, 6 })
                        + " 工单=" + (string)mGetText.Invoke(null, new object[] { dt, r, 7 })
                        + " 机型=" + (string)mGetText.Invoke(null, new object[] { dt, r, 10 })
                        + " 总产=" + (string)mGetText.Invoke(null, new object[] { dt, r, 11 })
                        + " 批量=" + (string)mGetText.Invoke(null, new object[] { dt, r, 12 })
                        + " 未接单=" + (string)mGetText.Invoke(null, new object[] { dt, r, 13 })
                        + " 本列=" + q);
                }
            }
            Console.WriteLine("  有数量的行数=" + rowNums.Count + (rowNums.Count > 0 ? " 行号=" + rowNums[0] + ".." + rowNums[rowNums.Count - 1] : ""));
        }
    }
}
