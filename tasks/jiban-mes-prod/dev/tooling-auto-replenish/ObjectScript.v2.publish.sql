SET NOCOUNT ON;
UPDATE dbo.MESTxnObject
SET ObjectScript = N'// ============================================================
// 需求5：套模、工装数量自动补充及申请 —— 客户端脚本 v3.8（只读正表 sheet，不读已完工/其它 sheet；只取第一轮星期一到星期日 7 天；识别品号/线别/工单号/订单号；只保留线别是 D+数字 且工单号/订单号都是纯数字的计划行，跳过正表下半段混进来的已完工数据和别的客户区块；页面「计划日期」输入框已隐藏、不再过滤导入；导入后主网格按「天 x 工装类型」出准备情况；明细只由网格参数级联 [ToolingCheckByDate] 触发一次）
// 对象：ToolingPrepCheck（静态事务对象，PC 端）
// 放到 MESTxnObject.ObjectScript（namespace ScriptProj / class OrBitClass）
//
//    v2.9 新增：RowSelected 记录主网格选中行（第一列=计划日期），
//            按钮 ToolingCheckByDate 按选中日查明细填副网格。
//
// ⚠️ 本脚本**只负责两件事**：选择 Excel、解析正表、把计划导入服务端。
//    核对（按天汇总 / 当天明细）由**方法行直接绑定服务端过程**完成，不走脚本。
//
//    按钮分工：
//      ToolingSelectFile  选 Excel → 解析正表 → 生成 XML（存客户端内存）
//      ImportPlan         导入落库（ToolingPlanImportDoMethod）→ 提示点【按天汇总】
//      按天汇总           方法行绑定 ToolingPrepCheckDoMethod → 主网格
//      当天明细           方法行绑定 ToolingPrepCheckDoMethod → 副网格
//
// 【v2 改了什么】（2026-12-08，现场报错「Excel 里没找到日期行」后修）
//   1) 日期行**不再依赖「星期一/星期二」这几个字**：改成「找日期值最多的一行」
//      —— 序列号（46335）、真日期（2026-11-09 或 DateTime）都认。
//      PMC 改模板（不再写星期几、或把星期几写成「周一」）都不会再报这个错。
//   2) 读多个 sheet 择优：正表找不到就换下一个 sheet（表名改了也能用）。
//   3) 找不到日期行时，弹窗里直接打印 Excel 前 12 行读到的内容（供现场截图回传）。
//   4) 批次号（制表日期）改成「找制表日期文字 + 相邻格日期」，兼容文字和单元格两种写法。
//
// Excel 结构（PMC「DIP-2车间生产计划表」正表，2026-11-09 实例）：
//   r2: F=生产计划表(TV)，Z=制表日期：2026-11-09
//   r3: Z 起是日期序列号（46335=2026-11-09，逐日递增）
//   r4: Z 起是星期几
//   r5: 列头（品号/线别/工单号/机型…）
//   r6 起：数据行
//
//   ⚠️ 列一律按**表头文字**定位；日期列按**日期值所在的行**定位；
//      不用固定列号 —— OleDb 读 xlsx 会省略空列，固定列号会错位
//      （2026-12-04 实例：按固定 Z/E/F/G/J 取，读到 3240 当成日期 → 1908-11-11）
//   ⚠️ 读文件前先复制到纯 ASCII 临时目录 —— OleDb 连接串按 ANSI 解析，
//      路径含中文会报「初始化字符串的格式不符合规范」
//   ⚠️ 连接串一律用**双引号** —— 客户端会转义单引号，双引号不受影响
//   ⚠️ 源码里**不要出现单引号**（字符字面量一律用 (char) 数字代替）：
//      脚本正文要整体塞进一条 SQL 字面量里发布，源码里的单引号会把 SQL 截断。
//      同理不要用块注释（发布执行器会把块注释起始符到行尾剥掉）。
//   ⚠️ XML 元素名必须与服务端 ToolingPlanImportDoMethod 的解析完全一致：
//      PlanDate / WorkcenterName / MOName / ProductName / ModelName / PlanQty
// ============================================================
using System;
using System.Collections.Generic;
using System.Data;
using System.Data.OleDb;
using System.Globalization;
using System.IO;
using System.Text;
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
        // 只读「制表日期下的第一轮星期一到星期日」= 日期列里的前 7 列（11/9~11/15）
        private const int DATE_COLUMN_LIMIT = 7;
        // 工装需求窗口天数（含起始日）：与读取范围一致（第一轮一周）
        private const int WINDOW_DAYS = 7;
        // 单引号字符（源码里不写字面单引号，发布时整体塞进 SQL 字面量会被截断）
        private const string Q = "\u0027";
        // 数字 0 的字符（PadLeft 用）
        private const char ZERO = (char)48;
        // 空格字符
        private const char SPACE = (char)32;

        // 表头关键字
        private const string HEAD_PRD = "品号";
        private const string HEAD_LINE = "线别";
        private const string HEAD_MO = "工单号";
        private const string HEAD_MODEL = "机型";

        // 导入批次号 = Excel 制表日期（同一批次重复导入幂等覆盖）
        private static string _batchNo = "";
        // 文件里有哪些 sheet（读不到正表时如实告诉现场）
        private static string _sheetNames = "";
        // 文件覆盖的日期区间（含没有生产数量的日期），给服务端清旧数据用
        private static string _dateFrom = "";
        private static string _dateTo = "";
        // 制表日期（基准日）：日期行里若是「11/9」这种无年份日期，用它补年份
        private static string _baseDate = "";
        // Excel 解析出的 XML（只放目标日期那几行），放客户端内存，不经页面参数
        private static string _xmlData = "";
        // 主网格（ToolingPrepGrid）当前选中行的计划日期（RowSelected 事件写入）
        private static string _selectedDate = "";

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
                else if (ButtonName == "ToolingCheckByDate")
                {
                    // 唯一的明细触发点：由网格参数 ToolingPrepGrid 的级联配置
                    // [ToolingCheckByDate] 自动触发（见 MESTxnObjectParameter.LinkToValueListParameter）
                    CheckSelectedDate();
                }
            }
            catch (Exception ex)
            {
                MessageBox.Show(ex.Message, Scripter.PlugInCommand);
            }
        }

        /// <summary>
        /// 网格或下拉列表选中某行的触发事件
        /// ParameterName = 网格参数名；CellA = 选中行第一列的值；CellB = 第二列的值
        /// ⚠️ ToolingPrepGrid 的「值列表级联参数」挂了 [ToolingCheckByDate]，
        ///    选中行会由 MES 自动触发该方法；这里先记住日期，方法里再查明细。
        /// </summary>
        public void RowSelected(string ParameterName, string CellA, string CellB)
        {
            try
            {
                // v3.4：**不查明细、不打日志** —— 明细只由网格参数的级联配置 [ToolingCheckByDate] 触发，
                // 这里只把选中行第一列（计划日期）记下来当兜底取值。
                if (ParameterName == "ToolingPrepGrid")
                    _selectedDate = NormalizeDate(CellA);
            }
            catch (Exception ex)
            {
                MessageBox.Show(ex.Message, Scripter.PlugInCommand);
            }
        }

        // ---------- 按主网格选中行查当天明细 ----------
        private void CheckSelectedDate()
        {
            // 日期来源：① 页面同名参数 ToolingPlanDate（网格第一列列名 = 参数名，
            //   客户端选中行时会把它同步成选中行的值 → 与点击同步，不滞后）；
            //   ② 兜底：脚本 RowSelected 记下的 _selectedDate（级联触发早于行选中事件时会滞后一行）。
            string src = "页面参数";
            string d = NormalizeDate(Convert.ToString(Scripter.GetParameterValue("ToolingPlanDate")));
            if (d == "")
            {
                src = "选中行";
                d = NormalizeDate(_selectedDate);
            }
            if (d == "")
            {
                MessageBox.Show("没有拿到网格选中行的日期，先在汇总网格里点一行。",
                                Scripter.PlugInCommand);
                return;
            }
            string sql =
                "EXEC [dbo].[ToolingPrepCheckDoMethod] " +
                "@I_Sender = N" + Q + "ToolingCheckByDate" + Q + ", " +
                "@PlanDate = N" + Q + d + Q + " ";
            DataSet ds = Scripter.GetSqlDataSet(sql);
            if (ds == null || ds.Tables.Count == 0)
            {
                MessageBox.Show("查不到 " + d + " 的明细。", Scripter.PlugInCommand);
                return;
            }
            DataTable t = ds.Tables[0].Copy();
            // 服务端明细分支还返回一个「当天有计划但没挂工具类别组的品号」结果集，列结构相同就并进来
            if (ds.Tables.Count > 1)
            {
                DataTable t2 = ds.Tables[1];
                bool same = t.Columns.Count == t2.Columns.Count;
                if (same)
                {
                    for (int i = 0; i < t.Columns.Count; i++)
                    {
                        if (t.Columns[i].ColumnName != t2.Columns[i].ColumnName) { same = false; break; }
                    }
                }
                if (same)
                {
                    foreach (DataRow r in t2.Rows)
                        t.ImportRow(r);
                }
            }
            Scripter.SetParameterDataSet("ToolingDiffGrid", OneTable(t));
            Scripter.ShowMessage(d + " 明细 " + t.Rows.Count + " 条（来源：" + src + "）。", false);
        }

        // ============================================================
        // 选 Excel：读 sheet → 找表头行/日期行 → 生成 XML
        // ============================================================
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
                sheet = ReadTargetSheet(dlg.FileName, SHEET_NAME);
            }
            catch (Exception ex)
            {
                MessageBox.Show("读 Excel 失败：" + ex.Message, Scripter.PlugInCommand);
                return;
            }
            if (sheet == null || sheet.Rows.Count < 3)
            {
                MessageBox.Show("Excel 里没读到「正表」这个 sheet！\r\n\r\n"
                                + "文件里的 sheet：" + _sheetNames + "\r\n"
                                + "请确认选的是「DIP-2车间生产计划表」这个文件（正表名可能被 PMC 改过）。",
                                Scripter.PlugInCommand);
                return;
            }

            // 1) 表头行：含 品号/线别/工单号 的那一行
            int headerRow = FindHeaderRow(sheet);
            if (headerRow <= 0)
            {
                MessageBox.Show("Excel 里没找到表头行（要同时有「品号」「线别」「工单号」），请确认是「DIP-2车间生产计划表」的正表！\r\n\r\n"
                                + _sheetNames + "\r\n"
                                + "读到的内容（截图回传）：\r\n" + Preview(sheet, 12), Scripter.PlugInCommand);
                return;
            }
            int colPrd = FindHeaderCol(sheet, headerRow, HEAD_PRD);
            int colLine = FindHeaderCol(sheet, headerRow, HEAD_LINE);
            int colMo = FindHeaderCol(sheet, headerRow, HEAD_MO);
            // 识别列：品号、线别、工单号、订单号（机型不读）
            int colOrder = FindHeaderCol(sheet, headerRow, "订单号");
            if (colPrd <= 0 || colLine <= 0 || colMo <= 0)
            {
                MessageBox.Show("Excel 表头缺「品号」「线别」「工单号」中的列，请确认是正表！\r\n\r\n"
                                + "读到的内容（截图回传）：\r\n" + Preview(sheet, 12), Scripter.PlugInCommand);
                return;
            }

            // 2) 先取制表日期（既是批次号，也是给无年份日期补年份的基准）
            _batchNo = ReadBatchNo(sheet, headerRow);

            // 3) 日期行：日期值最多的一行（序列号 / 真日期 / 11/9 这种月日 都算）→ 日期列
            int dateRow = FindDateRow(sheet, headerRow, colPrd);
            if (dateRow <= 0)
            {
                MessageBox.Show("Excel 里没找到日期行（在表头行上方要有一排日期：序列号如 46335，或日期如 2026-11-09）。\r\n"
                                + "请确认是「DIP-2车间生产计划表」的正表！\r\n\r\n"
                                + _sheetNames + "\r\n"
                                + "读到的内容（截图回传）：\r\n" + Preview(sheet, 12), Scripter.PlugInCommand);
                return;
            }
            Dictionary<int, string> allDateCols = BuildDateCols(sheet, dateRow);
            // 只取第一轮星期一到星期日（11/9~11/15）
            Dictionary<int, string> dateCols = FirstWeekDates(allDateCols);
            if (dateCols.Count == 0)
            {
                MessageBox.Show("Excel 的日期行里没读到有效日期！\r\n\r\n"
                                + "读到的内容（截图回传）：\r\n" + Preview(sheet, 12), Scripter.PlugInCommand);
                return;
            }

            // 4) 日期有效性：日期列下面有生产数量（>0）才算有效，整列空或 0 的日期不管
            //    文件覆盖的完整区间（全部日期列，含没生产量的）留给服务端清旧数据用
            string fileFrom = "", fileTo = "";
            foreach (KeyValuePair<int, string> kv in allDateCols)
            {
                if (fileFrom == "" || string.Compare(kv.Value, fileFrom) < 0) fileFrom = kv.Value;
                if (fileTo == "" || string.Compare(kv.Value, fileTo) > 0) fileTo = kv.Value;
            }
            _dateFrom = fileFrom;
            _dateTo = fileTo;
            Dictionary<int, string> validDates = FilterDatesWithProduction(sheet, headerRow, colPrd, dateCols);
            if (validDates.Count == 0)
            {
                MessageBox.Show("Excel 的日期列下面没有生产数量（制作产品为空或 0），没有可导入的计划！\r\n\r\n"
                                + "文件覆盖 " + fileFrom + " ~ " + fileTo + "。", Scripter.PlugInCommand);
                return;
            }
            dateCols = validDates;

            // 5) 数据行：表头行之后
            //    v3.1：页面「计划日期」输入框已隐藏，不再按它过滤行 —— 整份第一周都导入
            DataTable dt = new DataTable();
            dt.Columns.Add("PlanDate", typeof(string));
            dt.Columns.Add("WorkcenterName", typeof(string));
            dt.Columns.Add("MOName", typeof(string));
            dt.Columns.Add("ProductName", typeof(string));
            dt.Columns.Add("ModelName", typeof(string));
            dt.Columns.Add("PlanQty", typeof(string));

            int rows = 0;
            int skipped = 0;
            for (int r = headerRow + 1; r <= sheet.Rows.Count; r++)
            {
                string prd = GetText(sheet, r, colPrd);
                if (prd == "")
                    continue;
                string line = GetText(sheet, r, colLine);
                string mo = GetText(sheet, r, colMo);
                string orderNo = colOrder > 0 ? GetText(sheet, r, colOrder) : "";
                /* v3.8 只保留**真正的计划行**：
                     · 线别必须是 D + 数字（D01~D25，PMC 计划表里的正常线体）
                     · 工单号、订单号都必须是纯数字
                   「正表」sheet 的下半段（第 1487~1849 行）混着已完工的数据
                   （线别写着「返工/拆解/测试」、投完日期=结案），还有别的客户区块，
                   它们不是生产计划 —— 只按「品号非空」判定会把它们一起导进去。
                   本地读 PMC 原件实测：有品号的行 1854 → 线体是 D+数字的 1411 → 计划行 471。 */
                if (!IsLineCode(line) || !IsCodeNumber(mo) || !IsCodeNumber(orderNo))
                {
                    skipped++;
                    continue;
                }

                foreach (KeyValuePair<int, string> kv in dateCols)
                {
                    object qv = GetCell(sheet, r, kv.Key);
                    if (qv == null)
                        continue;
                    double qty;
                    if (!double.TryParse(Convert.ToString(qv), NumberStyles.Any, CultureInfo.InvariantCulture, out qty))
                        continue;
                    if (qty <= 0)
                        continue;
                    // ModelName 位放订单号（DIPPlan 没有单独的订单号列，核对里只作显示）
                    dt.Rows.Add(kv.Value, line, mo, prd, orderNo, qty.ToString(CultureInfo.InvariantCulture));
                    rows++;
                }
            }

            if (rows == 0)
            {
                MessageBox.Show("Excel 里没有读到计划数据！\r\n\r\n"
                                + "读到的内容（截图回传）：\r\n" + Preview(sheet, 12), Scripter.PlugInCommand);
                return;
            }

            DataSet ds = new DataSet();
            ds.Tables.Add(dt);
            _xmlData = ds.GetXml();

            Scripter.SetParameterValue("ToolingFileUrl", dlg.FileName);
            Scripter.SetParameterValue("ToolingLineCount", rows.ToString());

            Scripter.ShowMessage("已读取 " + rows + " 条计划（批次 " + _batchNo
                                 + "，跳过 " + skipped + " 行非计划行：工单号/订单号不是数字），点「导入并核对」继续。", false);
        }

        // ============================================================
        // 导入落库（只负责导入；核对由「按天汇总」「当天明细」按钮做）
        // ============================================================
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

            // ⚠️ XML 里的单引号必须转义，否则拼出来的 SQL 语法错
            //    单引号字符用 Q 表示：源码里不能出现字面单引号（发布时要整体塞进 SQL 字面量）
            string safeXml = xml.Replace(Q, Q + Q);

            // 文件覆盖的日期区间：服务端按这个区间清掉上一批的旧数据
            string dateFromArg = _dateFrom == "" ? "NULL" : "N" + Q + _dateFrom + Q;
            string dateToArg = _dateTo == "" ? "NULL" : "N" + Q + _dateTo + Q;

            string sql =
                "DECLARE @return_value int, @I_ReturnMessage nvarchar(max) " +
                "EXEC @return_value = [dbo].[ToolingPlanImportDoMethod] " +
                "@I_ReturnMessage = @I_ReturnMessage output, " +
                "@I_OrBitUserId = N" + Q + userId + Q + ", " +
                "@I_ResourceId = N" + Q + resourceId + Q + ", " +
                "@BatchNo = N" + Q + batchNo + Q + ", " +
                "@DateFrom = " + dateFromArg + ", " +
                "@DateTo = " + dateToArg + ", " +
                "@SheetName = N" + Q + SHEET_NAME + Q + ", " +
                "@LineCount = N" + Q + lineCount + Q + ", " +
                "@XMlData = N" + Q + safeXml + Q + " " +
                "select @I_ReturnMessage as N" + Q + "I_ReturnMessage" + Q +
                ", @return_value as N" + Q + "return_value" + Q;

            DataSet ds = Scripter.GetSqlDataSet(sql);
            string msg = PickMessage(ds);
            if (msg != "" && msg.IndexOf("导入完成", StringComparison.OrdinalIgnoreCase) < 0)
            {
                MessageBox.Show(msg, Scripter.PlugInCommand);
                return;
            }
            // 导入完成后直接核对：按天汇总填主网格，选中日期的明细填副网格
            string checkNote = RunCheck();
            Scripter.ShowMessage(msg + " " + checkNote, false);
        }

        // 单表包成 DataSet，网格要的是 DataSet
        // ⚠️ t 往往已经属于服务端返回的那个 DataSet，直接 Tables.Add 会报
        //    「DataTable 已属于另一个 DataSet」，必须 Copy() 一份脱离原 DataSet 的副本
        private static DataSet OneTable(DataTable t)
        {
            DataSet ds = new DataSet();
            if (t != null)
                ds.Tables.Add(t.Copy());
            return ds;
        }

        // ---------- 导入后自动核对 ----------
        // 汇总看窗口内（默认 7 天）各天的工装准备情况；明细看页面选中的计划日期。
        private string RunCheck()
        {
            // 窗口起点：Excel 的最早日期（导入区间的起点），再退回今天
            // ⚠️ v3.1：页面「计划日期」输入框已隐藏，不再作为起点来源
            string fromDate = NormalizeDate(_dateFrom);
            if (fromDate == "")
                fromDate = DateTime.Now.ToString("yyyy-MM-dd");

            // 1) 按天汇总（窗口内）
            string sqlSum =
                "EXEC [dbo].[ToolingPrepCheckDoMethod] " +
                "@I_Sender = N" + Q + "ImportPlan" + Q + ", " +
                "@PlanDate = N" + Q + Q + ", " +
                "@From = N" + Q + fromDate + Q + ", " +
                "@Days = " + WINDOW_DAYS.ToString() + " ";
            DataSet dsSum = Scripter.GetSqlDataSet(sqlSum);
            int sumRows = 0;
            int sumShort = 0;
            if (dsSum != null && dsSum.Tables.Count > 0)
            {
                DataTable t = dsSum.Tables[0];
                sumRows = t.Rows.Count;
                if (t.Columns.Contains("ShortageQty"))
                {
                    for (int i = 0; i < t.Rows.Count; i++)
                    {
                        int one = 0;
                        if (int.TryParse(Convert.ToString(t.Rows[i]["ShortageQty"]), out one))
                            sumShort += one;
                    }
                }
                Scripter.SetParameterDataSet("ToolingPrepGrid", OneTable(t));
            }

            // v3.1：副网格不再自动填 —— 明细由「点主网格某一行」触发（RowSelected → ToolingCheckByDate）
            return "已自动核对（" + fromDate + " 起 " + WINDOW_DAYS + " 天）：" + sumRows + " 条工装准备情况（按天 x 工装类型），合计缺口 " + sumShort + " 套。点上面某一天可看当天明细。";
        }

        // ---------- 取返回消息 ----------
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

        // ============================================================
        // 表头 / 日期列定位（按内容，不按行列号）
        // ============================================================

        // 找表头行：前 20 行里，同时含 品号/线别/工单号 的那一行
        private static int FindHeaderRow(DataTable sheet)
        {
            int maxRow = sheet.Rows.Count < 20 ? sheet.Rows.Count : 20;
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

        // 按表头文字找列号（精确优先，其次包含）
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

        // 找日期行：**不再依赖「星期几」文字**。
        //   规则：在表头行上方（找不到时再看表头行下方、品号列为空的行），
        //   取「日期值最多」的那一行。日期值 = 序列号(46335) / DateTime / 日期文字。
        private static int FindDateRow(DataTable sheet, int headerRow, int colPrd)
        {
            int best = -1;
            int bestCnt = 0;

            // 只在表头行上方找日期行（PMC 模板的日期行在表头之上）
            int limit = headerRow - 1;
            if (limit > 30)
                limit = 30;
            for (int r = 1; r <= limit; r++)
            {
                int cnt = CountDateCells(sheet, r);
                if (cnt > bestCnt) { bestCnt = cnt; best = r; }
            }
            if (bestCnt >= 3)
                return best;

            // 兜底：表头行紧邻的下面 1~2 行，品号列为空且日期很多（有的模板把日期行放表头下面）
            for (int r = headerRow + 1; r <= headerRow + 2 && r <= sheet.Rows.Count; r++)
            {
                if (colPrd > 0 && GetText(sheet, r, colPrd) != "")
                    continue;
                int cnt = CountDateCells(sheet, r);
                if (cnt >= 5)
                    return r;
            }
            return -1;
        }

        // 统计某一行里有几个「日期值」的单元格
        private static int CountDateCells(DataTable sheet, int row)
        {
            int cnt = 0;
            for (int c = 1; c <= sheet.Columns.Count; c++)
            {
                object v = GetCell(sheet, row, c);
                string ds;
                int mm, dd;
                if (TryDateValue(v, out ds) || TryMonthDay(v, out mm, out dd))
                    cnt++;
            }
            return cnt;
        }

        // 只读「制表日期下的第一轮星期一到星期日」：日期列里的前 7 列（11/9~11/15），
        // 后面的日期列（11/16 起）不读。
        private static Dictionary<int, string> FirstWeekDates(Dictionary<int, string> all)
        {
            Dictionary<int, string> res = new Dictionary<int, string>();
            List<int> keys = new List<int>();
            foreach (KeyValuePair<int, string> kv in all)
                keys.Add(kv.Key);
            keys.Sort();
            for (int i = 0; i < keys.Count && i < DATE_COLUMN_LIMIT; i++)
                res[keys[i]] = all[keys[i]];
            return res;
        }

        // 只保留「下面有生产数量（>0）」的日期列：
        // 某个日期列整列都是空的或 0，说明那天没有生产，这个日期不算数，不导入计划。
        private static Dictionary<int, string> FilterDatesWithProduction(DataTable sheet, int headerRow, int colPrd, Dictionary<int, string> dateCols)
        {
            Dictionary<int, string> result = new Dictionary<int, string>();
            foreach (KeyValuePair<int, string> kv in dateCols)
            {
                bool hasQty = false;
                for (int r = headerRow + 1; r <= sheet.Rows.Count && !hasQty; r++)
                {
                    if (GetText(sheet, r, colPrd) == "")
                        continue;
                    object qv = GetCell(sheet, r, kv.Key);
                    if (qv == null)
                        continue;
                    double qty;
                    if (!double.TryParse(Convert.ToString(qv), NumberStyles.Any, CultureInfo.InvariantCulture, out qty))
                        continue;
                    if (qty > 0)
                        hasQty = true;
                }
                if (hasQty)
                    result[kv.Key] = kv.Value;
            }
            return result;
        }

        // 日期列：取日期行里**最长的一段连续列**（避免把表格里别的数字当日期）
        private static Dictionary<int, string> BuildDateCols(DataTable sheet, int dateRow)
        {
            Dictionary<int, string> all = new Dictionary<int, string>();
            for (int c = 1; c <= sheet.Columns.Count; c++)
            {
                object v = GetCell(sheet, dateRow, c);
                string ds;
                if (TryDateValue(v, out ds))
                {
                    all[c] = ds;
                    continue;
                }
                int mm, dd;
                if (TryMonthDay(v, out mm, out dd))
                {
                    string full = WithYear(mm, dd);
                    if (full != "")
                        all[c] = full;
                }
            }
            Dictionary<int, string> map = new Dictionary<int, string>();
            int bestStart = -1, bestLen = 0;
            int curStart = -1, curLen = 0;
            for (int c = 1; c <= sheet.Columns.Count; c++)
            {
                if (all.ContainsKey(c))
                {
                    if (curLen == 0) curStart = c;
                    curLen++;
                    if (curLen > bestLen) { bestLen = curLen; bestStart = curStart; }
                }
                else
                {
                    curLen = 0;
                    curStart = -1;
                }
            }
            if (bestStart > 0)
            {
                for (int c = bestStart; c < bestStart + bestLen; c++)
                    map[c] = all[c];
            }
            return map;
        }

        // 批次号：制表日期（星期行往前找「制表日期」文字所在格）
        private static string ReadBatchNo(DataTable sheet, int dateRow)
        {
            _baseDate = "";
            for (int r = dateRow - 1; r >= 1; r--)
            {
                for (int c = 1; c <= sheet.Columns.Count; c++)
                {
                    string t = GetText(sheet, r, c);
                    if (t.StartsWith("制表日期"))
                    {
                        Match m = Regex.Match(t, @"(\d{4})[-/年](\d{1,2})[-/月](\d{1,2})");
                        if (m.Success)
                        {
                            string bd = m.Groups[1].Value + "-" +
                                        m.Groups[2].Value.PadLeft(2, ZERO) + "-" +
                                        m.Groups[3].Value.PadLeft(2, ZERO);
                            _baseDate = bd;
                            return bd;
                        }
                        // 日期写在右边的格子里
                        for (int c2 = c + 1; c2 <= c + 3 && c2 <= sheet.Columns.Count; c2++)
                        {
                            string ds;
                            if (TryDateValue(GetCell(sheet, r, c2), out ds))
                                return ds;
                        }
                    }
                }
            }
            return DateTime.Now.ToString("yyyyMMddHHmmss");
        }

        // ============================================================
        // Excel 读取（OleDb，不需要 Office 程序集）
        // ============================================================

        // 只读正表：先复制到纯 ASCII 临时目录（连接串按 ANSI 解析，中文路径会报错），
        // 再按表名读正表（ACE 的表名可能带 $ 也可能不带，两种都试）。
        // 读不到就如实报错，不退到别的 sheet —— 「已完工」那种表没有日期行，误读会算错计划。
        private DataTable ReadTargetSheet(string fileUrl, string sheetName)
        {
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
                readPath = fileUrl;   // 复制不了就退回原路径
            }
            try
            {
                _sheetNames = JoinNames(ListSheetNames(readPath));
                List<string> candidates = SheetCandidates(sheetName);
                for (int i = 0; i < candidates.Count; i++)
                {
                    DataTable dt = null;
                    try
                    {
                        dt = ReadSheetCore(readPath, candidates[i]);
                    }
                    catch
                    {
                        dt = null;      // 这个写法读不出来，换下一种写法
                    }
                    if (dt != null && dt.Rows.Count > 0)
                        return dt;
                }
                return null;
            }
            finally
            {
                if (copied)
                {
                    try { File.Delete(tmpPath); } catch { }
                }
            }
        }

        // 文件里有哪些 sheet（读不到正表时如实告诉现场）
        private static string JoinNames(List<string> names)
        {
            if (names == null || names.Count == 0)
                return "(没列出来)";
            List<string> list = new List<string>();
            for (int i = 0; i < names.Count; i++)
                list.Add("[" + names[i] + "]");
            return String.Join(" ", list.ToArray());
        }


        // 同一个 sheet 的两种写法：ACE 一般返回整表名「正表$」，有的环境返回「正表」，
        // 先试带 $ 的（读的是整张表，包含表头上面的日期行），再试不带 $ 的。
        private static List<string> SheetCandidates(string sheetName)
        {
            List<string> list = new List<string>();
            if (sheetName == null || sheetName == "")
                return list;
            list.Add(sheetName + "$");
            list.Add(sheetName);
            return list;
        }

        // 列出所有 sheet 名（去掉 $ 结尾的命名区域）
        private List<string> ListSheetNames(string fileUrl)
        {
            List<string> names = new List<string>();
            try
            {
                using (OleDbConnection conn = OpenConnection(fileUrl))
                {
                    if (conn == null)
                        return names;
                    DataTable sheets = conn.GetOleDbSchemaTable(OleDbSchemaGuid.Tables, null);
                    if (sheets == null)
                        return names;
                    for (int i = 0; i < sheets.Rows.Count; i++)
                    {
                        string nm = Convert.ToString(sheets.Rows[i]["TABLE_NAME"]);
                        // ACE 对 xlsx 返回的 sheet 名带 $（例如 正表$）——不能跳过：
                        // 跳过了就只能退到 _xlnm#_FilterDatabase 自动筛选区域，
                        // 那个区域只有表头行往下，表头上面的日期行/星期行不在里面 → 必然找不到日期行。
                        // 带 _xlnm# 的是 Excel 命名区域，一律跳过。
                        if (nm == null || nm.Contains("_xlnm#"))
                            continue;
                        if (!names.Contains(nm))
                            names.Add(nm);
                    }
                }
            }
            catch
            {
            }
            return names;
        }

        // 依次尝试三种 provider，返回第一个能打开的连接
        private OleDbConnection OpenConnection(string fileUrl)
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
                    OleDbConnection conn = new OleDbConnection(connStr);
                    conn.Open();
                    return conn;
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

        private DataTable ReadSheetCore(string fileUrl, string sheetName)
        {
            using (OleDbConnection conn = OpenConnection(fileUrl))
            {
                if (conn == null)
                    return null;
                // 按传入的名字直接读；读不出来由调用方换下一种写法重试
                OleDbDataAdapter ad = new OleDbDataAdapter("SELECT * FROM [" + sheetName.Replace("]", "]]") + "]", conn);
                DataTable dt = new DataTable();
                ad.Fill(dt);
                return dt;
            }
        }

        private static object GetCell(DataTable sheet, int row, int col)
        {
            if (sheet == null || row < 1 || row > sheet.Rows.Count)
                return null;
            // ⚠️ 按**列名**取值（F5 = Excel 第 5 列），不能用列索引：
            //    OleDb 读 xlsx 会省略空列，索引会错位（2026-12-04 实例）。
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

        // 线别是不是正常线体：D + 数字（D01 / D16 / D25）
        private static bool IsLineCode(string s)
        {
            if (s == null)
                return false;
            s = s.Trim();
            if (s.Length < 2 || s[0] != (char)68)   // 大写字母 D
                return false;
            for (int i = 1; i < s.Length; i++)
            {
                char c = s[i];
                if (c < (char)48 || c > (char)57)
                    return false;
            }
            return true;
        }

        // 单号类字段（工单号 / 订单号）是不是纯数字：>=6 位、全是数字
        // ⚠️ 源码里不能出现字面单引号，数字用 (char)48 / (char)57
        private static bool IsCodeNumber(string s)
        {
            if (s == null)
                return false;
            s = s.Trim();
            if (s.Length < 6)
                return false;
            for (int i = 0; i < s.Length; i++)
            {
                char c = s[i];
                if (c < (char)48 || c > (char)57)
                    return false;
            }
            return true;
        }

        // 预览：把前几行读到的内容拼成文字，供现场截图回传
        private static string Preview(DataTable sheet, int maxRows)
        {
            StringBuilder sb = new StringBuilder();
            int rows = sheet.Rows.Count < maxRows ? sheet.Rows.Count : maxRows;
            for (int r = 1; r <= rows; r++)
            {
                List<string> cells = new List<string>();
                for (int c = 1; c <= sheet.Columns.Count && cells.Count < 8; c++)
                {
                    string t = GetText(sheet, r, c);
                    if (t != "")
                        cells.Add(c + "=" + t);
                }
                if (cells.Count > 0)
                    sb.AppendLine("r" + r + ": " + String.Join(" | ", cells.ToArray()));
            }
            if (sb.Length == 0)
                sb.AppendLine("(空)");
            return sb.ToString();
        }

        private static string NormalizeDate(string raw)
        {
            if (raw == null)
                return "";
            string s = raw.Trim();
            if (s == "")
                return "";
            if (s.Contains(" "))
                s = s.Split(new char[] { SPACE })[0];
            s = s.Replace("/", "-");
            Match m = Regex.Match(s, @"(\d{4})-(\d{1,2})-(\d{1,2})");
            if (!m.Success)
                return "";
            return m.Groups[1].Value + "-" +
                   m.Groups[2].Value.PadLeft(2, ZERO) + "-" +
                   m.Groups[3].Value.PadLeft(2, ZERO);
        }

        // 一个单元格是不是「月/日」（无年份），例如 ACE 把日期格式单元格读成字符串 11/9
        private static bool TryMonthDay(object v, out int month, out int day)
        {
            month = 0;
            day = 0;
            if (v == null || v == DBNull.Value)
                return false;
            if (v is DateTime)
                return false;                    // 完整日期走 TryDateValue
            string s = Convert.ToString(v).Trim();
            if (s == "")
                return false;
            if (s.IndexOf("/") < 0 && s.IndexOf("-") < 0)
                return false;
            string[] parts = s.Split(new char[] { (char)47, (char)45 });   // 斜杠与横杠
            if (parts.Length != 2)
                return false;
            int m2, d2;
            if (!int.TryParse(parts[0].Trim(), out m2))
                return false;
            if (!int.TryParse(parts[1].Trim(), out d2))
                return false;
            if (m2 < 1 || m2 > 12 || d2 < 1 || d2 > 31)
                return false;
            month = m2;
            day = d2;
            return true;
        }

        // 月日 + 基准日 → 完整日期（跨年时自动调整年份）
        private static string WithYear(int month, int day)
        {
            int year = DateTime.Now.Year;
            DateTime base1 = DateTime.MinValue;
            bool hasBase = false;
            if (_baseDate != "")
            {
                try
                {
                    base1 = DateTime.ParseExact(_baseDate, "yyyy-MM-dd", CultureInfo.InvariantCulture);
                    year = base1.Year;
                    hasBase = true;
                }
                catch
                {
                    hasBase = false;
                }
            }
            DateTime cand;
            try
            {
                cand = new DateTime(year, month, day);
            }
            catch
            {
                return "";
            }
            if (hasBase)
            {
                if (cand < base1.AddDays(-60))
                    cand = cand.AddYears(1);
                else if (cand > base1.AddDays(300))
                    cand = cand.AddYears(-1);
            }
            return cand.ToString("yyyy-MM-dd");
        }

        // 一个单元格是不是日期：DateTime / 序列号(36526~73415) / 日期文字
        private static bool TryDateValue(object v, out string ds)
        {
            ds = "";
            if (v == null || v == DBNull.Value)
                return false;

            if (v is DateTime)
            {
                DateTime dt = (DateTime)v;
                if (dt.Year < 2000 || dt.Year > 2100)
                    return false;
                ds = dt.ToString("yyyy-MM-dd");
                return true;
            }

            string s = Convert.ToString(v).Trim();
            if (s == "")
                return false;

            double oa;
            if (double.TryParse(s, NumberStyles.Any, CultureInfo.InvariantCulture, out oa))
            {
                if (oa < 36526 || oa > 73415)   // 2000-01-01 ~ 2100-12-31
                    return false;
                ds = DateTime.FromOADate(oa).ToString("yyyy-MM-dd");
                return true;
            }

            string[] fmts = new string[] {
                "yyyy-MM-dd", "yyyy/MM/dd", "yyyy/M/d", "yyyyMMdd",
                "yyyy年MM月dd日", "yyyy年M月d日", "MM/dd/yyyy", "M/d/yyyy" };
            DateTime parsed;
            if (DateTime.TryParseExact(s, fmts, CultureInfo.InvariantCulture, DateTimeStyles.None, out parsed))
            {
                if (parsed.Year < 2000 || parsed.Year > 2100)
                    return false;
                ds = parsed.ToString("yyyy-MM-dd");
                return true;
            }
            return false;
        }
    }
}
',
    UIStyle = N'[BackColor|White]'
WHERE MESTxnObjectName = N'ToolingPrepCheck';
GO
-- 自检
SELECT RTRIM(MESTxnObjectName) AS ObjectName, LEN(ISNULL(ObjectScript,'')) AS ScriptLen
FROM dbo.MESTxnObject WITH(NOLOCK) WHERE MESTxnObjectName = N'ToolingPrepCheck';
GO
