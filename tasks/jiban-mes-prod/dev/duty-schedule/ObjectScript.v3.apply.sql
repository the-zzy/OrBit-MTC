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
        public OrBitScript.OrBitAPI Scripter = new OrBitScript.OrBitAPI();

        private const string G1 = "SaturdayDutyGrid";
        private const string G2 = "EarlyShiftGrid";
        private const string EditCol = "EditAction";

        private bool _busy = false;
        private static bool _hooked = false;
        private static bool _said = false;
        private static Dictionary<string, string[]> _captions = new Dictionary<string, string[]>();
        private static List<string> _nos = new List<string>();
        private static List<string> _names = new List<string>();
        private static ValueList _vlNo = null;

        public void ScriptLoad()
        {
            Say("ScriptLoad");
        }

        public void TabActive()
        {
            try
            {
                Say("TabActive");
                SetMonth();
                Prep(G1);
                Prep(G2);
            }
            catch (Exception ex)
            {
                Scripter.ShowMessage("初始化失败：" + ex.Message, true);
            }
        }

        public void EnterPressed()
        {
            try
            {
                SetMonth();
                Scripter.RunMethod("LoadSaturdayDuty");
                Scripter.RunMethod("LoadEarlyShift");
            }
            catch (Exception ex)
            {
                Scripter.ShowMessage("加载失败：" + ex.Message, true);
            }
        }

        public bool ButtonClickBefore(string ButtonName)
        {
            return true;
        }

        public void ButtonClick(string ButtonName)
        {
            if (_busy) return;
            if (ButtonName == null) return;

            try
            {
                _busy = true;
                string n = ButtonName.ToUpper();

                if (n == "SAVESCHEDULE")
                {
                    Save();
                }
                else if (n == "PUSHSCHEDULE")
                {
                    Scripter.RunMethod("PushScheduleData");
                    Scripter.ShowMessage("已推送。", false);
                }
                else
                {
                    Prep(G1);
                    Prep(G2);
                }
            }
            catch (Exception ex)
            {
                Scripter.ShowMessage("操作失败：" + ex.Message, true);
            }
            finally
            {
                _busy = false;
            }
        }

        private void Say(string s)
        {
            if (_said) return;
            _said = true;
            try
            {
                int cnt = 0;
                Panel p = Scripter.MESTxnPanel;
                if (p != null) cnt = p.Controls.Count;
                Scripter.ShowMessage("[排班脚本 v3] " + s + " 控件=" + cnt, false);
            }
            catch (Exception)
            {
            }
        }

        private void SetMonth()
        {
            try
            {
                string v = Scripter.GetParameterValue("DutyMonth");
                if (v == null || v.Trim().Length == 0)
                {
                    Scripter.SetParameterValue("DutyMonth", DateTime.Now.ToString("yyyy-MM"));
                }
            }
            catch (Exception)
            {
            }
        }

        private UltraGrid GetGrid(string name)
        {
            try
            {
                return Scripter.MESTxnPanel.Controls[name] as UltraGrid;
            }
            catch (Exception)
            {
                return null;
            }
        }

        private void Prep(string gridName)
        {
            UltraGrid g = GetGrid(gridName);
            if (g == null) return;

            bool early = (gridName == G2);
            string dateCol = early ? "ShiftDate" : "DutyDate";

            DataTable t = MakeTable(g);
            if (t == null) return;

            ToDate(t, dateCol);
            if (!t.Columns.Contains(EditCol)) t.Columns.Add(EditCol, typeof(string));
            for (int i = 0; i < t.Rows.Count; i++) t.Rows[i][EditCol] = "编辑";

            LoadPeople();
            MakeList();

            g.DataSource = t;
            Style(g, early, dateCol);
            Hook(g);
        }

        private DataTable MakeTable(UltraGrid g)
        {
            object src = null;
            try { src = g.DataSource; } catch (Exception) { }
            if (src == null)
            {
                try { src = Scripter.GetParameterDataSet(g.Name); } catch (Exception) { }
            }

            DataTable t = null;
            DataSet ds = src as DataSet;
            if (ds != null)
            {
                if (ds.Tables.Count == 0) return null;
                t = ds.Tables[0].Copy();
            }
            else
            {
                t = src as DataTable;
            }

            if (t == null || t.Columns.Count == 0) return null;
            try { t.AcceptChanges(); } catch (Exception) { }
            return t;
        }

        private void ToDate(DataTable t, string col)
        {
            if (!t.Columns.Contains(col)) return;
            if (t.Columns[col].DataType == typeof(DateTime)) return;

            List<object> vals = new List<object>();
            for (int i = 0; i < t.Rows.Count; i++)
            {
                string s = Convert.ToString(t.Rows[i][col]).Trim();
                DateTime d;
                if (DateTime.TryParse(s, out d)) vals.Add(d);
                else vals.Add(DBNull.Value);
            }

            int ord = t.Columns[col].Ordinal;
            t.Columns.Remove(col);
            DataColumn nc = new DataColumn(col, typeof(DateTime));
            t.Columns.Add(nc);
            nc.SetOrdinal(ord);

            for (int i = 0; i < t.Rows.Count; i++) t.Rows[i][col] = vals[i];
            try { t.AcceptChanges(); } catch (Exception) { }
        }

        private void Style(UltraGrid g, bool early, string dateCol)
        {
            string[] caps = early
                ? new string[] { "早班日期", "班次", "工号", "姓名", "备注", "编辑" }
                : new string[] { "值班日期", "工号", "姓名", "备注", "编辑" };

            try
            {
                if (g.DisplayLayout == null || g.DisplayLayout.Bands.Count == 0) return;

                UltraGridOverride b = g.DisplayLayout.Bands[0].Override;
                b.AllowUpdate = DefaultableBoolean.True;
                b.AllowDelete = DefaultableBoolean.True;
                b.AllowAddNew = AllowAddNew.TemplateOnBottom;
                b.RowSelectors = DefaultableBoolean.True;
                b.CellClickAction = CellClickAction.Edit;

                foreach (UltraGridColumn c in g.DisplayLayout.Bands[0].Columns)
                {
                    string k = c.Key;
                    if (k == null) continue;

                    if (k == dateCol)
                    {
                        c.Style = Infragistics.Win.UltraWinGrid.ColumnStyle.DropDownCalendar;
                        c.Format = "yyyy-MM-dd";
                    }
                    else if (k == "EmployeeNo" && _vlNo != null)
                    {
                        c.Style = Infragistics.Win.UltraWinGrid.ColumnStyle.DropDownList;
                        c.ValueList = _vlNo;
                    }
                    else if (k == "EmployeeName" && _vlNo != null)
                    {
                        c.Style = Infragistics.Win.UltraWinGrid.ColumnStyle.DropDownList;
                        c.ValueList = NameList();
                    }
                    else if (k == EditCol)
                    {
                        c.Style = Infragistics.Win.UltraWinGrid.ColumnStyle.EditButton;
                        c.CellActivation = Infragistics.Win.UltraWinGrid.Activation.AllowEdit;
                    }
                }
            }
            catch (Exception)
            {
            }
        }

        private ValueList NameList()
        {
            ValueList vl = new ValueList();
            for (int i = 0; i < _names.Count; i++) vl.ValueListItems.Add(_names[i], _names[i]);
            return vl;
        }

        private void Hook(UltraGrid g)
        {
            if (_hooked) return;
            _hooked = true;

            try
            {
                g.ClickCellButton += new CellEventHandler(OnBtn);
            }
            catch (Exception)
            {
                _hooked = false;
            }
        }

        private void OnBtn(object sender, CellEventArgs e)
        {
            try
            {
                if (e == null || e.Cell == null || e.Cell.Column == null) return;
                if (e.Cell.Column.Key != EditCol) return;

                UltraGrid g = sender as UltraGrid;
                if (g == null) return;

                if (e.Cell.Row != null) g.ActiveRow = e.Cell.Row;

                bool early = (g.Name == G2);
                ContextMenuStrip m = new ContextMenuStrip();

                ToolStripMenuItem a = new ToolStripMenuItem("新增");
                a.Click += delegate(object s1, EventArgs e1) { Add(g, early); };

                ToolStripMenuItem d = new ToolStripMenuItem("修改");
                d.Click += delegate(object s2, EventArgs e2) { Scripter.ShowMessage("直接改单元格，改完点【保存】。", false); };

                ToolStripMenuItem x = new ToolStripMenuItem("删除");
                x.Click += delegate(object s3, EventArgs e3) { Del(g); };

                m.Items.Add(a);
                m.Items.Add(d);
                m.Items.Add(x);
                m.Show(g, g.PointToClient(Cursor.Position));
            }
            catch (Exception ex)
            {
                Scripter.ShowMessage("菜单失败：" + ex.Message, true);
            }
        }

        private void Add(UltraGrid g, bool early)
        {
            try
            {
                DataTable t = g.DataSource as DataTable;
                if (t == null)
                {
                    DataSet ds = g.DataSource as DataSet;
                    if (ds != null && ds.Tables.Count > 0) t = ds.Tables[0];
                }
                if (t == null)
                {
                    Scripter.ShowMessage("网格数据不可写。", true);
                    return;
                }

                DataRow r = t.NewRow();
                if (early && t.Columns.Contains("ShiftName")) r["ShiftName"] = "早班";
                r[EditCol] = "编辑";
                t.Rows.Add(r);

                Scripter.ShowMessage("已新增一行，填好后点【保存】。", false);
            }
            catch (Exception ex)
            {
                Scripter.ShowMessage("新增失败：" + ex.Message, true);
            }
        }

        private void Del(UltraGrid g)
        {
            try
            {
                UltraGridRow row = g.ActiveRow;
                if (row == null)
                {
                    Scripter.ShowMessage("先点一下要删的行。", true);
                    return;
                }

                DataRowView v = row.ListObject as DataRowView;
                if (v == null || v.Row == null)
                {
                    Scripter.ShowMessage("这一行取不到数据。", true);
                    return;
                }

                if (MessageBox.Show("确定删除这一行？点【保存】才作废。", "删除", MessageBoxButtons.YesNo) != DialogResult.Yes) return;

                v.Row.Table.Rows.Remove(v.Row);
                Scripter.ShowMessage("已删除，点【保存】。", false);
            }
            catch (Exception ex)
            {
                Scripter.ShowMessage("删除失败：" + ex.Message, true);
            }
        }

        private void LoadPeople()
        {
            if (_nos.Count > 0) return;

            try
            {
                string q = ((char)39).ToString();
                string sql = "SELECT RTRIM(EmployeeNo) AS N, RTRIM(UserDescription) AS M FROM dbo.SysUser WITH(NOLOCK) "
                    + "WHERE LTRIM(RTRIM(EmployeeNo)) IN (" + q + "1003439" + q + "," + q + "1003153" + q + ","
                    + q + "1003076" + q + "," + q + "2061399" + q + ") ORDER BY EmployeeNo";

                DataSet ds = Scripter.GetSqlDataSet(sql);
                if (ds != null && ds.Tables.Count > 0)
                {
                    for (int i = 0; i < ds.Tables[0].Rows.Count; i++)
                    {
                        _nos.Add(Convert.ToString(ds.Tables[0].Rows[i]["N"]).Trim());
                        _names.Add(Convert.ToString(ds.Tables[0].Rows[i]["M"]).Trim());
                    }
                }
            }
            catch (Exception)
            {
            }

            if (_nos.Count > 0) return;

            _nos.Add("1003439"); _names.Add("卓镇宇");
            _nos.Add("1003153"); _names.Add("熊思思");
            _nos.Add("1003076"); _names.Add("杨欣雨");
            _nos.Add("2061399"); _names.Add("饶友明");
        }

        private void MakeList()
        {
            if (_vlNo != null) return;
            try
            {
                ValueList vl = new ValueList();
                for (int i = 0; i < _nos.Count; i++) vl.ValueListItems.Add(_nos[i], _nos[i]);
                _vlNo = vl;
            }
            catch (Exception)
            {
                _vlNo = null;
            }
        }

        private void Save()
        {
            Scripter.SetParameterValue("SaturdayPayload", Json(G1, false));
            Scripter.SetParameterValue("EarlyPayload", Json(G2, true));
            Scripter.RunMethod("SaveScheduleData");
            Scripter.ShowMessage("保存完成。", false);

            try
            {
                Scripter.RunMethod("LoadSaturdayDuty");
                Scripter.RunMethod("LoadEarlyShift");
            }
            catch (Exception)
            {
            }
        }

        private string Json(string gridName, bool early)
        {
            StringBuilder sb = new StringBuilder();
            sb.Append("[");

            UltraGrid g = GetGrid(gridName);
            bool first = true;

            if (g != null)
            {
                foreach (UltraGridRow row in g.Rows)
                {
                    if (row == null) continue;

                    bool skip = false;
                    try { skip = row.IsTemplateAddRow || row.IsDeleted; } catch (Exception) { }
                    if (skip) continue;

                    string date = D(row, early ? "ShiftDate" : "DutyDate");
                    string no = C(row, "EmployeeNo");
                    string nm = C(row, "EmployeeName");
                    string rk = C(row, "Remark");
                    string sh = early ? C(row, "ShiftName") : "";

                    if (date.Length == 0 && no.Length == 0 && nm.Length == 0) continue;

                    int idx = _nos.IndexOf(no);
                    if (idx < 0) idx = _names.IndexOf(nm);
                    if (idx >= 0) { no = _nos[idx]; nm = _names[idx]; }

                    if (!first) sb.Append(",");
                    first = false;

                    sb.Append("{\"d\":\"").Append(Esc(date))
                      .Append("\",\"s\":\"").Append(Esc(sh))
                      .Append("\",\"n\":\"").Append(Esc(no))
                      .Append("\",\"m\":\"").Append(Esc(nm))
                      .Append("\",\"k\":\"").Append(Esc(rk))
                      .Append("\"}");
                }
            }

            sb.Append("]");
            return sb.ToString();
        }

        private string C(UltraGridRow r, string k)
        {
            try
            {
                if (r.Cells[k] == null) return "";
                object v = r.Cells[k].Value;
                if (v == null || v == DBNull.Value) return "";
                return Convert.ToString(v).Trim();
            }
            catch (Exception)
            {
                return "";
            }
        }

        private string D(UltraGridRow r, string k)
        {
            try
            {
                if (r.Cells[k] == null) return "";
                object v = r.Cells[k].Value;
                if (v == null || v == DBNull.Value) return "";
                if (v is DateTime) return ((DateTime)v).ToString("yyyy-MM-dd");
                return Convert.ToString(v).Trim();
            }
            catch (Exception)
            {
                return "";
            }
        }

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