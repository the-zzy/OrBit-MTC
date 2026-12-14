SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @ObjectName NVARCHAR(200) = N'DutySchedule';
DECLARE @Script NVARCHAR(MAX) = N'using System;
using System.Collections.Generic;
using System.Data;
using System.Text;
using System.Windows.Forms;
using Infragistics.Win;
using Infragistics.Win.UltraWinGrid;

namespace ScriptProj
{
    public class OrBitClass
    {
        // MES 事务插件接口全局对象：必须由脚本类自己声明，OrBitAPI 里没有这个成员
        public OrBitScript.OrBitAPI Scripter = new OrBitScript.OrBitAPI();

        private const string GridSaturday = "SaturdayDutyGrid";
        private const string GridEarly = "EarlyShiftGrid";

        // 唯一的操作列：表头「编辑」，单元格里放 新增 / 删除 / 修改 三个按钮
        private const string EditColumn = "EditAction";

        // 四人工号（服务端会再校验一次）
        private static readonly string[] DutyEmployeeNos = new string[] { "1003439", "1003153", "1003076", "2061399" };

        private bool _running = false;

        // 事件挂过的网格（每个网格挂一次；重绑数据源不会摘掉事件）
        private static Dictionary<string, bool> _hooked = new Dictionary<string, bool>();

        // 诊断每个阶段只打一次
        private static Dictionary<string, bool> _diagShown = new Dictionary<string, bool>();

        // 每个网格一份「编辑」列弹出菜单（新增 / 修改 / 删除）
        private static Dictionary<string, ContextMenuStrip> _menus = new Dictionary<string, ContextMenuStrip>();

        // 人员列联动时防重入
        private static bool _mirroring = false;

        // 四人名单（下拉用）
        private static List<string> _employeeNos = new List<string>();
        private static List<string> _employeeNames = new List<string>();
        private static ValueList _listByNo = null;
        private static ValueList _listByName = null;

        // 网格列英文名 -> 中文表头（重绑 DataSource 后 UltraGrid 会按列名重建列，表头回写中文）
        private static readonly Dictionary<string, string> SaturdayCaptions = new Dictionary<string, string>()
        {
            { "DutyDate", "值班日期" },
            { "EmployeeNo", "工号" },
            { "EmployeeName", "姓名" },
            { "Remark", "备注" },
            { EditColumn, "编辑" }
        };

        private static readonly Dictionary<string, string> EarlyCaptions = new Dictionary<string, string>()
        {
            { "ShiftDate", "早班日期" },
            { "ShiftName", "班次" },
            { "EmployeeNo", "工号" },
            { "EmployeeName", "姓名" },
            { "Remark", "备注" },
            { EditColumn, "编辑" }
        };

        public void ScriptLoad()
        {
            try
            {
                ShowDiagnostic("ScriptLoad");
                SetDefaultMonth();
                MakeEditable(GridSaturday, SaturdayCaptions);
                MakeEditable(GridEarly, EarlyCaptions);
            }
            catch
            {
            }
        }

        // 页签选中：服务端两个 Load 方法已设 IsAutoRunWhenTabActive=1 自动跑并刷网格，
        // 这里不再 RunMethod（否则重复查询、还会递归触发 ButtonClick），
        // 只补默认月份 + 把网格改成可编辑。
        public void TabActive()
        {
            try
            {
                ShowDiagnostic("TabActive");
                SetDefaultMonth();
                MakeEditable(GridSaturday, SaturdayCaptions);
                MakeEditable(GridEarly, EarlyCaptions);
            }
            catch (Exception ex)
            {
                Scripter.ShowMessage("页面初始化失败：" + ex.Message, true);
            }
        }

        // 诊断：把面板里到底有什么控件打到客户端日志（每个阶段只打一次）。
        // 2026-12-14 现场：网格有列头但没有脚本加的「编辑」列，说明脚本没碰到网格。
        private void ShowDiagnostic(string stage)
        {
            if (_diagShown.ContainsKey(stage)) return;
            _diagShown[stage] = true;

            try
            {
                StringBuilder sb = new StringBuilder();
                sb.Append("[DutySchedule诊断 ").Append(stage).Append("] ");

                Panel panel = Scripter.MESTxnPanel;
                if (panel == null)
                {
                    sb.Append("MESTxnPanel=null");
                }
                else
                {
                    sb.Append("直接子控件=").Append(panel.Controls.Count).Append("；");

                    int n = 0;
                    foreach (Control c in panel.Controls)
                    {
                        if (n >= 12) break;
                        sb.Append(c.GetType().Name).Append(":").Append(c.Name).Append("；");
                        n++;
                    }

                    List<UltraGrid> grids = new List<UltraGrid>();
                    CollectGrids(panel, grids);
                    sb.Append("递归UltraGrid数=").Append(grids.Count).Append("；");

                    for (int i = 0; i < grids.Count; i++)
                    {
                        object ds = null;
                        try
                        {
                            ds = grids[i].DataSource;
                        }
                        catch (Exception)
                        {
                            ds = null;
                        }

                        sb.Append("网格").Append(i).Append("=").Append(grids[i].Name)
                          .Append("/").Append(ds == null ? "DataSource=null" : ds.GetType().Name).Append("；");
                    }

                    string satParam = null;
                    try
                    {
                        object pds = Scripter.GetParameterDataSet(GridSaturday);
                        satParam = (pds == null) ? "null" : pds.GetType().Name;
                    }
                    catch (Exception ex)
                    {
                        satParam = "异常:" + ex.Message;
                    }
                    sb.Append("参数DataSet=").Append(satParam);
                }

                Scripter.ShowMessage(sb.ToString(), false);
            }
            catch (Exception ex)
            {
                try
                {
                    Scripter.ShowMessage("[DutySchedule诊断] 异常：" + ex.Message, true);
                }
                catch (Exception)
                {
                }
            }
        }

        // 月份回车：重新加载两个网格
        public void EnterPressed()
        {
            try
            {
                Reload();
            }
            catch (Exception ex)
            {
                Scripter.ShowMessage("加载失败：" + ex.Message, true);
            }
        }

        // 按钮主入口：按方法名分派
        public void ButtonClick(string ButtonName)
        {
            if (_running) return;

            try
            {
                _running = true;

                if (ButtonName == null) return;
                string name = ButtonName.ToUpper();

                // ⚠️ LoadSaturdayDuty / LoadEarlyShift 不在这里处理：
                //    这两个方法的 SQLDoTxn 直接绑了服务端过程，客户端点按钮自己会跑并刷网格；
                //    脚本里再 RunMethod 会二次触发 ButtonClick → 递归（2026-12-14 日志实证
                //    ButtonClick=LoadSaturdayDuty 会被回调）。
                if (name == "SAVESCHEDULE")
                {
                    DoSave();
                }
                else if (name == "PUSHSCHEDULE")
                {
                    Scripter.RunMethod("PushScheduleData");
                    Scripter.ShowMessage("已推送当月排班到企业微信群。", false);
                }
                else
                {
                    // 查询类按钮（读取周六值班 / 读取每月早班）：服务端已刷完网格，
                    // 这里只补一次可编辑处理，不再触发查询
                    MakeEditable(GridSaturday, SaturdayCaptions);
                    MakeEditable(GridEarly, EarlyCaptions);
                }
            }
            catch (Exception ex)
            {
                Scripter.ShowMessage("操作失败：" + ex.Message, true);
            }
            finally
            {
                _running = false;
            }
        }

        // ============================================================
        // 内部实现
        // ============================================================

        // 月份默认当月（yyyy-MM）；用户改了月份就不覆盖
        private void SetDefaultMonth()
        {
            try
            {
                string cur = Scripter.GetParameterValue("DutyMonth");
                if (cur != null && cur.Trim().Length > 0) return;

                Scripter.SetParameterValue("DutyMonth", DateTime.Now.ToString("yyyy-MM"));
            }
            catch (Exception)
            {
            }
        }

        private void Reload()
        {
            Scripter.RunMethod("LoadSaturdayDuty");
            Scripter.RunMethod("LoadEarlyShift");
            MakeEditable(GridSaturday, SaturdayCaptions);
            MakeEditable(GridEarly, EarlyCaptions);
        }

        // 网格改成：
        //   日期列   Style = DropDownCalendar  点开日历选择，不手输
        //   工号/姓名 Style = DropDownList      点开下拉选四人，两列联动
        //   末尾一列 「编辑」，单元格里内嵌 新增 / 删除 / 修改 三个按钮
        //   整张表始终可编辑（客户端本身允许编辑，脚本不再锁行）
        private void MakeEditable(string gridName, Dictionary<string, string> captions)
        {
            UltraGrid grid = FindGrid(gridName);
            if (grid == null) return;

            // 脚本任何一步失败都要把网格还原成服务端给的数据，不能留空白
            object original = null;
            try
            {
                original = grid.DataSource;
            }
            catch (Exception)
            {
            }

            try
            {
                bool isEarly = (gridName == GridEarly);
                string dateCol = isEarly ? "ShiftDate" : "DutyDate";

                DataTable table = GetWritableTable(grid, gridName);
                if (table == null) return;

                // 没有列的表绑上去网格会整块空白，宁可不绑
                if (table.Columns.Count == 0) return;

                // 日期列改成 DateTime，单元格才能挂日历控件
                ConvertDateColumn(table, dateCol);

                if (!table.Columns.Contains(EditColumn)) table.Columns.Add(EditColumn, typeof(string));

                foreach (DataRow r in table.Rows)
                {
                    r[EditColumn] = "编辑";
                }

                LoadEmployees();
                BuildValueLists();

                grid.DataSource = table;

                EnableGridOps(grid);
                ApplyColumns(grid, gridName, captions, dateCol);
                HookEvents(grid, gridName);

                // 绑完检查：网格里一列都没有就还原成服务端数据，绝不留空白
                bool ok = false;
                try
                {
                    ok = grid.DisplayLayout != null
                         && grid.DisplayLayout.Bands.Count > 0
                         && grid.DisplayLayout.Bands[0].Columns.Count > 0;
                }
                catch (Exception)
                {
                    ok = false;
                }

                if (!ok && original != null)
                {
                    try
                    {
                        grid.DataSource = original;
                    }
                    catch (Exception)
                    {
                    }
                }
            }
            catch (Exception)
            {
                // 控件不可用时还原服务端数据，不影响其余功能
                try
                {
                    if (original != null) grid.DataSource = original;
                }
                catch (Exception)
                {
                }
            }
        }

        // 打开网格的编辑开关（Band 和 Layout 都设一遍）
        private void EnableGridOps(UltraGrid grid)
        {
            try
            {
                if (grid.DisplayLayout != null && grid.DisplayLayout.Bands.Count > 0)
                {
                    UltraGridOverride ov = grid.DisplayLayout.Bands[0].Override;
                    if (ov != null) ApplyOverride(ov);
                }

                UltraGridOverride lov = grid.DisplayLayout.Override;
                if (lov != null) ApplyOverride(lov);
            }
            catch (Exception)
            {
            }
        }

        private void ApplyOverride(UltraGridOverride ov)
        {
            ov.AllowUpdate = DefaultableBoolean.True;
            ov.AllowDelete = DefaultableBoolean.True;
            ov.AllowAddNew = AllowAddNew.TemplateOnBottom;
            ov.RowSelectors = DefaultableBoolean.True;
            ov.CellClickAction = CellClickAction.Edit;
        }

        // 列样式：表头中文 + 日期日历 + 人员下拉 + 「编辑」列内嵌三个按钮
        private void ApplyColumns(UltraGrid grid, string gridName, Dictionary<string, string> captions, string dateCol)
        {
            try
            {
                if (grid.DisplayLayout == null || grid.DisplayLayout.Bands.Count == 0) return;

                foreach (UltraGridColumn col in grid.DisplayLayout.Bands[0].Columns)
                {
                    string key = col.Key;
                    if (key == null) continue;

                    string cap;
                    if (captions.TryGetValue(key, out cap))
                    {
                        // v16.2 的 UltraGridColumn.Caption 是对象，表头文字走 Header.Caption
                        col.Header.Caption = cap;
                    }

                    if (key == dateCol)
                    {
                        // 日期：点开日历选择
                        col.Style = Infragistics.Win.UltraWinGrid.ColumnStyle.DropDownCalendar;
                        col.Format = "yyyy-MM-dd";
                    }
                    else if (key == "EmployeeNo")
                    {
                        // 工号：下拉选择
                        col.Style = Infragistics.Win.UltraWinGrid.ColumnStyle.DropDownList;
                        if (_listByNo != null) col.ValueList = _listByNo;
                    }
                    else if (key == "EmployeeName")
                    {
                        // 姓名：下拉选择
                        col.Style = Infragistics.Win.UltraWinGrid.ColumnStyle.DropDownList;
                        if (_listByName != null) col.ValueList = _listByName;
                    }
                    else if (key == EditColumn)
                    {
                        // 「编辑」列：一个行内按钮，点开弹出 新增 / 删除 / 修改 三项
                        // （这个 Infragistics 版本的 col.Editor 只接受 EmbeddableEditorBase，
                        //   没有容器型编辑器，单元格里嵌不进三个并排按钮）
                        col.Style = Infragistics.Win.UltraWinGrid.ColumnStyle.EditButton;
                        col.CellActivation = Infragistics.Win.UltraWinGrid.Activation.AllowEdit;
                        col.Width = 80;
                    }
                }
            }
            catch (Exception)
            {
            }
        }

        // 「编辑」列的弹出菜单：新增 / 修改 / 删除（每个网格一份，只建一次）
        private ContextMenuStrip GetRowMenu(string gridName)
        {
            if (_menus.ContainsKey(gridName)) return _menus[gridName];

            ContextMenuStrip menu = null;

            try
            {
                menu = new ContextMenuStrip();

                ToolStripMenuItem add = new ToolStripMenuItem("新增");
                add.Click += delegate(object sender, EventArgs e) { DoAddRow(gridName); };

                ToolStripMenuItem edit = new ToolStripMenuItem("修改");
                edit.Click += delegate(object sender, EventArgs e) { DoEditRow(gridName); };

                ToolStripMenuItem del = new ToolStripMenuItem("删除");
                del.Click += delegate(object sender, EventArgs e) { DoDeleteRow(gridName); };

                menu.Items.Add(add);
                menu.Items.Add(edit);
                menu.Items.Add(del);
            }
            catch (Exception)
            {
                menu = null;
            }

            _menus[gridName] = menu;
            return menu;
        }

        // 点「编辑」列：弹出三项菜单（按钮点击和单元格点击都挂，哪个先到用哪个）
        private void ShowRowMenu(string gridName, object sender, UltraGridCell cell)
        {
            try
            {
                if (cell == null || cell.Column == null) return;
                if (cell.Column.Key != EditColumn) return;

                UltraGrid grid = sender as UltraGrid;
                if (grid == null) return;

                ContextMenuStrip menu = GetRowMenu(gridName);
                if (menu == null) return;

                // 已经弹着就不再弹一次
                if (menu.Visible) return;

                if (cell.Row != null) grid.ActiveRow = cell.Row;

                menu.Show(grid, grid.PointToClient(Cursor.Position));
            }
            catch (Exception)
            {
            }
        }

        // 挂事件：人员列联动 + 「编辑」列菜单（每个网格挂一次）
        private void HookEvents(UltraGrid grid, string gridName)
        {
            if (_hooked.ContainsKey(gridName)) return;
            _hooked[gridName] = true;

            try
            {
                grid.AfterCellUpdate += new CellEventHandler(OnPersonCellChanged);
                grid.CellChange += new CellEventHandler(OnPersonCellChanged);
                grid.CellListSelect += new CellEventHandler(OnPersonCellChanged);

                grid.ClickCellButton += delegate(object sender, CellEventArgs e)
                {
                    if (e != null) ShowRowMenu(gridName, sender, e.Cell);
                };

                grid.ClickCell += delegate(object sender, ClickCellEventArgs e)
                {
                    if (e != null) ShowRowMenu(gridName, sender, e.Cell);
                };
            }
            catch (Exception)
            {
                _hooked.Remove(gridName);
            }
        }

        // ============================================================
        // 「编辑」列三个按钮
        // ============================================================

        // 新增：在当前网格末尾加一行空行
        private void DoAddRow(string gridName)
        {
            try
            {
                UltraGrid grid = FindGrid(gridName);
                if (grid == null) return;

                DataTable table = GetWritableTable(grid, gridName);
                if (table == null)
                {
                    Scripter.ShowMessage("网格数据不可写，无法新增。", true);
                    return;
                }

                bool isEarly = (gridName == GridEarly);

                DataRow row = table.NewRow();
                if (isEarly && table.Columns.Contains("ShiftName")) row["ShiftName"] = "早班";
                row[EditColumn] = "编辑";
                table.Rows.Add(row);

                Scripter.ShowMessage("已新增一行：选好日期和人员后点【保存】。", false);
            }
            catch (Exception ex)
            {
                Scripter.ShowMessage("新增失败：" + ex.Message, true);
            }
        }

        // 修改：把光标定位到这一行的日期单元格，直接进入选择
        private void DoEditRow(string gridName)
        {
            try
            {
                UltraGrid grid = FindGrid(gridName);
                if (grid == null) return;

                UltraGridRow row = grid.ActiveRow;
                if (row == null)
                {
                    Scripter.ShowMessage("请先点一下要修改的那一行。", true);
                    return;
                }

                string dateCol = (gridName == GridEarly) ? "ShiftDate" : "DutyDate";

                try
                {
                    UltraGridCell cell = row.Cells[dateCol];
                    if (cell != null)
                    {
                        grid.ActiveCell = cell;
                        grid.PerformAction(Infragistics.Win.UltraWinGrid.UltraGridAction.EnterEditModeAndDropdown);
                    }
                }
                catch (Exception)
                {
                }

                Scripter.ShowMessage("已定位到这一行：直接选日期和人员，改完点【保存】。", false);
            }
            catch (Exception ex)
            {
                Scripter.ShowMessage("定位失败：" + ex.Message, true);
            }
        }

        // 删除：删当前行（确认后从数据源移除，点保存才作废）
        private void DoDeleteRow(string gridName)
        {
            try
            {
                UltraGrid grid = FindGrid(gridName);
                if (grid == null) return;

                UltraGridRow row = grid.ActiveRow;
                if (row == null)
                {
                    Scripter.ShowMessage("请先点一下要删除的那一行。", true);
                    return;
                }

                if (IsAddRow(row))
                {
                    Scripter.ShowMessage("这一行还没保存，不用删。", false);
                    return;
                }

                DataRow dr = GetDataRow(row);
                if (dr == null)
                {
                    Scripter.ShowMessage("这一行取不到数据，无法删除。", true);
                    return;
                }

                DialogResult result = MessageBox.Show("确定删除这一行？点【保存】后才会真正作废。", "删除",
                                                      MessageBoxButtons.YesNo, MessageBoxIcon.Question);
                if (result != DialogResult.Yes) return;

                DataTable table = dr.Table;
                table.Rows.Remove(dr);

                Scripter.ShowMessage("已删除这一行，点【保存】才会真正作废。", false);
            }
            catch (Exception ex)
            {
                Scripter.ShowMessage("删除失败：" + ex.Message, true);
            }
        }

        private bool IsAddRow(UltraGridRow row)
        {
            try
            {
                return row.IsTemplateAddRow || row.IsAddRow;
            }
            catch (Exception)
            {
                return false;
            }
        }

        private DataRow GetDataRow(UltraGridRow row)
        {
            try
            {
                DataRowView view = row.ListObject as DataRowView;
                if (view != null) return view.Row;
            }
            catch (Exception)
            {
            }
            return null;
        }

        // 工号 / 姓名任选一个，另一个自动跟着变
        private void OnPersonCellChanged(object sender, CellEventArgs e)
        {
            if (_mirroring) return;
            if (e == null || e.Cell == null || e.Cell.Column == null || e.Cell.Row == null) return;

            try
            {
                string key = e.Cell.Column.Key;
                if (key != "EmployeeNo" && key != "EmployeeName") return;

                DataRow dr = GetDataRow(e.Cell.Row);
                if (dr == null) return;

                string no = Convert.ToString(dr["EmployeeNo"]).Trim();
                string name = Convert.ToString(dr["EmployeeName"]).Trim();

                int idx = -1;
                if (key == "EmployeeNo" && no.Length > 0) idx = _employeeNos.IndexOf(no);
                if (key == "EmployeeName" && name.Length > 0) idx = _employeeNames.IndexOf(name);
                if (idx < 0) return;

                _mirroring = true;
                try
                {
                    dr["EmployeeNo"] = _employeeNos[idx];
                    dr["EmployeeName"] = _employeeNames[idx];
                }
                finally
                {
                    _mirroring = false;
                }
            }
            catch (Exception)
            {
                _mirroring = false;
            }
        }

        // ============================================================
        // 数据源处理
        // ============================================================

        // 取网格数据源里那张表；DataSet 则复制一份出来（脚本改的是副本，不动服务端返回的数据）。
        // grid.DataSource 为空时，退回读网格参数自己的 DataSet（客户端可能不是通过 DataSource 绑的）。
        private DataTable GetWritableTable(UltraGrid grid, string gridName)
        {
            object src = null;

            try
            {
                src = grid.DataSource;
            }
            catch (Exception)
            {
                src = null;
            }

            if (src == null)
            {
                try
                {
                    src = Scripter.GetParameterDataSet(gridName);
                }
                catch (Exception)
                {
                    src = null;
                }
            }

            DataTable table = null;

            DataSet ds = src as DataSet;
            if (ds != null)
            {
                if (ds.Tables.Count == 0) return null;
                table = ds.Tables[0].Copy();
            }
            else
            {
                table = src as DataTable;
            }

            if (table == null) return null;

            // Copy 出来的行状态是 Added，AcceptChanges 后才是普通已存在行，
            // 不然网格会把它们也当成新增行
            try
            {
                table.AcceptChanges();
            }
            catch (Exception)
            {
            }

            return table;
        }

        // 日期列由字符串改成 DateTime，单元格才能挂日历控件
        private void ConvertDateColumn(DataTable table, string colName)
        {
            if (!table.Columns.Contains(colName)) return;

            DataColumn old = table.Columns[colName];
            if (old.DataType == typeof(DateTime)) return;

            int ordinal = old.Ordinal;
            List<object> values = new List<object>();

            foreach (DataRow r in table.Rows)
            {
                string s = Convert.ToString(r[colName]).Trim();
                DateTime d;
                if (DateTime.TryParse(s, out d)) values.Add(d);
                else values.Add(DBNull.Value);
            }

            table.Columns.Remove(old);

            DataColumn nc = new DataColumn(colName, typeof(DateTime));
            table.Columns.Add(nc);
            nc.SetOrdinal(ordinal);

            for (int i = 0; i < table.Rows.Count; i++)
            {
                table.Rows[i][colName] = values[i];
            }

            try
            {
                table.AcceptChanges();
            }
            catch (Exception)
            {
            }
        }

        // 取网格控件，按四层兜底（2026-12-14 现场：网格能显示但没有「编辑」列，
        // 说明脚本按名字在面板直接子控件里找不到网格）：
        //   1. 面板直接子控件里按网格参数名找
        //   2. 递归所有子控件，按名字找
        //   3. 递归找出全部 UltraGrid，按位置从上到下：第一个 = 周六值班，第二个 = 每月早班
        //   4. 都没有就返回 null
        private UltraGrid FindGrid(string gridName)
        {
            try
            {
                UltraGrid g = Scripter.MESTxnPanel.Controls[gridName] as UltraGrid;
                if (g != null) return g;
            }
            catch (Exception)
            {
            }

            List<UltraGrid> all = new List<UltraGrid>();
            try
            {
                CollectGrids(Scripter.MESTxnPanel, all);
            }
            catch (Exception)
            {
            }

            for (int i = 0; i < all.Count; i++)
            {
                try
                {
                    if (string.Equals(all[i].Name, gridName, StringComparison.OrdinalIgnoreCase)) return all[i];
                }
                catch (Exception)
                {
                }
            }

            if (all.Count == 0) return null;

            // 按从上到下排序，周六值班网格在上、每月早班在下
            try
            {
                all.Sort(delegate(UltraGrid a, UltraGrid b)
                {
                    int ta = a.Top;
                    int tb = b.Top;
                    if (ta != tb) return ta.CompareTo(tb);
                    return a.Left.CompareTo(b.Left);
                });
            }
            catch (Exception)
            {
            }

            int idx = (gridName == GridEarly) ? 1 : 0;
            if (idx < all.Count) return all[idx];

            return all[0];
        }

        private void CollectGrids(Control parent, List<UltraGrid> list)
        {
            if (parent == null) return;

            try
            {
                foreach (Control c in parent.Controls)
                {
                    if (c == null) continue;

                    UltraGrid g = c as UltraGrid;
                    if (g != null) list.Add(g);

                    if (c.HasChildren) CollectGrids(c, list);
                }
            }
            catch (Exception)
            {
            }
        }

        // 取四人名单（工号 + 姓名）；查不到就用固定四人
        private void LoadEmployees()
        {
            if (_employeeNos.Count > 0) return;

            try
            {
                string q = ((char)39).ToString();
                StringBuilder sql = new StringBuilder();
                sql.Append("SELECT RTRIM(EmployeeNo) AS EmployeeNo, RTRIM(UserDescription) AS EmployeeName ");
                sql.Append("FROM dbo.SysUser WITH(NOLOCK) WHERE LTRIM(RTRIM(EmployeeNo)) IN (");
                for (int i = 0; i < DutyEmployeeNos.Length; i++)
                {
                    if (i > 0) sql.Append(",");
                    sql.Append(q).Append(DutyEmployeeNos[i]).Append(q);
                }
                sql.Append(") ORDER BY EmployeeNo");

                DataSet ds = Scripter.GetSqlDataSet(sql.ToString());
                if (ds != null && ds.Tables.Count > 0 && ds.Tables[0].Rows.Count > 0)
                {
                    foreach (DataRow r in ds.Tables[0].Rows)
                    {
                        _employeeNos.Add(Convert.ToString(r["EmployeeNo"]).Trim());
                        _employeeNames.Add(Convert.ToString(r["EmployeeName"]).Trim());
                    }
                }
            }
            catch (Exception)
            {
            }

            if (_employeeNos.Count > 0) return;

            // 兜底：固定四人
            _employeeNos.Add("1003439"); _employeeNames.Add("卓镇宇");
            _employeeNos.Add("1003153"); _employeeNames.Add("熊思思");
            _employeeNos.Add("1003076"); _employeeNames.Add("杨欣雨");
            _employeeNos.Add("2061399"); _employeeNames.Add("饶友明");
        }

        // 工号列、姓名列各一个下拉列表（显示值 = 写入值）
        private void BuildValueLists()
        {
            if (_listByNo != null && _listByName != null) return;

            try
            {
                ValueList byNo = new ValueList();
                ValueList byName = new ValueList();

                for (int i = 0; i < _employeeNos.Count; i++)
                {
                    byNo.ValueListItems.Add(_employeeNos[i], _employeeNos[i]);
                    byName.ValueListItems.Add(_employeeNames[i], _employeeNames[i]);
                }

                _listByNo = byNo;
                _listByName = byName;
            }
            catch (Exception)
            {
                _listByNo = null;
                _listByName = null;
            }
        }

        // ============================================================
        // 保存
        // ============================================================

        // 保存：读两个网格 -> JSON -> 交给服务端隐藏方法
        private void DoSave()
        {
            UltraGrid sat = FindGrid(GridSaturday);
            UltraGrid early = FindGrid(GridEarly);

            Scripter.SetParameterValue("SaturdayPayload", BuildSaturdayJson(sat));
            Scripter.SetParameterValue("EarlyPayload", BuildEarlyJson(early));

            Scripter.RunMethod("SaveScheduleData");

            Reload();
            Scripter.ShowMessage("保存完成。", false);
        }

        // 周六值班网格 -> JSON：[{"d":"2026-12-05","n":"1003439","m":"卓镇宇","k":"备注"}]
        private string BuildSaturdayJson(UltraGrid grid)
        {
            StringBuilder sb = new StringBuilder();
            sb.Append("[");

            bool first = true;
            foreach (UltraGridRow row in SafeRows(grid))
            {
                if (IsDeleted(row)) continue;

                string date = CellDate(row, "DutyDate");
                string no;
                string name;
                ResolvePerson(row, out no, out name);
                string remark = Cell(row, "Remark");

                // 整行都空 = 用户没填，跳过
                if (date.Length == 0 && no.Length == 0 && name.Length == 0) continue;

                if (!first) sb.Append(",");
                first = false;

                sb.Append("{\"d\":\"").Append(Esc(date))
                  .Append("\",\"n\":\"").Append(Esc(no))
                  .Append("\",\"m\":\"").Append(Esc(name))
                  .Append("\",\"k\":\"").Append(Esc(remark))
                  .Append("\"}");
            }

            sb.Append("]");
            return sb.ToString();
        }

        // 早班网格 -> JSON：[{"d":"2026-12-01","s":"早班","n":"1003439","m":"卓镇宇","k":"备注"}]
        private string BuildEarlyJson(UltraGrid grid)
        {
            StringBuilder sb = new StringBuilder();
            sb.Append("[");

            bool first = true;
            foreach (UltraGridRow row in SafeRows(grid))
            {
                if (IsDeleted(row)) continue;

                string date = CellDate(row, "ShiftDate");
                string shift = Cell(row, "ShiftName");
                string no;
                string name;
                ResolvePerson(row, out no, out name);
                string remark = Cell(row, "Remark");

                if (date.Length == 0 && no.Length == 0 && name.Length == 0) continue;

                if (!first) sb.Append(",");
                first = false;

                sb.Append("{\"d\":\"").Append(Esc(date))
                  .Append("\",\"s\":\"").Append(Esc(shift))
                  .Append("\",\"n\":\"").Append(Esc(no))
                  .Append("\",\"m\":\"").Append(Esc(name))
                  .Append("\",\"k\":\"").Append(Esc(remark))
                  .Append("\"}");
            }

            sb.Append("]");
            return sb.ToString();
        }

        // 工号、姓名两列联动兜底：只要有一列选了就补齐另一列，
        // 不依赖事件是否触发（事件没触发时保存前也会补齐）
        private void ResolvePerson(UltraGridRow row, out string no, out string name)
        {
            no = Cell(row, "EmployeeNo");
            name = Cell(row, "EmployeeName");

            int idx = -1;
            if (no.Length > 0) idx = _employeeNos.IndexOf(no);
            if (idx < 0 && name.Length > 0) idx = _employeeNames.IndexOf(name);

            if (idx >= 0)
            {
                no = _employeeNos[idx];
                name = _employeeNames[idx];
            }
        }

        private List<UltraGridRow> SafeRows(UltraGrid grid)
        {
            List<UltraGridRow> rows = new List<UltraGridRow>();
            if (grid == null) return rows;

            try
            {
                foreach (UltraGridRow row in grid.Rows)
                {
                    if (row == null) continue;

                    // 底部的新增行模板不是数据行，不提交
                    if (IsAddRow(row)) continue;

                    rows.Add(row);
                }
            }
            catch (Exception)
            {
            }

            return rows;
        }

        // 被用户删掉的行不提交（服务端按「网格里没有的行 = 作废」处理）
        private bool IsDeleted(UltraGridRow row)
        {
            try
            {
                return row.IsDeleted;
            }
            catch (Exception)
            {
                return false;
            }
        }

        private string Cell(UltraGridRow row, string key)
        {
            try
            {
                if (row.Cells[key] == null) return "";
                object v = row.Cells[key].Value;
                if (v == null || v == DBNull.Value) return "";
                return Convert.ToString(v).Trim();
            }
            catch (Exception)
            {
                return "";
            }
        }

        // 日期单元格是 DateTime，统一按 yyyy-MM-dd 输出
        private string CellDate(UltraGridRow row, string key)
        {
            try
            {
                if (row.Cells[key] == null) return "";
                object v = row.Cells[key].Value;
                if (v == null || v == DBNull.Value) return "";

                if (v is DateTime) return ((DateTime)v).ToString("yyyy-MM-dd");

                return Convert.ToString(v).Trim();
            }
            catch (Exception)
            {
                return "";
            }
        }

        // JSON 字符串转义
        private static string Esc(string s)
        {
            if (s == null) return "";
            return s.Replace("\\", "\\\\").Replace("\"", "\\\"").Replace("\r", " ").Replace("\n", " ");
        }
    }
}
';

IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObject WITH(NOLOCK) WHERE MESTxnObjectName = @ObjectName)
BEGIN
    RAISERROR(N'找不到事务对象 %s，未写入脚本', 16, 1, @ObjectName);
    RETURN;
END;

UPDATE dbo.MESTxnObject
SET    ObjectScript = @Script
WHERE  MESTxnObjectName = @ObjectName;

SELECT RTRIM(MESTxnObjectName) AS ObjectName,
       LEN(ISNULL(ObjectScript, N'')) AS ScriptLen
FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = @ObjectName;
GO