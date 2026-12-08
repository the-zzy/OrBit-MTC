using System;
using System.Data;
using System.Data.OleDb;
using System.IO;
using System.Reflection;

class Harness
{
    static string ClientDir = @"C:\OrBit Systems MOM\OrBit-Browser+\";

    static void Main(string[] args)
    {
        AppDomain.CurrentDomain.AssemblyResolve += delegate(object s, ResolveEventArgs e)
        {
            string n = new AssemblyName(e.Name).Name;
            string p = Path.Combine(ClientDir, n + ".dll");
            if (File.Exists(p)) { try { return Assembly.LoadFrom(p); } catch { } }
            return null;
        };
        Console.OutputEncoding = System.Text.Encoding.UTF8;
        string file = args[0];
        string dll = args[1];


        Console.WriteLine("=== 0. 直接 SELECT * FROM [整表名] 对照 ===");
        foreach (string nm in new string[] { "正表$", "已完工$" })
        {
            DataTable raw = null;
            try
            {
                using (OleDbConnection c2 = new OleDbConnection("Provider=Microsoft.ACE.OLEDB.12.0;Data Source=\"" + file + "\";Extended Properties=\"Excel 12.0 Xml;HDR=NO;IMEX=1\";"))
                {
                    c2.Open();
                    OleDbDataAdapter ad2 = new OleDbDataAdapter("SELECT * FROM [" + nm + "]", c2);
                    raw = new DataTable();
                    ad2.Fill(raw);
                }
            }
            catch (Exception ex) { Console.WriteLine("  [" + nm + "] 直读失败: " + ex.Message); }
            if (raw == null) continue;
            int hr0 = (int)mHeader.Invoke(null, new object[] { raw });
            int dr0 = -1; int c0 = 0; string rg = "";
            if (hr0 > 0)
            {
                MethodInfo mc0 = t.GetMethod("FindHeaderCol", BindingFlags.NonPublic | BindingFlags.Static);
                int cp0 = (int)mc0.Invoke(null, new object[] { raw, hr0, "品号" });
                dr0 = (int)mDate.Invoke(null, new object[] { raw, hr0, cp0 });
                if (dr0 > 0)
                {
                    System.Collections.IDictionary mp0 = (System.Collections.IDictionary)mCols.Invoke(null, new object[] { raw, dr0 });
                    c0 = mp0.Count;
                    foreach (System.Collections.DictionaryEntry kv in mp0) { string vv = Convert.ToString(kv.Value); if (rg == "") rg = vv; else rg = rg + " ~ " + vv; }
                }
            }
            Console.WriteLine("  [" + nm + "] rows=" + raw.Rows.Count + " cols=" + raw.Columns.Count
                + " headerRow=" + hr0 + " dateRow=" + dr0 + " dateCols=" + c0 + " range=" + rg);
            for (int rr = 1; rr <= 5; rr++) Console.WriteLine("        r" + rr + ": " + Preview(raw, rr));
        }

        Console.WriteLine("=== 1. ACE schema TABLE_NAME 原样 ===");
        ListSheetNames(file).ForEach(delegate(string n) { Console.WriteLine("   [" + n + "]  endsWith$=" + n.EndsWith("$")); });

        Console.WriteLine("=== 2. 逐个 sheet 用 v2 的定位逻辑跑 ===");
        Assembly asm = Assembly.LoadFrom(dll);
        Type t = asm.GetType("ScriptProj.OrBitClass");
        object inst = Activator.CreateInstance(t);
        MethodInfo mRead = t.GetMethod("ReadBestSheet", BindingFlags.NonPublic | BindingFlags.Instance);
        MethodInfo mHeader = t.GetMethod("FindHeaderRow", BindingFlags.NonPublic | BindingFlags.Static);
        MethodInfo mDate = t.GetMethod("FindDateRow", BindingFlags.NonPublic | BindingFlags.Static);
        MethodInfo mCols = t.GetMethod("BuildDateCols", BindingFlags.NonPublic | BindingFlags.Static);
        MethodInfo mReadByName = t.GetMethod("ReadSheetByName", BindingFlags.NonPublic | BindingFlags.Instance);

        foreach (string nm in ListSheetNames(file))
        {
            DataTable dt = (DataTable)mReadByName.Invoke(inst, new object[] { file, nm });
            if (dt == null || dt.Rows.Count == 0) { Console.WriteLine("  [" + nm + "] 读不到"); continue; }
            int hr = (int)mHeader.Invoke(null, new object[] { dt });
            int dr = -1; int cols = 0; string rng = "";
            if (hr > 0)
            {
                MethodInfo mCol = t.GetMethod("FindHeaderCol", BindingFlags.NonPublic | BindingFlags.Static);
                int cp = (int)mCol.Invoke(null, new object[] { dt, hr, "品号" });
                dr = (int)mDate.Invoke(null, new object[] { dt, hr, cp });
                if (dr > 0)
                {
                    System.Collections.IDictionary map = (System.Collections.IDictionary)mCols.Invoke(null, new object[] { dt, dr });
                    cols = map.Count;
                    foreach (System.Collections.DictionaryEntry kv in map)
                    {
                        string v = Convert.ToString(kv.Value);
                        if (rng == "") rng = v;
                        else rng = rng + " ~ " + v;
                    }
                }
            }
            Console.WriteLine("  [" + nm + "] rows=" + dt.Rows.Count + " cols=" + dt.Columns.Count
                + " headerRow=" + hr + " dateRow=" + dr + " dateCols=" + cols + " range=" + rng
                + "  r1=" + Preview(dt));
        }

        Console.WriteLine("=== 3. v2 ReadBestSheet 最终选中 ===");
        DataTable best = (DataTable)mRead.Invoke(inst, new object[] { file, "正表" });
        if (best == null) Console.WriteLine("   null");
        else
        {
            int hr = (int)mHeader.Invoke(null, new object[] { best });
            Console.WriteLine("   headerRow=" + hr + "  r1=" + Preview(best));
        }
    }

    static string Preview(DataTable dt) { return Preview(dt, 1); }
    static string Preview(DataTable dt, int row)
    {
        System.Text.StringBuilder sb = new System.Text.StringBuilder();
        for (int c = 1; c <= dt.Columns.Count && c <= 8; c++)
        {
            object v = dt.Rows[row - 1][dt.Columns["F" + c].Ordinal];
            sb.Append(c).Append("=").Append(v == null ? "" : Convert.ToString(v)).Append(" ");
        }
        return sb.ToString();
    }

    static System.Collections.Generic.List<string> ListSheetNames(string fileUrl)
    {
        System.Collections.Generic.List<string> names = new System.Collections.Generic.List<string>();
        string ext = Path.GetExtension(fileUrl).ToLower();
        string prov = ext == ".xls"
            ? "Provider=Microsoft.Jet.OLEDB.4.0;Data Source=\"{0}\";Extended Properties=\"Excel 8.0;HDR=NO;IMEX=1\";"
            : "Provider=Microsoft.ACE.OLEDB.12.0;Data Source=\"{0}\";Extended Properties=\"Excel 12.0 Xml;HDR=NO;IMEX=1\";";
        string connStr = String.Format(prov, fileUrl);
        using (OleDbConnection conn = new OleDbConnection(connStr))
        {
            conn.Open();
            DataTable sheets = conn.GetOleDbSchemaTable(OleDbSchemaGuid.Tables, null);
            for (int i = 0; i < sheets.Rows.Count; i++)
            {
                string nm = Convert.ToString(sheets.Rows[i]["TABLE_NAME"]);
                if (nm != null && !names.Contains(nm)) names.Add(nm);
            }
        }
        return names;
    }
}
