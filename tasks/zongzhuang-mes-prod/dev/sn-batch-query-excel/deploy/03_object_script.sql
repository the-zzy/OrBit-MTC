-- ============================================================
-- 03_object_script.sql —— 需求3 SN 批量查询 MES 并回填 Excel
-- 把 ObjectScript.cs 的内容写进 MESTxnObject.ObjectScript
--
-- 生成方式：deploy/build_object_script_sql.py（勿手改，改了脚本请重新生成）
-- 执行顺序：本文件要在 01/02 之后执行（对象 MESTxnObject 必须已存在）
-- ============================================================

SET NOCOUNT ON;

IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObject WITH(NOLOCK)
               WHERE MESTxnObjectName = N'SnBatchQuery')
BEGIN
    RAISERROR(N'对象 SnBatchQuery 不存在，请先执行 02_sn_batch_query_page.sql', 16, 1);
    RETURN;
END

UPDATE dbo.MESTxnObject
SET ObjectScript = N'using System;
using System.Collections.Generic;
using System.Data;
using System.IO;
using System.Text;
using System.Windows.Forms;
/* Excel 用别名导入：System.Windows.Forms 也有 Application，直接 using 会歧义 */
using Excel = Microsoft.Office.Interop.Excel;

namespace ScriptProj
{
    /* ============================================================
     * 需求3：SN 批量查询 MES 并回填 Excel —— 客户端脚本
     * 对象：SnBatchQuery（静态事务对象，PC 端）
     * 放到 MESTxnObject.ObjectScript（namespace ScriptProj / class OrBitClass）
     *
     * 三个按钮：
     *   SnBatchSelectExcel  选 Excel → 读 SN 列 → 写参数 SnBatchSnList 等 → 触发 SnBatchRunQuery
     *   SnBatchRunQuery     走服务端过程 SnBatchQueryDoMethod，结果刷到网格 SnBatchResultList
     *   SnBatchExportExcel  按网格结果回填原 Excel 右侧新增列，另存 xxx_回填.xlsx（不覆盖原文件）
     *
     * 依赖程序集：Microsoft.Office.Interop.Excel.dll
     * ⚠️ 头部必须以 using 开头：客户端解析脚本取类型名，开头不是 using 会取到空类型名，
     *    报 ArgumentException「字符串的长度不能为零」。
     * ============================================================ */
    public class OrBitClass
    {
        /// <summary>
        /// MES事务插件接口全局对象
        /// </summary>
        public OrBitScript.OrBitAPI Scripter = new OrBitScript.OrBitAPI();

        private Infragistics.Win.UltraWinGrid.UltraGrid grid = null;

        /* 暂停 / 运行中标志：跨方法共享（SnBatchPause 置位，SnBatchQueryStart 批次循环开头检查） */
        private static bool _paused = false;
        private static bool _running = false;

        /* 暂停续跑用：暂停时把「清单 / 下一个起始下标 / 已累计结果」留住，
         * 点【暂停/继续】从断点接着查；点【批量查询】则丢弃、从头开始。 */
        private static List<string> _snList = null;
        private static int _nextIndex = 0;
        private static DataTable _master = null;
        private static string _resumeFile = null;

        /* 网格表头（SysText 翻译后的中文）：
         * grid.DataSource = master 之后 UltraGrid 会按 DataTable 重建列，表头会被英文列名覆盖，
         * 所以每次快照前记下 Key → Caption，重绑后按 Key 回写。 */
        private static Dictionary<string, string> _captions = new Dictionary<string, string>();

        /* 导出字段选择窗体的临时句柄 */
        private Form exportForm = null;
        private CheckedListBox exportList = null;
        private List<int> exportPicked = null;

        /* 读 Excel 进度窗体（弹窗，可取消） */
        private Form readForm = null;
        private Label readLabel = null;
        private ProgressBar readBar = null;
        private Button readCancelButton = null;
        private bool _readCancelled = false;

        /* SN 列名候选（按需求表头写法兼容） */
        private static readonly string[] SnHeaderCandidates =
            new string[] { "SN", "sn", "Sn", "条码", "序列号", "SerialNo", "解码板SN", "主板SN", "整机SN" };

        /* 结果网格固定列（与服务端结果集一致，全英文） */
        private const string ColSn = "SnBatchSN";
        private const string ColOrderNo = "SnBatchOrderNo";
        private const string ColMOName = "SnBatchMOName";
        private const string ColOrderQty = "SnBatchOrderQty";
        private const string ColProductName = "SnBatchProductName";
        private const string ColLotSN = "SnBatchLotSN";
        private const string ColLine = "SnBatchLine";
        private const string ColTime = "SnBatchTime";
        private const string ColSite = "SnBatchSite";
        private const string ColStatus = "SnBatchStatus";

        /* 网格显示表头（SysText 翻译后的中文，客户端若用中文建列则按这个匹配） */
        private const string CapSn = "SN";
        private const string CapOrderNo = "订单号";
        private const string CapMOName = "工单号";
        private const string CapOrderQty = "订单数量";
        private const string CapProductName = "产品名称";
        private const string CapLotSN = "批号";
        private const string CapLine = "生产线体";
        private const string CapTime = "生产时间";
        private const string CapSite = "站点";
        private const string CapStatus = "状态";

        public void ScriptLoad()
        {
            try
            {
                /* 网格控件名跟网格参数名一致；个别客户端版本用 DataGrid，兜底再试一次 */
                try
                {
                    grid = (Infragistics.Win.UltraWinGrid.UltraGrid)Scripter.MESTxnPanel.Controls["SnBatchResultList"];
                }
                catch
                {
                    grid = null;
                }

                if (grid == null)
                {
                    grid = (Infragistics.Win.UltraWinGrid.UltraGrid)Scripter.MESTxnPanel.Controls["DataGrid"];
                }

                if (grid != null)
                {
                    /* 网格拉满：跟随面板大小，窗口拉大就跟着长 */
                    Scripter.MESTxnPanel.Resize += new EventHandler(this.pan_Resize);
                    FitGrid();
                }
            }
            catch
            {
                grid = null;
            }
        }

        /// <summary>
        /// 网格铺满面板剩余空间
        /// </summary>
        private void FitGrid()
        {
            try
            {
                if (grid == null)
                    return;

                int top = grid.Top;
                int left = grid.Left;
                int h = Scripter.MESTxnPanel.Height - top - 5;
                int w = Scripter.MESTxnPanel.Width - left - 5;

                if (h > 100)
                    grid.Height = h;
                if (w > 200)
                    grid.Width = w;
            }
            catch
            {
            }
        }

        /// <summary>
        /// 面板尺寸变化时重排网格
        /// </summary>
        private void pan_Resize(object sender, EventArgs e)
        {
            FitGrid();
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
                if (ButtonName == "SnBatchSelectExcel")
                {
                    SnBatchSelectExcel();
                }
                else if (ButtonName == "SnBatchQueryStart")
                {
                    SnBatchQueryStart();
                }
                else if (ButtonName == "SnBatchExportExcel")
                {
                    SnBatchExportExcel();
                }
                else if (ButtonName == "SnBatchPause")
                {
                    SnBatchPause();
                }
            }
            catch (Exception ex)
            {
                MessageBox.Show(ex.Message, Scripter.PlugInCommand);
            }
        }

        /* ============================================================
         * 选 Excel：读 SN 列，拼成换行分隔的 SN 清单写进隐藏参数 SnList
         * ============================================================ */
        private void SnBatchSelectExcel()
        {
            /* 查询跑着的时候不能换文件：每批末尾有 DoEvents，点得到按钮，
             * 不拦住会和正在跑的批次循环抢 _master / 断点（2026-12-04） */
            if (_running)
            {
                Scripter.ShowMessage("查询正在运行，请先点【暂停/继续】暂停，再换文件。", false);
                return;
            }

            OpenFileDialog dlg = new OpenFileDialog();
            dlg.Filter = "文档(*.xls;*.xlsx)|*.xls;*.xlsx|所有文件(*.*)|*.*";
            dlg.RestoreDirectory = true;

            if (dlg.ShowDialog() != DialogResult.OK)
                return;
            if (String.IsNullOrEmpty(dlg.FileName))
                return;

            /* 只记路径，不读数据：真正读 Excel 在点【批量查询】的时候 */
            Scripter.SetParameterValue("SnBatchExcelPath", dlg.FileName);

            /* 换了文件，旧的暂停断点作废 */
            _snList = null;
            _nextIndex = 0;
            _master = null;
            _resumeFile = null;

            Scripter.ShowMessage("已选择文件：" + dlg.FileName + "，点【批量查询】开始查询。", false);
        }

        /* ============================================================
         * 批量查询：读 Excel → 分批送服务端暂存 → 一次查询刷网格
         *
         * 为什么分批：客户端一次只能带约 200 条 SN（实测 400 条只回 236 行），
         * 所以每批只送 50 条给服务端暂存（方法 SnBatchStageSN），
         * 全部送完后用同一个批次令牌调 SnBatchRunQuery，服务端一次取走全部 SN 查询。
         * ============================================================ */
        private void SnBatchQueryStart()
        {
            /* 防重入：每批末尾 Application.DoEvents() 期间按钮点得到，
             * 不拦住会出现两个批次循环同时写网格和断点（2026-12-04） */
            if (_running)
            {
                Scripter.ShowMessage("查询正在运行，请先点【暂停/继续】暂停。", false);
                return;
            }

            string fileUrl = Scripter.GetParameterValue("SnBatchExcelPath");
            if (String.IsNullOrEmpty(fileUrl))
            {
                MessageBox.Show("请先点【选择Excel】选择文件！", Scripter.PlugInCommand);
                return;
            }
            if (!File.Exists(fileUrl))
            {
                MessageBox.Show("Excel 文件不存在：" + fileUrl, Scripter.PlugInCommand);
                return;
            }

            DataSet ds = null;
            /* 读 Excel 期间置 running：进度弹窗是 Show 非模态，DoEvents 期间再点按钮不能重入 */
            _running = true;
            try
            {
                ds = ReadExcelData(fileUrl, null);
            }
            finally
            {
                _running = false;
            }
            if (ds == null)
                return;   /* 用户在进度弹窗点了取消（已提示） */
            if (ds.Tables.Count == 0 || ds.Tables[0].Rows.Count < 1)
            {
                MessageBox.Show("Excel 里没有读到数据！", Scripter.PlugInCommand);
                return;
            }

            DataTable dt = ds.Tables[0];

            /* 找 SN 列：表头**不一定在第一行**（2026-12-04 实例：表头在第 5 行）。
               在前 20 行里找含 SN 关键字的表头行，再在该行里定位列；
               取值按**列名**（F5…），避免 OleDb 省略空列导致索引错位。 */
            int headerRow = -1;
            string snColName = "";
            int maxRow = dt.Rows.Count < 20 ? dt.Rows.Count : 20;
            for (int r = 0; r < maxRow && headerRow < 0; r++)
            {
                for (int c = 0; c < dt.Columns.Count; c++)
                {
                    string head = Convert.ToString(dt.Rows[r][c]).Trim();
                    if (head == "")
                        continue;
                    if (IsSnHeader(head))
                    {
                        headerRow = r;
                        snColName = dt.Columns[c].ColumnName;
                        break;
                    }
                }
            }
            if (headerRow < 0)
            {
                MessageBox.Show("Excel 里没有找到 SN 列（表头可用：SN / 条码 / 序列号）！", Scripter.PlugInCommand);
                return;
            }
            int snCol = dt.Columns[snColName].Ordinal;

            /* 拼 SN 清单（去重、去空） */
            List<string> snList = new List<string>();
            Dictionary<string, bool> seen = new Dictionary<string, bool>();
            for (int r = headerRow + 1; r < dt.Rows.Count; r++)
            {
                string sn = Convert.ToString(dt.Rows[r][snCol]).Trim();
                if (sn == "")
                    continue;
                if (seen.ContainsKey(sn))
                    continue;
                seen.Add(sn, true);
                snList.Add(sn);
            }

            if (snList.Count == 0)
            {
                MessageBox.Show("Excel 的 SN 列是空的！", Scripter.PlugInCommand);
                return;
            }

            /* SN 列号留给导出回填用（0 基索引，与导出那段 snColIndex + 1 对齐） */
            int snExcelCol = 0;
            int.TryParse(snColName.Substring(1), out snExcelCol);
            Scripter.SetParameterValue("SnBatchColIndex", Math.Max(snExcelCol - 1, 0).ToString());

            /* ============================================================
             * 逐批「暂存 + 查询」，每批返回页面，客户端累积
             *
             * 为什么不在服务端累积：网格刷新是**替换**语义（已实测确认），
             * 每批都调 SnBatchRunQuery 的话网格只剩最后一批。
             * 所以服务端只管「查本批、返回本批」，累积在客户端做：
             * 每批查完把网格数据快照进 master，再把 master 绑回网格。
             *
             * 为什么逐批而不是全量暂存后一次查：一次大查询没法暂停、也没进度，
             * 跨库时更容易卡死。逐批后每批之间都能响应暂停按钮。
             * ============================================================ */
            /* 每次点【批量查询】都从头开始；暂停后的续跑走【暂停/继续】按钮 */
            _snList = null;
            _nextIndex = 0;
            _master = null;
            _resumeFile = null;
            _captions.Clear();          /* 表头重新从服务端结果集取 */
            RunBatches(snList, 0, null, fileUrl);
        }

        /* ============================================================
         * 逐批「暂存 + 查询」循环。
         * startIndex / master 供暂停后续跑：续跑时从断点接着查，已累计结果不清。
         * ============================================================ */
        private void RunBatches(List<string> snList, int startIndex, DataTable master, string fileUrl)
        {
            const int chunkSize = 100;         // 客户端传参上限约 200 条，100 条安全（2026-12-14 从 50 扩到 100）
            int total = snList.Count;
            int done = startIndex;
            int batchNo = startIndex / chunkSize;

            _paused = false;
            _running = true;
            _snList = snList;
            _resumeFile = fileUrl;
            _master = master;
            _nextIndex = startIndex;

            try
            {
                for (int i = startIndex; i < total; i += chunkSize)
                {
                    /* 每批开头检查暂停；暂停后保留已查结果，直接退出循环 */
                    if (_paused)
                    {
                        Scripter.ShowMessage("已暂停：已查 " + done + " / " + total
                            + " 个 SN，网格 " + (master == null ? 0 : master.Rows.Count)
                            + " 行。点【暂停/继续】接着查，点【批量查询】从头开始。", false);
                        break;
                    }

                    batchNo++;
                    int n = Math.Min(chunkSize, total - i);

                    StringBuilder sb = new StringBuilder();
                    for (int k = 0; k < n; k++)
                    {
                        if (k > 0)
                            sb.Append("\r\n");
                        sb.Append(snList[i + k]);
                    }

                    /* 本批一个令牌：暂存 + 查询用同一个 */
                    string token = Guid.NewGuid().ToString("N").Substring(0, 12).ToUpper();

                    Scripter.SetParameterValue("SnBatchSnChunk", sb.ToString());
                    Scripter.SetParameterValue("SnBatchRunToken", token);
                    Scripter.RunMethod("SnBatchStageSN");

                    Scripter.SetParameterValue("SnBatchRunToken", token);
                    Scripter.RunMethod("SnBatchRunQuery");

                    /* 本批结果快照进 master，再绑回网格（否则下一批刷新会把本批挤掉） */
                    CaptureCaptions();
                    DataTable batch = SnapshotGrid();
                    if (batch != null && batch.Rows.Count > 0)
                    {
                        if (master == null)
                            master = batch;
                        else
                            master.Merge(batch, true, MissingSchemaAction.Add);   // 列并集
                    }
                    if (master != null && grid != null)
                    {
                        grid.DataSource = master;
                        ApplyCaptions();      /* 重绑后表头会被英文列名覆盖，回写中文 */
                    }

                    done += n;
                    _nextIndex = i + n;       // 断点：下一批从这里开始
                    _master = master;
                    int pct = (int)(done * 100L / total);
                    Scripter.SetParameterValue("SnBatchProgress", done + " / " + total + "（" + pct + "%）");
                    Scripter.ShowMessage("第 " + batchNo + " 批完成：已查 " + done + " / " + total
                        + " 个 SN（" + pct + "%），累计 "
                        + (master == null ? 0 : master.Rows.Count) + " 行。", false);

                    /* 必须让 UI 处理消息，否则暂停按钮点不动、界面假死 */
                    Application.DoEvents();
                }

                /* 按「已查完」判完成，不按 _paused：
                 * 暂停请求落在最后一批时，循环正常退出但断点会停在末尾，
                 * 再点【暂停/继续】只会提示「没有可继续的任务」，状态卡住（2026-12-04） */
                if (done >= total)
                {
                    /* 跑完了：先出结果汇总，再清断点，【暂停/继续】不再续跑 */
                    string summary = BuildSummary(master, total);

                    _snList = null;
                    _nextIndex = 0;
                    _master = null;
                    _resumeFile = null;

                    /* 汇总三处都留：页面进度参数（一直看得见）、提示条、弹窗（跑完看一眼） */
                    Scripter.SetParameterValue("SnBatchProgress", summary);
                    Scripter.ShowMessage("查询完成：" + summary, false);
                    MessageBox.Show(summary, Scripter.PlugInCommand);
                }
            }
            finally
            {
                _running = false;
            }
        }

        /* ============================================================
         * 结果汇总：按站点统计成功数 + 未查到 / 查询失败
         * 口径：「成功」= 状态「命中」，站点取 SnBatchSite 列。
         * 同一 SN 只在一个站点命中（首发即止），所以各地成功数相加 = 命中总数。
         * ============================================================ */
        private string BuildSummary(DataTable master, int total)
        {
            int sz = 0, mx = 0, vn = 0, notFound = 0, failed = 0, other = 0;

            if (master != null && master.Columns.Contains(ColSite) && master.Columns.Contains(ColStatus))
            {
                for (int i = 0; i < master.Rows.Count; i++)
                {
                    string site = Convert.ToString(master.Rows[i][ColSite]).Trim();
                    string st = Convert.ToString(master.Rows[i][ColStatus]).Trim();

                    if (st == "命中")
                    {
                        if (site == "深圳") sz++;
                        else if (site == "墨西哥") mx++;
                        else if (site == "越南") vn++;
                        else other++;
                    }
                    else if (st == "未查到") notFound++;
                    else if (st == "查询失败") failed++;
                    else other++;
                }
            }

            string s = "深圳 " + sz + " 成功，墨西哥 " + mx + " 成功，越南 " + vn + " 成功，未查到 " + notFound;
            if (failed > 0)
                s = s + "，查询失败 " + failed;
            if (other > 0)
                s = s + "，其它 " + other;
            s = s + "（共 " + total + " 个 SN）";
            return s;
        }

        /* ============================================================
         * 暂停 / 继续（页面按钮 SnBatchPause 触发）
         * 运行中：只置标志位，真正的退出在 RunBatches 的批次循环开头。
         * 没在跑且有断点：从断点续跑（已累计结果不清）。
         * ============================================================ */
        private void SnBatchPause()
        {
            if (_running)
            {
                _paused = !_paused;
                Scripter.ShowMessage(_paused ? "已请求暂停，本批查完就停……" : "已取消暂停。", false);
                return;
            }

            /* 没在跑：有断点就接着查，没有就提示 */
            if (_snList == null || _nextIndex <= 0 || _nextIndex >= _snList.Count)
            {
                Scripter.ShowMessage("当前没有在跑的查询，也没有可继续的暂停任务。", false);
                return;
            }

            Scripter.ShowMessage("继续上次暂停的查询：从第 " + (_nextIndex + 1) + " 个 SN 开始。", false);
            RunBatches(_snList, _nextIndex, _master, _resumeFile);
        }

        /* ============================================================
         * 把当前网格数据快照成 DataTable（跨批累积用）
         * UltraGrid 没有 Columns 属性，列一律从 DisplayLayout.Bands[0].Columns 取。
         * ============================================================ */
        private DataTable SnapshotGrid()
        {
            if (grid == null)
                return null;

            DataTable t = new DataTable();
            List<string> keys = new List<string>();
            foreach (Infragistics.Win.UltraWinGrid.UltraGridColumn col in grid.DisplayLayout.Bands[0].Columns)
            {
                if (!t.Columns.Contains(col.Key))
                {
                    t.Columns.Add(col.Key, typeof(string));
                    keys.Add(col.Key);
                }
            }

            /* SN 列位置：服务端「没有有效的 SN」「请至少勾选一个站点」两个分支会返回一行空值，
             * 这行不能并进累计（2026-12-04） */
            int snIdx = keys.IndexOf(ColSn);

            for (int i = 0; i < grid.Rows.Count; i++)
            {
                Infragistics.Win.UltraWinGrid.UltraGridRow row = grid.Rows[i];

                if (snIdx >= 0)
                {
                    object sv = row.Cells[keys[snIdx]].Value;
                    if (sv == null || sv == DBNull.Value || Convert.ToString(sv).Trim() == "")
                        continue;
                }

                DataRow dr = t.NewRow();
                for (int c = 0; c < keys.Count; c++)
                {
                    object v = row.Cells[keys[c]].Value;
                    dr[c] = (v == null || v == DBNull.Value) ? "" : Convert.ToString(v);
                }
                t.Rows.Add(dr);
            }
            return t;
        }

        /* ---------- 网格表头：记下 / 回写（重绑 DataSource 会丢中文表头） ---------- */
        private void CaptureCaptions()
        {
            if (grid == null)
                return;
            try
            {
                foreach (Infragistics.Win.UltraWinGrid.UltraGridColumn col in grid.DisplayLayout.Bands[0].Columns)
                {
                    string key = Convert.ToString(col.Key);
                    string cap = Convert.ToString(col.Header.Caption);
                    if (!String.IsNullOrEmpty(key) && !String.IsNullOrEmpty(cap) && !_captions.ContainsKey(key))
                        _captions.Add(key, cap);
                }
            }
            catch
            {
            }
        }

        private void ApplyCaptions()
        {
            if (grid == null)
                return;
            try
            {
                foreach (Infragistics.Win.UltraWinGrid.UltraGridColumn col in grid.DisplayLayout.Bands[0].Columns)
                {
                    string cap;
                    if (_captions.TryGetValue(Convert.ToString(col.Key), out cap) && !String.IsNullOrEmpty(cap))
                        col.Header.Caption = cap;
                }
            }
            catch
            {
            }
        }

        /* ============================================================
         * 导出回填：把网格结果写回原 Excel 右侧新增列，另存不覆盖
         * ============================================================ */
        private void SnBatchExportExcel()
        {
            /* 跑着的时候网格还在变，导出会拿到半截数据（2026-12-04） */
            if (_running)
            {
                Scripter.ShowMessage("查询正在运行，请先点【暂停/继续】暂停，再导出。", false);
                return;
            }

            string fileUrl = Scripter.GetParameterValue("SnBatchExcelPath");
            if (String.IsNullOrEmpty(fileUrl))
            {
                MessageBox.Show("请先选择 Excel 文件！", Scripter.PlugInCommand);
                return;
            }
            if (!File.Exists(fileUrl))
            {
                MessageBox.Show("原 Excel 文件不存在：" + fileUrl, Scripter.PlugInCommand);
                return;
            }
            if (grid == null || grid.Rows.Count <= 0)
            {
                MessageBox.Show("网格没有数据，请先查询！", Scripter.PlugInCommand);
                return;
            }

            /* 网格列清单（动态）：固定列 + 各采集项列，列名取网格实际表头 */
            List<string> colKeys = new List<string>();
            List<string> colHeaders = new List<string>();

            foreach (Infragistics.Win.UltraWinGrid.UltraGridColumn col in grid.DisplayLayout.Bands[0].Columns)
            {
                string key = Convert.ToString(col.Key);
                string caption = Convert.ToString(col.Header.Caption);
                if (String.IsNullOrEmpty(key))
                    continue;
                colKeys.Add(key);
                colHeaders.Add(String.IsNullOrEmpty(caption) ? key : caption);
            }

            if (colKeys.Count == 0)
            {
                MessageBox.Show("网格没有列，请先查询！", Scripter.PlugInCommand);
                return;
            }

            /* ---------- 导出前选字段：勾选要写到 Excel 的列 ----------
             * 返回 null = 用户取消；弹窗不可用时退回全选。
             * 选中的列按网格顺序排列，写到原文件右侧新增列。 */
            List<int> picked = PickExportColumns(colKeys, colHeaders);
            if (picked == null)
            {
                MessageBox.Show("已取消导出。", Scripter.PlugInCommand);
                return;
            }

            /* ---------- 选导出路径（2026-12-04）----------
             * 默认原文件旁边的 xxx_回填.xlsx，可以改目录和文件名；
             * 弹窗不可用时退回默认路径，不中断导出。 */
            string outPath = Path.Combine(Path.GetDirectoryName(fileUrl),
                                          Path.GetFileNameWithoutExtension(fileUrl) + "_回填.xlsx");
            bool pathPicked = false;
            try
            {
                SaveFileDialog sfd = new SaveFileDialog();
                sfd.Title = "选择导出文件";
                sfd.Filter = "Excel 工作簿(*.xlsx)|*.xlsx";
                sfd.FileName = Path.GetFileNameWithoutExtension(fileUrl) + "_回填.xlsx";
                try { sfd.InitialDirectory = Path.GetDirectoryName(fileUrl); }
                catch { }
                sfd.OverwritePrompt = true;
                sfd.RestoreDirectory = true;

                if (sfd.ShowDialog() == DialogResult.OK && !String.IsNullOrEmpty(sfd.FileName))
                {
                    outPath = sfd.FileName;
                    pathPicked = true;
                }
            }
            catch
            {
                pathPicked = true;   /* 弹窗不可用 → 用默认路径继续 */
            }

            if (!pathPicked)
            {
                MessageBox.Show("已取消导出。", Scripter.PlugInCommand);
                return;
            }

            /* 固定存成 xlsx（SaveAs 用格式 51）；用户手填了别的扩展名就补上 */
            if (!outPath.EndsWith(".xlsx", StringComparison.OrdinalIgnoreCase))
                outPath = outPath + ".xlsx";

            /* 不允许存回原文件：原文件正被 Excel 打开着，SaveAs 到同一路径会写坏 */
            try
            {
                if (String.Equals(Path.GetFullPath(outPath), Path.GetFullPath(fileUrl), StringComparison.OrdinalIgnoreCase))
                {
                    MessageBox.Show("导出文件不能选原文件，请换一个名字。", Scripter.PlugInCommand);
                    return;
                }
            }
            catch
            {
            }

            /* 被勾选列里「状态」列的位置（没有则 -1，未命中行不写状态） */
            int statusIdx = -1;
            for (int k = 0; k < picked.Count; k++)
            {
                int ci = picked[k];
                if (String.Compare(colKeys[ci], ColStatus, StringComparison.OrdinalIgnoreCase) == 0
                    || String.Compare(colHeaders[ci], CapStatus, StringComparison.OrdinalIgnoreCase) == 0)
                {
                    statusIdx = k;
                    break;
                }
            }

            /* 网格结果 → 字典（SN → 一行），顺序与网格列一致 */
            Dictionary<string, string[]> map = new Dictionary<string, string[]>();
            for (int i = 0; i < grid.Rows.Count; i++)
            {
                string sn = GetCellText(i, ColSn, CapSn);
                if (String.IsNullOrEmpty(sn))
                    continue;

                string[] vals = new string[colKeys.Count];
                for (int c = 0; c < colKeys.Count; c++)
                {
                    vals[c] = GetCellText(i, colKeys[c], colHeaders[c]);
                }
                map[sn] = vals;
            }

            /* SN 列在原文件里的列号（0 基）+ 表头所在行 */
            int snColIndex = 0;
            int.TryParse(Scripter.GetParameterValue("SnBatchColIndex"), out snColIndex);

            /* 导出进度弹窗（可取消）：每 200 行一块回填，块间刷新进度/响应取消 */
            _readCancelled = false;
            _running = true;
            ShowProgressForm("正在导出 Excel", "正在打开 Excel…");

            Excel.Application excel = null;
            Excel.Workbook book = null;
            Excel.Worksheet sheet = null;
            try
            {
                excel = new Excel.Application();
                excel.Visible = false;
                excel.DisplayAlerts = false;

                /* 只传文件名，其余参数走默认（不用 Missing，客户端编译器认不到） */
                book = excel.Workbooks.Open(fileUrl);
                sheet = book.Worksheets[1] as Excel.Worksheet;
                if (sheet == null)
                {
                    CloseProgressForm();
                    MessageBox.Show("Excel 打不开工作表！", Scripter.PlugInCommand);
                    return;
                }
                UpdateProgressForm("正在定位表头…", 0, 1);
                Application.DoEvents();

                /* 定位 SN 列：从第一行开始找到表头行与列 */
                int headerRow = 1;
                int snCol = -1;
                for (int r = 1; r <= 10 && snCol < 0; r++)
                {
                    for (int c = 1; c <= sheet.UsedRange.Columns.Count; c++)
                    {
                        string head = Convert.ToString(Cell(sheet, r, c).Text).Trim();
                        for (int k = 0; k < SnHeaderCandidates.Length; k++)
                        {
                            if (String.Compare(head, SnHeaderCandidates[k], StringComparison.OrdinalIgnoreCase) == 0)
                            {
                                snCol = c;
                                headerRow = r;
                                break;
                            }
                        }
                        if (snCol > 0)
                            break;
                    }
                }
                if (snCol < 0)
                {
                    /* 兜底：用选择时记录的列号（0 基 → 1 基） */
                    snCol = snColIndex + 1;
                }

                int lastRow = sheet.UsedRange.Row + sheet.UsedRange.Rows.Count - 1;
                int lastCol = sheet.UsedRange.Column + sheet.UsedRange.Columns.Count - 1;

                /* 右侧按网格实际列追加（固定列 + 各采集项列），表头取网格表头 */
                int writeCol = lastCol + 1;

                /* 先把回填区整列设成文本格式，再写值：
                 * 采集值里全是数字的（如 快安卡 2010142773000001、电源适配器 20101427733082400110）
                 * 不设文本会被 Excel 当数值，显示成 2.01E+15 */
                for (int c = 0; c < picked.Count; c++)
                {
                    Cell(sheet, headerRow, writeCol + c).EntireColumn.NumberFormat = "@";
                }

                /* 表头一行整块写（一次 COM 调用） */
                object[,] hdrArr = new object[1, picked.Count];
                for (int c = 0; c < picked.Count; c++)
                    hdrArr[0, c] = colHeaders[picked[c]];
                WriteRangeArray(sheet, headerRow, writeCol, 1, picked.Count, hdrArr);

                /* 按 SN 回填：每 200 行一块，SN 列整块读、回填值整块写（数组一次过 COM）。
                 * 逐格读写每格一次 COM 往返，几千行会慢到分钟级；整块后 COM 调用少 2–3 个数量级。 */
                int hit = 0;
                int totalFill = lastRow - headerRow;
                if (totalFill < 1)
                    totalFill = 1;
                const int exChunk = 200;
                for (int r0 = headerRow + 1; r0 <= lastRow; r0 += exChunk)
                {
                    if (_readCancelled)
                        break;
                    int r1 = r0 + exChunk - 1;
                    if (r1 > lastRow)
                        r1 = lastRow;
                    int rc = r1 - r0 + 1;

                    UpdateProgressForm("正在回填第 " + r1 + " / " + lastRow
                                     + " 行，已命中 " + hit + " 条…", r1 - headerRow, totalFill);
                    Application.DoEvents();
                    if (_readCancelled)
                        break;

                    /* SN 列本块整块读（Value2 一列即二维数组，单格时是标量） */
                    object[,] snVals = null;
                    Excel.Range snRange = null;
                    Excel.Range sc1 = null;
                    Excel.Range sc2 = null;
                    try
                    {
                        sc1 = Cell(sheet, r0, snCol);
                        sc2 = Cell(sheet, r1, snCol);
                        snRange = sheet.Range[sc1, sc2] as Excel.Range;
                        if (snRange != null)
                        {
                            object rawSn = snRange.Value2;
                            snVals = rawSn as object[,];
                            if (snVals == null)
                            {
                                snVals = new object[2, 2];
                                snVals[1, 1] = rawSn;
                            }
                        }
                    }
                    finally
                    {
                        try { if (snRange != null) System.Runtime.InteropServices.Marshal.FinalReleaseComObject(snRange); } catch { }
                        try { if (sc1 != null) System.Runtime.InteropServices.Marshal.FinalReleaseComObject(sc1); } catch { }
                        try { if (sc2 != null) System.Runtime.InteropServices.Marshal.FinalReleaseComObject(sc2); } catch { }
                    }
                    if (snVals == null)
                        continue;

                    object[,] outArr = new object[rc, picked.Count];
                    bool anyWrite = false;
                    for (int i = 0; i < rc; i++)
                    {
                        string sn = ToCellText(snVals[i + 1, 1]).Trim();
                        if (sn == "")
                            continue;
                        string[] row;
                        if (map.TryGetValue(sn, out row))
                        {
                            for (int c = 0; c < picked.Count; c++)
                                outArr[i, c] = row[picked[c]];
                            hit++;
                            anyWrite = true;
                        }
                        else if (statusIdx >= 0)
                        {
                            /* 未命中的行：在勾选出来的「状态」列标「未查到」；
                             * 没勾状态列就不写 */
                            outArr[i, statusIdx] = "未查到";
                            anyWrite = true;
                        }
                    }
                    if (anyWrite)
                        WriteRangeArray(sheet, r0, writeCol, rc, picked.Count, outArr);
                }

                if (_readCancelled)
                {
                    CloseProgressForm();
                    MessageBox.Show("已取消导出。", Scripter.PlugInCommand);
                    return;
                }

                UpdateProgressForm("正在保存到：" + Path.GetFileName(outPath) + " …", totalFill, totalFill);
                Application.DoEvents();
                if (_readCancelled)
                {
                    CloseProgressForm();
                    MessageBox.Show("已取消导出。", Scripter.PlugInCommand);
                    return;
                }

                /* 另存到上面选好的路径（默认 xxx_回填.xlsx，不覆盖原文件）
                 * 文件格式用数字 51（xlOpenXMLWorkbook），不写枚举名：
                 * 客户端那份 Excel PIA 的 XlFileFormat 没有 xlOpenXMLWorkbook 成员 */
                book.SaveAs(outPath, 51);

                CloseProgressForm();
                Scripter.ShowMessage("已导出 " + outPath + "，命中 " + hit + " 条。", false);
            }
            catch (Exception ex)
            {
                CloseProgressForm();
                MessageBox.Show(ex.Message, Scripter.PlugInCommand);
            }
            finally
            {
                CloseProgressForm();
                _running = false;
                if (book != null)
                {
                    book.Close(false);
                    book = null;
                }
                if (excel != null)
                {
                    excel.Quit();
                    excel = null;
                }
                sheet = null;
                GC.Collect();
            }
        }

        /* ============================================================
         * 导出字段选择：弹一个可勾选列表，选要写到 Excel 的列
         *
         * 返回：列索引列表（按网格列顺序）；null = 用户取消。
         * 弹窗不可用（宿主不允许自绘窗体）时退回全选，导出不中断。
         *
         * 客户端编译器是老版 C#：不用 lambda / var / 对象初始化器，
         * 事件一律挂具名方法。
         * ============================================================ */
        private List<int> PickExportColumns(List<string> colKeys, List<string> colHeaders)
        {
            List<int> all = new List<int>();
            for (int i = 0; i < colKeys.Count; i++)
                all.Add(i);

            try
            {
                exportForm = new Form();
                exportForm.Text = "选择要导出的字段";
                exportForm.StartPosition = FormStartPosition.CenterScreen;
                exportForm.ClientSize = new System.Drawing.Size(430, 430);
                exportForm.MinimizeBox = false;
                exportForm.MaximizeBox = false;

                exportList = new CheckedListBox();
                exportList.Location = new System.Drawing.Point(10, 10);
                exportList.Size = new System.Drawing.Size(410, 330);
                exportList.CheckOnClick = true;
                for (int i = 0; i < colHeaders.Count; i++)
                    exportList.Items.Add(colHeaders[i]);
                for (int i = 0; i < colHeaders.Count; i++)
                    exportList.SetItemChecked(i, true);

                Button btnAll = new Button();
                btnAll.Text = "全选";
                btnAll.Location = new System.Drawing.Point(10, 350);
                btnAll.Size = new System.Drawing.Size(75, 28);
                btnAll.Click += new EventHandler(this.OnExportAll);

                Button btnNone = new Button();
                btnNone.Text = "全不选";
                btnNone.Location = new System.Drawing.Point(92, 350);
                btnNone.Size = new System.Drawing.Size(75, 28);
                btnNone.Click += new EventHandler(this.OnExportNone);

                Button btnInv = new Button();
                btnInv.Text = "反选";
                btnInv.Location = new System.Drawing.Point(174, 350);
                btnInv.Size = new System.Drawing.Size(75, 28);
                btnInv.Click += new EventHandler(this.OnExportInvert);

                Button btnOk = new Button();
                btnOk.Text = "确定导出";
                btnOk.Location = new System.Drawing.Point(256, 350);
                btnOk.Size = new System.Drawing.Size(85, 28);
                btnOk.Click += new EventHandler(this.OnExportOk);

                Button btnCancel = new Button();
                btnCancel.Text = "取消";
                btnCancel.Location = new System.Drawing.Point(348, 350);
                btnCancel.Size = new System.Drawing.Size(72, 28);
                btnCancel.Click += new EventHandler(this.OnExportCancel);

                exportForm.Controls.Add(exportList);
                exportForm.Controls.Add(btnAll);
                exportForm.Controls.Add(btnNone);
                exportForm.Controls.Add(btnInv);
                exportForm.Controls.Add(btnOk);
                exportForm.Controls.Add(btnCancel);

                exportPicked = null;
                exportForm.ShowDialog();

                if (exportPicked != null)
                    return exportPicked;

                return null;   /* 用户取消 */
            }
            catch
            {
                return all;   /* 弹窗不可用 → 全选导出 */
            }
            finally
            {
                exportList = null;
                exportForm = null;
            }
        }

        private void OnExportAll(object sender, EventArgs e)
        {
            if (exportList == null)
                return;
            for (int i = 0; i < exportList.Items.Count; i++)
                exportList.SetItemChecked(i, true);
        }

        private void OnExportNone(object sender, EventArgs e)
        {
            if (exportList == null)
                return;
            for (int i = 0; i < exportList.Items.Count; i++)
                exportList.SetItemChecked(i, false);
        }

        private void OnExportInvert(object sender, EventArgs e)
        {
            if (exportList == null)
                return;
            for (int i = 0; i < exportList.Items.Count; i++)
                exportList.SetItemChecked(i, !exportList.GetItemChecked(i));
        }

        private void OnExportOk(object sender, EventArgs e)
        {
            if (exportList == null)
                return;

            List<int> sel = new List<int>();
            for (int i = 0; i < exportList.Items.Count; i++)
            {
                if (exportList.GetItemChecked(i))
                    sel.Add(i);
            }

            if (sel.Count == 0)
            {
                MessageBox.Show("请至少选择一个导出字段！", Scripter.PlugInCommand);
                return;
            }

            exportPicked = sel;
            if (exportForm != null)
                exportForm.Close();
        }

        private void OnExportCancel(object sender, EventArgs e)
        {
            exportPicked = null;
            if (exportForm != null)
                exportForm.Close();
        }

        /* ---------- 取单元格 ----------
         * 客户端那份旧 Excel PIA 的 Cells[r,c] 返回 object，要显式转成 Range 才能取 Text/Value2 */
        private static Excel.Range Cell(Excel.Worksheet sheet, int row, int col)
        {
            return sheet.Cells[row, col] as Excel.Range;
        }

        /* ---------- 整块写值 ----------
         * arr 是 rows × cols 的 object[,]（0 基，与 Range.Value2 数组下标 1 基不同，内部已对应）。
         * 一次 COM 调用写完；单格时要传标量，传二维数组 Excel 会拒。 */
        private static void WriteRangeArray(Excel.Worksheet sheet, int row0, int col0, int rows, int cols, object[,] arr)
        {
            Excel.Range c1 = null;
            Excel.Range c2 = null;
            Excel.Range rng = null;
            try
            {
                c1 = Cell(sheet, row0, col0);
                c2 = Cell(sheet, row0 + rows - 1, col0 + cols - 1);
                rng = sheet.Range[c1, c2] as Excel.Range;
                if (rng == null)
                    return;
                if (rows == 1 && cols == 1)
                    rng.Value2 = arr[0, 0];
                else
                    rng.Value2 = arr;
            }
            finally
            {
                try { if (rng != null) System.Runtime.InteropServices.Marshal.FinalReleaseComObject(rng); } catch { }
                try { if (c1 != null) System.Runtime.InteropServices.Marshal.FinalReleaseComObject(c1); } catch { }
                try { if (c2 != null) System.Runtime.InteropServices.Marshal.FinalReleaseComObject(c2); } catch { }
            }
        }

        /* ---------- 网格取单元格文本 ---------- */
        private string GetCellText(int rowIndex, string columnKey, string columnCaption)
        {
            try
            {
                Infragistics.Win.UltraWinGrid.UltraGridRow row = grid.Rows[rowIndex];

                /* UltraGrid 没有 Columns 属性，列一律从 DisplayLayout.Bands[0].Columns 取 */
                foreach (Infragistics.Win.UltraWinGrid.UltraGridColumn col in grid.DisplayLayout.Bands[0].Columns)
                {
                    /* 先按列 Key 匹配（结果集列名，全英文），再按显示表头匹配（SysText 翻译后的中文） */
                    if (String.Compare(Convert.ToString(col.Key), columnKey, StringComparison.OrdinalIgnoreCase) == 0
                        || String.Compare(Convert.ToString(col.Header.Caption), columnCaption, StringComparison.OrdinalIgnoreCase) == 0)
                    {
                        return Convert.ToString(row.Cells[col].Text).Trim();
                    }
                }
            }
            catch
            {
            }
            return "";
        }

        /* ---------- 读 Excel（首个工作表） ---------- */
        /* SN 表头判定：精确匹配候选优先，再包含兜底（SN序列号 / 主板SN / 条码…） */
        private static bool IsSnHeader(string head)
        {
            for (int k = 0; k < SnHeaderCandidates.Length; k++)
            {
                if (String.Compare(head, SnHeaderCandidates[k], StringComparison.OrdinalIgnoreCase) == 0)
                    return true;
            }
            string h = head.ToUpper();
            if (h.Contains("SN") || h.Contains("条码") || h.Contains("序列号"))
                return true;
            return false;
        }

        /* ---------- 读 Excel（首个工作表）：走 Excel COM，不依赖 ACE 引擎 ---------- */
        /* 契约与旧 OleDb 版一致：列名 F{绝对列号}，F1 起，行含表头，值为显示文本。
         * 这样 SnBatchQueryStart 的 Substring(1) 取列号、SnBatchColIndex 回填都不用改。 */
        private DataSet ReadExcelData(string fileUrl, string sheetName)
        {
            DataSet ds = new DataSet();
            _readCancelled = false;
            Excel.Range used = null;
            Excel.Application excel = null;
            Excel.Workbook book = null;
            Excel.Worksheet sheet = null;

            try
            {
                try
                {
                    excel = new Excel.Application();
                }
                catch (Exception ex0)
                {
                    MessageBox.Show("本机没有可用的 Microsoft Excel，读不了 Excel 文件。\r\n"
                                  + "（本功能读写 Excel 都用本机 Excel，不需要装 Access 数据库引擎）\r\n\r\n"
                                  + ex0.Message, Scripter.PlugInCommand);
                    return ds;
                }

                excel.Visible = false;
                excel.DisplayAlerts = false;
                excel.ScreenUpdating = false;
                /* 关掉事件/自动重算，打开大表更快 */
                try { excel.EnableEvents = false; } catch { }
                try { excel.Calculation = (Excel.XlCalculation)(-4135); } catch { }

                try
                {
                    /* 只读打开（UpdateLinks=0, ReadOnly=true）：不更新外部链接，也不锁原文件 */
                    book = excel.Workbooks.Open(fileUrl, 0, true);
                }
                catch (Exception ex1)
                {
                    MessageBox.Show("Excel 打不开这个文件，可能正被 Excel 打开着，关掉后重试：\r\n"
                                  + fileUrl + "\r\n\r\n" + ex1.Message, Scripter.PlugInCommand);
                    return ds;
                }

                if (book == null || book.Worksheets.Count < 1)
                {
                    MessageBox.Show("Excel 里没有工作表！", Scripter.PlugInCommand);
                    return ds;
                }

                /* 与导出回填一致：固定第一个工作表（sheetName 保留在签名里，暂不使用） */
                sheet = book.Worksheets[1] as Excel.Worksheet;
                if (sheet == null)
                {
                    MessageBox.Show("Excel 打不开工作表！", Scripter.PlugInCommand);
                    return ds;
                }

                used = sheet.UsedRange;
                int firstCol = used.Column;
                int colCount = used.Columns.Count;
                int firstRow = used.Row;
                int totalRows = used.Rows.Count;
                int lastCol = firstCol + colCount - 1;

                DataTable dt = new DataTable();
                for (int c = 0; c < colCount; c++)
                {
                    /* 绝对列号：F1 就是 Excel 的 A 列 */
                    dt.Columns.Add("F" + (firstCol + c), typeof(string));
                }

                /* 进度弹窗：分块读取，块间 DoEvents 刷新进度并响应「取消」 */
                bool formOk = ShowProgressForm("正在读取 Excel", "正在打开 Excel…");

                /* 分块读：按总行数自适应分块（约 10 块，每块 500～5000 行），
                 * 减少 COM 往返又不至于一次卡太久。空行（含 UsedRange 尾部格式残留的空白行）
                 * 不写进 DataTable，等于只下载有数据的行；列仍按绝对列号 F{列号} 编号，不会错位。 */
                int chunkSize = 500;
                if (totalRows > 5000)
                {
                    chunkSize = totalRows / 10;
                    if (chunkSize < 500) chunkSize = 500;
                    if (chunkSize > 5000) chunkSize = 5000;
                }
                int processed = 0;
                int dataRows = 0;
                while (processed < totalRows)
                {
                    if (_readCancelled)
                        break;

                    int r0 = firstRow + processed;
                    int r1 = firstRow + Math.Min(processed + chunkSize, totalRows) - 1;

                    if (formOk)
                    {
                        UpdateReadProgress(processed, totalRows, dataRows);
                        Application.DoEvents();
                    }

                    Excel.Range c1 = null;
                    Excel.Range c2 = null;
                    Excel.Range chunk = null;
                    try
                    {
                        c1 = Cell(sheet, r0, firstCol);
                        c2 = Cell(sheet, r1, lastCol);
                        /* 旧 PIA：Range 参数化属性，取到 object 再转 Range */
                        chunk = sheet.Range[c1, c2] as Excel.Range;
                        if (chunk == null)
                            break;

                        object raw = chunk.Value2;
                        object[,] vals = raw as object[,];
                        int rc;
                        int cc;
                        if (vals == null)
                        {
                            /* 只有一格，Value2 不返回二维数组 */
                            vals = new object[2, 2];
                            vals[1, 1] = raw;
                            rc = 1;
                            cc = 1;
                        }
                        else
                        {
                            rc = vals.GetLength(0);
                            cc = vals.GetLength(1);
                        }

                        for (int r = 0; r < rc; r++)
                        {
                            /* 空行跳过：只保留有数据的行 */
                            if (IsEmptyRow(vals, r + 1, cc))
                                continue;
                            DataRow dr = dt.NewRow();
                            int useCols = cc < colCount ? cc : colCount;
                            for (int c = 0; c < useCols; c++)
                            {
                                /* Value2 返回的数组是 1 基 */
                                dr[c] = ToCellText(vals[r + 1, c + 1]);
                            }
                            dt.Rows.Add(dr);
                            dataRows++;
                        }
                    }
                    finally
                    {
                        try { if (chunk != null) System.Runtime.InteropServices.Marshal.FinalReleaseComObject(chunk); } catch { }
                        try { if (c1 != null) System.Runtime.InteropServices.Marshal.FinalReleaseComObject(c1); } catch { }
                        try { if (c2 != null) System.Runtime.InteropServices.Marshal.FinalReleaseComObject(c2); } catch { }
                    }

                    processed += chunkSize;
                }

                if (formOk)
                    UpdateReadProgress(totalRows, totalRows, dataRows);
                Application.DoEvents();

                if (_readCancelled)
                {
                    ds.Tables.Clear();   /* 取消：丢弃已读部分，调用方按 null 处理 */
                }
                else
                {
                    ds.Tables.Add(dt);
                }
            }
            catch (Exception ex)
            {
                CloseProgressForm();
                MessageBox.Show("读 Excel 失败：" + ex.Message, Scripter.PlugInCommand);
            }
            finally
            {
                CloseProgressForm();
                /* 一定要关干净，否则客户端进程里会留一个看不见的 EXCEL.EXE */
                try { if (book != null) book.Close(false); } catch { }
                try { if (excel != null) excel.Quit(); } catch { }
                try { if (used != null) System.Runtime.InteropServices.Marshal.FinalReleaseComObject(used); } catch { }
                try { if (sheet != null) System.Runtime.InteropServices.Marshal.FinalReleaseComObject(sheet); } catch { }
                try { if (book != null) System.Runtime.InteropServices.Marshal.FinalReleaseComObject(book); } catch { }
                try { if (excel != null) System.Runtime.InteropServices.Marshal.FinalReleaseComObject(excel); } catch { }
            }

            if (_readCancelled)
            {
                MessageBox.Show("已取消读取 Excel。", Scripter.PlugInCommand);
                return null;
            }
            return ds;
        }

        /* ---------- 进度窗体（读 Excel / 导出回填共用） ---------- */
        private bool ShowProgressForm(string title, string initialText)
        {
            try
            {
                readForm = new Form();
                readForm.Text = title;
                readForm.StartPosition = FormStartPosition.CenterScreen;
                readForm.ClientSize = new System.Drawing.Size(420, 120);
                readForm.MinimizeBox = false;
                readForm.MaximizeBox = false;
                readForm.ControlBox = false;
                readForm.TopMost = true;
                readForm.FormBorderStyle = FormBorderStyle.FixedDialog;

                readLabel = new Label();
                readLabel.Location = new System.Drawing.Point(15, 15);
                readLabel.Size = new System.Drawing.Size(390, 40);
                readLabel.Text = initialText;

                readBar = new ProgressBar();
                readBar.Location = new System.Drawing.Point(15, 55);
                readBar.Size = new System.Drawing.Size(300, 22);
                readBar.Minimum = 0;
                readBar.Maximum = 1000;
                readBar.Value = 0;

                readCancelButton = new Button();
                readCancelButton.Text = "取消";
                readCancelButton.Location = new System.Drawing.Point(330, 53);
                readCancelButton.Size = new System.Drawing.Size(75, 26);
                readCancelButton.Click += new EventHandler(this.OnReadCancel);

                readForm.Controls.Add(readLabel);
                readForm.Controls.Add(readBar);
                readForm.Controls.Add(readCancelButton);
                readForm.Show();
                Application.DoEvents();
                return true;
            }
            catch
            {
                /* 宿主不允许自绘窗体：不影响主流程，只是没有进度和取消 */
                readForm = null;
                readLabel = null;
                readBar = null;
                readCancelButton = null;
                return false;
            }
        }

        private void UpdateProgressForm(string text, int done, int total)
        {
            if (readBar != null)
            {
                int pct = total > 0 ? (int)((long)done * 1000L / total) : 1000;
                if (pct < 0) pct = 0;
                if (pct > 1000) pct = 1000;
                readBar.Value = pct;
            }
            if (readLabel != null)
                readLabel.Text = text;
        }

        private void UpdateReadProgress(int processed, int totalRows, int dataRows)
        {
            int shown = processed < totalRows ? processed : totalRows;
            int pct100 = totalRows > 0 ? (int)((long)shown * 100L / totalRows) : 100;
            UpdateProgressForm("正在读取 Excel：第 " + shown + " / " + totalRows
                             + " 行（" + pct100 + "%），已取有数据的 " + dataRows + " 行",
                             processed, totalRows);
        }

        private void OnReadCancel(object sender, EventArgs e)
        {
            _readCancelled = true;
            if (readCancelButton != null)
                readCancelButton.Enabled = false;
            if (readLabel != null)
                readLabel.Text = "正在取消…";
        }

        private void CloseProgressForm()
        {
            try
            {
                if (readForm != null)
                    readForm.Close();
            }
            catch { }
            readForm = null;
            readLabel = null;
            readBar = null;
            readCancelButton = null;
        }

        /* Value2 → 文本：数值型条码不能变成 2.01E+15 */
        private static string ToCellText(object v)
        {
            if (v == null || v is DBNull)
                return "";
            if (v is string)
                return ((string)v).Trim();
            if (v is double || v is float || v is decimal)
            {
                double d = Convert.ToDouble(v);
                if (Math.Abs(d - Math.Round(d)) < 1e-9 && Math.Abs(d) < 1e15)
                    return Math.Round(d).ToString("0");
                return d.ToString("R");
            }
            if (v is DateTime)
                return ((DateTime)v).ToString("yyyy-MM-dd HH:mm:ss");
            return Convert.ToString(v).Trim();
        }

        /* 判断 UsedRange 里的某一行是不是全空（rowNo 为 1 基） */
        private static bool IsEmptyRow(object[,] vals, int rowNo, int colCount)
        {
            for (int c = 1; c <= colCount; c++)
            {
                if (!String.IsNullOrEmpty(ToCellText(vals[rowNo, c])))
                    return false;
            }
            return true;
        }
    }
}
'
WHERE MESTxnObjectName = N'SnBatchQuery';

-- 判据：长度应与 ObjectScript.cs 的字符数一致（约 1.8 万），不能是 27（占位注释）
SELECT MESTxnObjectName,
       LEN(ObjectScript) AS ScriptLen,
       CASE WHEN LEN(ObjectScript) > 1000 THEN N'OK' ELSE N'BAD: 疑似占位符' END AS CheckResult
FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = N'SnBatchQuery';
