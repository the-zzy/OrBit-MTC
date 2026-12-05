/* ============================================================
 * 需求5：套模、工装数量自动补充及申请 —— 客户端脚本
 * 对象：ToolingPrepCheck（静态事务对象，PC 端）
 * 放到 MESTxnObject.ObjectScript（namespace ScriptProj / class OrBitClass）
 *
 * ⚠️ 本脚本**只负责两件事**：选择 Excel、解析正表、把计划导入服务端。
 *    核对（按天汇总 / 当天明细）由**方法行直接绑定服务端过程**完成，
 *    不走脚本 —— 客户端脚本编译环境不稳，能不依赖就不依赖。
 *
 *    按钮分工：
 *      ToolingSelectFile  选 Excel → 解析正表 → 生成 XML（存客户端内存）
 *      ImportPlan         导入落库（ToolingPlanImportDoMethod）→ 提示点【按天汇总】
 *      按天汇总           方法行绑定 ToolingPrepCheckDoMethod → 主网格
 *      当天明细           方法行绑定 ToolingPrepCheckDoMethod → 副网格
 *
 * Excel 结构（PMC「DIP-2车间生产计划表」正表）：
 *   表头行：含「品号 / 线别 / 工单号 / 机型」的那一行
 *   日期列：含「星期一/星期二…」的那一行 → 其上一行是日期序列号
 *   数据行：表头行之后
 *   ⚠️ 列一律按**表头文字**定位、日期列按**星期行**定位，取值按**列名**（F5…）。
 *      不用固定列号 —— OleDb 读 xlsx 会省略空列，固定列号会错位
 *      （2026-12-04 实例：按固定 Z/E/F/G/J 取，读到 3240 当成日期 → 1908-11-11）
 *   ⚠️ 读文件前先复制到纯 ASCII 临时目录 —— OleDb 连接串按 ANSI 解析，
 *      路径含中文会报「初始化字符串的格式不符合规范」
 *   ⚠️ 连接串一律用**双引号** —— 客户端会转义单引号，双引号不受影响
 *   ⚠️ C# 里禁用字符字面量（'0' 会被转义成 ''0'' → 编译器报「空字符」）
 * ⚠️ XML 元素名必须与服务端 ToolingPlanImportDoMethod 的解析完全一致：
 *      PlanDate / WorkcenterName / MOName / ProductName / ModelName / PlanQty
 * ============================================================ */
using System;
using System.Collections.Generic;
using System.Data;
using System.Data.OleDb;
using System.IO;
using System.Text.RegularExpressions;
using System.Windows.Forms;

namespace ScriptProj
{
    public class OrBitClass
    {
        /// <summary>
        /// MES事务插件接口全局对象
        /// </summary>
        public OrBitScript.OrBitAPI Scripter = new OrBitScript.OrBitAPI();

        private const string SHEET_NAME = "正表";

        /* 表头关键字 */
        private const string HEAD_PRD = "品号";
        private const string HEAD_LINE = "线别";
        private const string HEAD_MO = "工单号";
        private const string HEAD_MODEL = "机型";

        /* 导入批次号 = Excel 制表日期（同一批次重复导入幂等覆盖） */
        private static string _batchNo = "";
        /* Excel 解析出的 XML（只放目标日期那几行），放客户端内存，不经页面参数 */
        private static string _xmlData = "";

        public void ScriptLoad()
        {
        }

        public void ScriptUnLoad()
        {
        }

        public bool ScriptClosing()
        {
            return true;
        }

        public void TabActive()
        {
        }

        public void WinsocketMessage(string MsgString)
        {
        }

        public bool ButtonClickBefore(string ButtonName)
        {
            return true;
        }

        public void ButtonClick(string ButtonName)
        {
            try
            {
                if (ButtonName == "ToolingSelectFile")
                {
                    SelectFile();
                }
                else if (ButtonName == "ImportPlan")
                {
                    ImportPlan();
                }
            }
            catch (Exception ex)
            {
                MessageBox.Show(ex.Message, Scripter.PlugInCommand);
            }
        }

        /* ============================================================
         * 选 Excel：读正表 → 生成 XML
         * ============================================================ */
        private void SelectFile()
        {
            OpenFileDialog dlg = new OpenFileDialog();
            dlg.Filter = "文档(*.xls;*.xlsx)|*.xls;*.xlsx|所有文件(*.*)|*.*";
            dlg.RestoreDirectory = true;
            if (dlg.ShowDialog() != DialogResult.OK)
                return;
            if (String.IsNullOrEmpty(dlg.FileName))
                return;

            DataTable sheet = null;
            try
            {
                sheet = ReadSheet(dlg.FileName, SHEET_NAME);
            }
            catch (Exception ex)
            {
                MessageBox.Show("读 Excel 失败：" + ex.Message, Scripter.PlugInCommand);
                return;
            }
            if (sheet == null || sheet.Rows.Count < 3)
            {
                MessageBox.Show("Excel 里没读到「正表」的数据！", Scripter.PlugInCommand);
                return;
            }

            /* 1) 表头行：含 品号/线别/工单号 的那一行 */
            int headerRow = FindHeaderRow(sheet);
            if (headerRow <= 0)
            {
                MessageBox.Show("Excel 里没找到表头行（要同时有「品号」「线别」「工单号」），请确认是「DIP-2车间生产计划表」的正表！",
                                Scripter.PlugInCommand);
                return;
            }
            int colPrd = FindHeaderCol(sheet, headerRow, HEAD_PRD);
            int colLine = FindHeaderCol(sheet, headerRow, HEAD_LINE);
            int colMo = FindHeaderCol(sheet, headerRow, HEAD_MO);
            int colModel = FindHeaderCol(sheet, headerRow, HEAD_MODEL);
            if (colPrd <= 0 || colLine <= 0 || colMo <= 0)
            {
                MessageBox.Show("Excel 表头缺「品号」「线别」「工单号」中的列，请确认是正表！", Scripter.PlugInCommand);
                return;
            }

            /* 2) 日期列：含「星期一/星期二…」的那一行 → 上一行是序列号 */
            int weekRow = FindWeekRow(sheet);
            if (weekRow <= 1)
            {
                MessageBox.Show("Excel 里没找到日期行（要有「星期一」「星期二」…），请确认是正表！",
                                Scripter.PlugInCommand);
                return;
            }
            Dictionary<int, string> dateCols = BuildDateCols(sheet, weekRow);
            if (dateCols.Count == 0)
            {
                MessageBox.Show("Excel 的日期行里没读到有效的日期序列号！", Scripter.PlugInCommand);
                return;
            }

            /* 3) 批次号：制表日期那一格 */
            _batchNo = ReadBatchNo(sheet, weekRow);

            /* 4) 只解析有用的数据：按页面「计划日期」过滤 */
            string wantDate = NormalizeDate(Convert.ToString(Scripter.GetParameterValue("ToolingPlanDate")));
            bool hasWantDate = false;
            if (wantDate != "")
            {
                foreach (KeyValuePair<int, string> kv in dateCols)
                {
                    if (kv.Value == wantDate) { hasWantDate = true; break; }
                }
            }
            if (wantDate != "" && !hasWantDate)
            {
                string minD = "", maxD = "";
                foreach (KeyValuePair<int, string> kv in dateCols)
                {
                    if (minD == "" || string.Compare(kv.Value, minD) < 0) minD = kv.Value;
                    if (maxD == "" || string.Compare(kv.Value, maxD) > 0) maxD = kv.Value;
                }
                MessageBox.Show("Excel 里没有 " + wantDate + " 这一天（这份覆盖 " + minD + " ~ " + maxD +
                                "），请改「计划日期」，或清空它表示导入整份。", Scripter.PlugInCommand);
                return;
            }

            /* 5) 数据行：表头行之后 */
            DataTable dt = new DataTable();
            dt.Columns.Add("PlanDate", typeof(string));
            dt.Columns.Add("WorkcenterName", typeof(string));
            dt.Columns.Add("MOName", typeof(string));
            dt.Columns.Add("ProductName", typeof(string));
            dt.Columns.Add("ModelName", typeof(string));
            dt.Columns.Add("PlanQty", typeof(string));

            int rows = 0;
            for (int r = headerRow + 1; r <= sheet.Rows.Count; r++)
            {
                string prd = GetText(sheet, r, colPrd);
                if (prd == "")
                    continue;
                string line = GetText(sheet, r, colLine);
                string mo = GetText(sheet, r, colMo);
                string model = colModel > 0 ? GetText(sheet, r, colModel) : "";

                foreach (KeyValuePair<int, string> kv in dateCols)
                {
                    if (wantDate != "" && kv.Value != wantDate)
                        continue;
                    object qv = GetCell(sheet, r, kv.Key);
                    if (qv == null)
                        continue;
                    double qty;
                    if (!double.TryParse(Convert.ToString(qv), out qty))
                        continue;
                    if (qty <= 0)
                        continue;
                    dt.Rows.Add(kv.Value, line, mo, prd, model, qty.ToString());
                    rows++;
                }
            }

            if (rows == 0)
            {
                MessageBox.Show("Excel 里没有读到计划数据！", Scripter.PlugInCommand);
                return;
            }

            DataSet ds = new DataSet();
            ds.Tables.Add(dt);
            _xmlData = ds.GetXml();

            Scripter.SetParameterValue("ToolingFileUrl", dlg.FileName);
            Scripter.SetParameterValue("ToolingLineCount", rows.ToString());

            Scripter.ShowMessage("已读取 " + rows + " 条计划（批次 " + _batchNo + "），点「导入Excel」继续。", false);
        }

        /* ============================================================
         * 导入落库（只负责导入；核对由「按天汇总」「当天明细」按钮做）
         * ============================================================ */
        private void ImportPlan()
        {
            string xml = _xmlData;
            if (xml == "")
            {
                MessageBox.Show("请先点「选择Excel」！", Scripter.PlugInCommand);
                return;
            }
            string userId = Convert.ToString(Scripter.OrBitUserId);
            string resourceId = Convert.ToString(Scripter.ResourceId);
            string lineCount = Convert.ToString(Scripter.GetParameterValue("ToolingLineCount"));
            string batchNo = _batchNo;
            if (batchNo == "")
                batchNo = DateTime.Now.ToString("yyyyMMddHHmmss");

            /* ⚠️ XML 里的单引号必须转义，否则拼出来的 SQL 语法错 */
            string safeXml = xml.Replace("'", "''");

            string sql =
                "DECLARE @return_value int, @I_ReturnMessage nvarchar(max) " +
                "EXEC @return_value = [dbo].[ToolingPlanImportDoMethod] " +
                "@I_ReturnMessage = @I_ReturnMessage output, " +
                "@I_OrBitUserId = N'" + userId + "', " +
                "@I_ResourceId = N'" + resourceId + "', " +
                "@BatchNo = N'" + batchNo + "', " +
                "@SheetName = N'" + SHEET_NAME + "', " +
                "@LineCount = N'" + lineCount + "', " +
                "@XMlData = N'" + safeXml + "' " +
                "select @I_ReturnMessage as N'I_ReturnMessage', @return_value as N'return_value'";

            DataSet ds = Scripter.GetSqlDataSet(sql);
            string msg = PickMessage(ds);
            if (msg != "" && msg.IndexOf("导入完成", StringComparison.OrdinalIgnoreCase) < 0)
            {
                MessageBox.Show(msg, Scripter.PlugInCommand);
                return;
            }
            Scripter.ShowMessage(msg + " 点「按天汇总」查看各天准备情况。", false);
        }

        /* ---------- 取返回消息 ---------- */
        private string PickMessage(DataSet ds)
        {
            if (ds == null)
                return "";
            foreach (DataTable t in ds.Tables)
            {
                if (t.Columns.Contains("I_ReturnMessage") && t.Rows.Count > 0)
                {
                    return Convert.ToString(t.Rows[0]["I_ReturnMessage"]);
                }
            }
            return "";
        }

        /* ============================================================
         * 表头 / 日期列定位（按内容，不按行列号）
         * ============================================================ */

        /* 找表头行：前 12 行里，同时含 品号/线别/工单号 的那一行 */
        private static int FindHeaderRow(DataTable sheet)
        {
            int maxRow = sheet.Rows.Count < 12 ? sheet.Rows.Count : 12;
            for (int r = 1; r <= maxRow; r++)
            {
                bool p = false, l = false, m = false;
                for (int c = 1; c <= sheet.Columns.Count; c++)
                {
                    string t = GetText(sheet, r, c);
                    if (t == "") continue;
                    if (t == HEAD_PRD) p = true;
                    else if (t == HEAD_LINE) l = true;
                    else if (t == HEAD_MO) m = true;
                }
                if (p && l && m)
                    return r;
            }
            return -1;
        }

        /* 按表头文字找列号（精确优先，其次包含） */
        private static int FindHeaderCol(DataTable sheet, int headerRow, string keyword)
        {
            int fallback = -1;
            for (int c = 1; c <= sheet.Columns.Count; c++)
            {
                string t = GetText(sheet, headerRow, c);
                if (t == "") continue;
                if (t == keyword) return c;
                if (fallback < 0 && t.Contains(keyword)) fallback = c;
            }
            return fallback;
        }

        /* 找日期行：含 ≥3 个以「星期」开头的单元格的那一行 */
        private static int FindWeekRow(DataTable sheet)
        {
            int maxRow = sheet.Rows.Count < 12 ? sheet.Rows.Count : 12;
            for (int r = 1; r <= maxRow; r++)
            {
                int cnt = 0;
                for (int c = 1; c <= sheet.Columns.Count; c++)
                {
                    string t = GetText(sheet, r, c);
                    if (t.StartsWith("星期"))
                        cnt++;
                }
                if (cnt >= 3)
                    return r;
            }
            return -1;
        }

        /* 日期列：星期行里有值的列 → 上一行取序列号 → 转 yyyy-MM-dd */
        private static Dictionary<int, string> BuildDateCols(DataTable sheet, int weekRow)
        {
            Dictionary<int, string> map = new Dictionary<int, string>();
            int seqRow = weekRow - 1;
            if (seqRow < 1)
                return map;

            for (int c = 1; c <= sheet.Columns.Count; c++)
            {
                string w = GetText(sheet, weekRow, c);
                if (!w.StartsWith("星期"))
                    continue;
                object v = GetCell(sheet, seqRow, c);
                if (v == null)
                    continue;
                string ds = ToDateString(v);
                if (ds != "")
                    map[c] = ds;
            }
            return map;
        }

        /* 批次号：制表日期（星期行往前找「制表日期」文字所在格） */
        private static string ReadBatchNo(DataTable sheet, int weekRow)
        {
            for (int r = weekRow - 1; r >= 1; r--)
            {
                for (int c = 1; c <= sheet.Columns.Count; c++)
                {
                    string t = GetText(sheet, r, c);
                    if (t.StartsWith("制表日期"))
                    {
                        Match m = Regex.Match(t, @"(\d{4})[-/年](\d{1,2})[-/月](\d{1,2})");
                        if (m.Success)
                        {
                            return m.Groups[1].Value + "-" +
                                   m.Groups[2].Value.PadLeft(2, '0') + "-" +
                                   m.Groups[3].Value.PadLeft(2, '0');
                        }
                    }
                }
            }
            return DateTime.Now.ToString("yyyyMMddHHmmss");
        }

        /* ============================================================
         * Excel 读取（OleDb，不需要 Office 程序集）
         * ============================================================ */
        private DataTable ReadSheet(string fileUrl, string sheetName)
        {
            /* ⚠️ OleDb 的连接串按 ANSI 解析：路径含**中文**或空格会报
               「初始化字符串的格式不符合规范」（2026-12-04 实例：DIP-2车间生产计划表….xlsx）。
               先复制到纯 ASCII 的临时目录再读，读完删掉。 */
            string srcExt = Path.GetExtension(fileUrl).ToLower();
            string readPath = fileUrl;
            string tmpPath = Path.Combine(Path.GetTempPath(),
                              "orbit_xls_" + Guid.NewGuid().ToString("N") + srcExt);
            bool copied = false;
            try
            {
                File.Copy(fileUrl, tmpPath, true);
                readPath = tmpPath;
                copied = true;
            }
            catch
            {
                readPath = fileUrl;   /* 复制不了就退回原路径 */
            }
            try
            {
                return ReadSheetCore(readPath, sheetName);
            }
            finally
            {
                if (copied)
                {
                    try { File.Delete(tmpPath); } catch { }
                }
            }
        }

        private DataTable ReadSheetCore(string fileUrl, string sheetName)
        {
            string ext = Path.GetExtension(fileUrl).ToLower();
            string[] providers = new string[3];
            if (ext == ".xls")
            {
                providers[0] = "Provider=Microsoft.Jet.OLEDB.4.0;Data Source=\"{0}\";Extended Properties=\"Excel 8.0;HDR=NO;IMEX=1\";";
                providers[1] = "Provider=Microsoft.ACE.OLEDB.12.0;Data Source=\"{0}\";Extended Properties=\"Excel 8.0;HDR=NO;IMEX=1\";";
                providers[2] = "Provider=Microsoft.ACE.OLEDB.16.0;Data Source=\"{0}\";Extended Properties=\"Excel 8.0;HDR=NO;IMEX=1\";";
            }
            else
            {
                providers[0] = "Provider=Microsoft.ACE.OLEDB.12.0;Data Source=\"{0}\";Extended Properties=\"Excel 12.0 Xml;HDR=NO;IMEX=1\";";
                providers[1] = "Provider=Microsoft.ACE.OLEDB.16.0;Data Source=\"{0}\";Extended Properties=\"Excel 12.0 Xml;HDR=NO;IMEX=1\";";
                providers[2] = "Provider=Microsoft.Jet.OLEDB.4.0;Data Source=\"{0}\";Extended Properties=\"Excel 12.0 Xml;HDR=NO;IMEX=1\";";
            }

            Exception lastErr = null;
            for (int i = 0; i < providers.Length; i++)
            {
                try
                {
                    string connStr = String.Format(providers[i], fileUrl);
                    using (OleDbConnection conn = new OleDbConnection(connStr))
                    {
                        conn.Open();
                        string use = PickSheet(conn, sheetName);
                        if (use == null)
                            continue;
                        OleDbDataAdapter ad = new OleDbDataAdapter("SELECT * FROM [" + use.Replace("]", "]]") + "]", conn);
                        DataTable dt = new DataTable();
                        ad.Fill(dt);
                        return dt;
                    }
                }
                catch (Exception ex)
                {
                    lastErr = ex;
                }
            }
            if (lastErr != null)
                throw lastErr;
            return null;
        }

        private string PickSheet(OleDbConnection conn, string sheetName)
        {
            DataTable sheets = conn.GetOleDbSchemaTable(OleDbSchemaGuid.Tables, null);
            if (sheets == null)
                return null;
            string first = null;
            for (int i = 0; i < sheets.Rows.Count; i++)
            {
                string nm = Convert.ToString(sheets.Rows[i]["TABLE_NAME"]);
                if (nm == null || nm.EndsWith("$"))
                    continue;
                if (nm == sheetName)
                    return nm;
                if (first == null)
                    first = nm;
            }
            return first;
        }

        private static object GetCell(DataTable sheet, int row, int col)
        {
            if (sheet == null || row < 1 || row > sheet.Rows.Count)
                return null;
            /* ⚠️ 按**列名**取值（F5 = Excel 第 5 列），不能用列索引：
               OleDb 读 xlsx 会省略空列，索引会错位（2026-12-04 实例）。 */
            string cn = "F" + col;
            if (!sheet.Columns.Contains(cn))
                return null;
            object v = sheet.Rows[row - 1][sheet.Columns[cn].Ordinal];
            if (v == null || v == DBNull.Value)
                return null;
            return v;
        }

        private static string GetText(DataTable sheet, int row, int col)
        {
            object o = GetCell(sheet, row, col);
            if (o == null)
                return "";
            return Convert.ToString(o).Trim();
        }

        private static string NormalizeDate(string raw)
        {
            if (raw == null)
                return "";
            string s = raw.Trim();
            if (s == "")
                return "";
            if (s.Contains(" "))
                s = s.Split(' ')[0];
            s = s.Replace("/", "-");
            Match m = Regex.Match(s, @"(\d{4})-(\d{1,2})-(\d{1,2})");
            if (!m.Success)
                return "";
            return m.Groups[1].Value + "-" +
                   m.Groups[2].Value.PadLeft(2, '0') + "-" +
                   m.Groups[3].Value.PadLeft(2, '0');
        }

        /* 序列号 / DateTime → yyyy-MM-dd（只认 2000~2100 年的值） */
        private static string ToDateString(object v)
        {
            try
            {
                if (v is DateTime)
                {
                    DateTime dt = (DateTime)v;
                    if (dt.Year < 2000 || dt.Year > 2100)
                        return "";
                    return dt.ToString("yyyy-MM-dd");
                }
                double oa;
                if (!double.TryParse(Convert.ToString(v), out oa))
                    return "";
                if (oa < 36526 || oa > 73415)   /* 2000-01-01 ~ 2100-12-31 */
                    return "";
                return DateTime.FromOADate(oa).ToString("yyyy-MM-dd");
            }
            catch
            {
                return "";
            }
        }
    }
}
