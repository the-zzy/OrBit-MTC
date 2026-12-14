SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @ObjectName NVARCHAR(200) = N'DutySchedule';
DECLARE @Script NVARCHAR(MAX) = N'using System;
using System.Collections;
using System.Collections.Generic;
using System.Data;
using System.Reflection;
using System.Reflection.Emit;
using System.Text;
using System.Windows.Forms;

namespace ScriptProj
{
    // 全反射版客户端脚本（v5）
    // 规则：一个 Infragistics 类型都不出现 —— 只用 System / System.Data / System.Windows.Forms / 反射。
    // 原因：客户端 12-11 升级后，只要脚本在方法签名里出现 16.2 类型（UltraGrid 等），
    //       整个类加载失败，客户端一行日志都不打，表现为网格不可编辑、没有编辑列。
    // 操作入口全部走客户端按钮回调 ButtonClick，不挂网格事件，避免依赖 16.2 委托类型。
    public class OrBitClass
    {
        public OrBitScript.OrBitAPI Scripter = new OrBitScript.OrBitAPI();

        private const string G1 = "SaturdayDutyGrid";
        private const string G2 = "EarlyShiftGrid";
        private const string EditCol = "EditAction";

        private static bool _hooked = false;
        private static string _lastStage = "";
        private static OrBitClass _me = null;

        // ---------------------------------------------------------------- 入口

        public void ScriptLoad()
        {
            _me = this;
            Say("ScriptLoad 到达");
            Probe();
        }

        public void TabActive()
        {
            Say("TabActive 到达");
            Prep(G1);
            Prep(G2);
        }

        public void ButtonClick(string buttonName)
        {
            if (buttonName == null) return;

            try
            {
                string n = buttonName.ToUpper();

                if (n == "ADDSCHEDULEROW")
                {
                    AddRow();
                }
                else if (n == "DELETESCHEDULEROW")
                {
                    DeleteRow();
                }
                else if (n == "SAVESCHEDULE")
                {
                    Save();
                }
                else if (n == "PUSHSCHEDULE")
                {
                    Scripter.RunMethod("PushScheduleData");
                    Say("已推送");
                }
                else if (n == "LOADSATURDAYDUTY" || n == "LOADEARLYSHIFT")
                {
                    Prep(G1);
                    Prep(G2);
                }
            }
            catch (Exception ex)
            {
                Say("操作失败 " + ex.Message);
            }
        }

        // ---------------------------------------------------------------- 诊断

        private void Say(string s)
        {
            try { Scripter.ShowMessage("[排班 v5] " + s, false); }
            catch (Exception) { }
        }

        private void Probe()
        {
            try
            {
                Type t = typeof(OrBitScript.OrBitAPI);
                string[] names = new string[]
                {
                    "MESTxnPanel", "ShowMessage", "GetParameterValue",
                    "SetParameterValue", "GetParameterDataSet", "RunMethod"
                };

                StringBuilder sb = new StringBuilder();
                for (int i = 0; i < names.Length; i++)
                {
                    MemberInfo[] mi = t.GetMember(names[i]);
                    sb.Append(names[i]).Append((mi != null && mi.Length > 0) ? "=有 " : "=无 ");
                }
                Say(sb.ToString());

                Panel p = Scripter.MESTxnPanel;
                Say("面板控件数 " + (p == null ? -1 : p.Controls.Count));

                if (p != null)
                {
                    foreach (Control c in p.Controls)
                    {
                        if (c == null) continue;
                        if (c.GetType().Name != "UltraGrid") continue;
                        Say("网格 " + c.Name + " 数据源 " + SrcType(c));
                    }
                }
            }
            catch (Exception ex)
            {
                Say("诊断异常 " + ex.Message);
            }
        }

        // ---------------------------------------------------------------- 网格

        private Control FindGrid(string name)
        {
            try
            {
                Panel p = Scripter.MESTxnPanel;
                if (p == null) return null;

                foreach (Control c in p.Controls)
                {
                    if (c == null) continue;
                    if (c.Name == name) return c;
                }

                foreach (Control c in p.Controls)
                {
                    if (c == null) continue;
                    Control hit = FindDeep(c, name);
                    if (hit != null) return hit;
                }
            }
            catch (Exception)
            {
            }
            return null;
        }

        private Control FindDeep(Control parent, string name)
        {
            try
            {
                foreach (Control c in parent.Controls)
                {
                    if (c == null) continue;
                    if (c.Name == name) return c;
                    Control hit = FindDeep(c, name);
                    if (hit != null) return hit;
                }
            }
            catch (Exception)
            {
            }
            return null;
        }

        private string SrcType(Control g)
        {
            try
            {
                object src = GetProp(g, "DataSource");
                if (src == null) return "null";
                return src.GetType().Name;
            }
            catch (Exception)
            {
                return "err";
            }
        }

        private object GetProp(object o, string prop)
        {
            if (o == null) return null;
            PropertyInfo pi = o.GetType().GetProperty(prop);
            if (pi == null) return null;
            return pi.GetValue(o, null);
        }

        private void SetProp(object o, string prop, object value)
        {
            if (o == null) return;
            PropertyInfo pi = o.GetType().GetProperty(prop);
            if (pi == null) return;
            pi.SetValue(o, value, null);
        }

        private DataTable GetTable(Control g)
        {
            object src = GetProp(g, "DataSource");
            DataSet ds = src as DataSet;
            if (ds != null)
            {
                if (ds.Tables.Count == 0) return null;
                return ds.Tables[0].Copy();
            }

            DataTable t = src as DataTable;
            if (t != null) return t.Copy();
            return null;
        }

        private void Prep(string gridName)
        {
            Control g = FindGrid(gridName);
            if (g == null)
            {
                Say("找不到网格 " + gridName);
                return;
            }

            DataTable t = GetTable(g);
            if (t == null)
            {
                Say("网格没有数据 " + gridName);
                return;
            }

            if (!t.Columns.Contains(EditCol)) t.Columns.Add(EditCol, typeof(string));
            for (int i = 0; i < t.Rows.Count; i++) t.Rows[i][EditCol] = "编辑";

            try { t.AcceptChanges(); } catch (Exception) { }

            SetProp(g, "DataSource", t);
            Style(g, gridName);
            Hook(g);
        }

        // 打开网格的增删改权限，并把日期列设成日历、编辑列设成按钮
        private void Style(Control g, string gridName)
        {
            try
            {
                object layout = GetProp(g, "DisplayLayout");
                if (layout == null) return;

                object bands = GetProp(layout, "Bands");
                if (bands == null) return;

                PropertyInfo item = bands.GetType().GetProperty("Item", new Type[] { typeof(int) });
                object band = item == null ? null : item.GetValue(bands, new object[] { 0 });
                if (band == null) return;

                object ov = GetProp(band, "Override");
                if (ov != null)
                {
                    SetEnum(ov, "AllowUpdate", "True");
                    SetEnum(ov, "AllowDelete", "True");
                    SetEnum(ov, "AllowAddNew", "TemplateOnBottom");
                    SetEnum(ov, "RowSelectors", "True");
                    SetEnum(ov, "CellClickAction", "Edit");
                }

                object cols = GetProp(band, "Columns");
                if (cols == null) return;

                string dateCol = (gridName == G2) ? "ShiftDate" : "DutyDate";

                foreach (object col in (IEnumerable)cols)
                {
                    string key = Convert.ToString(GetProp(col, "Key"));
                    if (key.Length == 0) continue;

                    if (key == dateCol) SetEnum(col, "Style", "DropDownCalendar");
                    else if (key == EditCol) SetEnum(col, "Style", "EditButton");
                }
            }
            catch (Exception ex)
            {
                Say("样式设置失败 " + ex.Message);
            }
        }

        private void SetEnum(object target, string prop, string value)
        {
            try
            {
                PropertyInfo pi = target.GetType().GetProperty(prop);
                if (pi == null) return;
                if (!pi.PropertyType.IsEnum) return;
                object v = Enum.Parse(pi.PropertyType, value);
                pi.SetValue(target, v, null);
            }
            catch (Exception)
            {
            }
        }

        // 给网格挂 ClickCellButton：事件委托类型是 16.2 里的类型，只能运行时动态生成
        private void Hook(Control g)
        {
            if (_hooked) return;

            try
            {
                EventInfo ei = g.GetType().GetEvent("ClickCellButton");
                if (ei == null)
                {
                    Say("没有 ClickCellButton 事件");
                    return;
                }

                Type ht = ei.EventHandlerType;
                MethodInfo invoke = ht.GetMethod("Invoke");
                ParameterInfo[] ps = invoke.GetParameters();

                DynamicMethod dm = new DynamicMethod("OnEditClick", typeof(void), new Type[] { ps[0].ParameterType, ps[1].ParameterType }, typeof(OrBitClass).Module, true);
                ILGenerator il = dm.GetILGenerator();
                il.Emit(OpCodes.Ldarg_0);
                il.Emit(OpCodes.Ldarg_1);
                il.Emit(OpCodes.Call, typeof(OrBitClass).GetMethod("OnEditClick"));
                il.Emit(OpCodes.Ret);

                Delegate d = dm.CreateDelegate(ht, this);
                ei.AddEventHandler(g, d);
                _hooked = true;
            }
            catch (Exception ex)
            {
                Say("挂事件失败 " + ex.Message);
            }
        }

        public static void OnEditClick(object sender, object e)
        {
            try
            {
                if (e == null) return;

                PropertyInfo pi = e.GetType().GetProperty("Cell");
                object cell = pi == null ? null : pi.GetValue(e, null);
                if (cell == null) return;

                object column = GetPropStatic(cell, "Column");
                if (column == null) return;

                string key = Convert.ToString(GetPropStatic(column, "Key"));
                if (key != EditCol) return;

                Control g = sender as Control;
                if (g == null) return;

                ContextMenuStrip menu = new ContextMenuStrip();

                ToolStripMenuItem miAdd = new ToolStripMenuItem("新增");
                miAdd.Click += delegate(object s1, EventArgs e1) { if (_me != null) _me.AddRowTo(g); };

                ToolStripMenuItem miEdit = new ToolStripMenuItem("修改");
                miEdit.Click += delegate(object s2, EventArgs e2) { if (_me != null) _me.Say("直接在本行修改后点保存"); };

                ToolStripMenuItem miDel = new ToolStripMenuItem("删除");
                miDel.Click += delegate(object s3, EventArgs e3) { if (_me != null) _me.DeleteRowFrom(g); };

                menu.Items.Add(miAdd);
                menu.Items.Add(miEdit);
                menu.Items.Add(miDel);
                menu.Show(g, g.PointToClient(Cursor.Position));
            }
            catch (Exception ex)
            {
                if (_me != null) _me.Say("菜单失败 " + ex.Message);
            }
        }

        private static object GetPropStatic(object o, string prop)
        {
            if (o == null) return null;
            PropertyInfo pi = o.GetType().GetProperty(prop);
            if (pi == null) return null;
            return pi.GetValue(o, null);
        }

        // ---------------------------------------------------------------- 行操作

        // 取当前活动的网格：有激活行的优先，否则取第一个
        private Control CurrentGrid()
        {
            Control g1 = FindGrid(G1);
            Control g2 = FindGrid(G2);
            if (g1 == null) return g2;
            if (g2 == null) return g1;

            object a1 = GetProp(g1, "ActiveRow");
            object a2 = GetProp(g2, "ActiveRow");
            if (a1 != null && a2 == null) return g1;
            if (a2 != null && a1 == null) return g2;
            return g1;
        }

        private void AddRow()
        {
            Control g = CurrentGrid();
            if (g == null) { Say("没有可用的网格"); return; }
            AddRowTo(g);
        }

        private void AddRowTo(Control g)
        {
            try
            {
                DataTable t = GetTable(g);
                if (t == null) { Say("网格数据不可写"); return; }

                DataRow r = t.NewRow();
                if (t.Columns.Contains("ShiftName")) r["ShiftName"] = "早班";
                if (t.Columns.Contains(EditCol)) r[EditCol] = "编辑";
                t.Rows.Add(r);
                try { t.AcceptChanges(); } catch (Exception) { }

                SetProp(g, "DataSource", t);
                Say("已新增一行，填好后点保存");
            }
            catch (Exception ex)
            {
                Say("新增失败 " + ex.Message);
            }
        }

        private void DeleteRow()
        {
            Control g = CurrentGrid();
            if (g == null) { Say("没有可用的网格"); return; }
            DeleteRowFrom(g);
        }

        private void DeleteRowFrom(Control g)
        {
            try
            {
                DataTable t = GetTable(g);
                if (t == null) { Say("网格数据不可写"); return; }

                object row = GetProp(g, "ActiveRow");
                if (row == null) { Say("请先点一下要删除的那一行"); return; }

                object idx = GetProp(row, "Index");
                if (idx == null) { Say("取不到行号"); return; }

                int i = Convert.ToInt32(idx);
                if (i < 0 || i >= t.Rows.Count) { Say("行号超出范围"); return; }

                t.Rows.RemoveAt(i);
                try { t.AcceptChanges(); } catch (Exception) { }

                SetProp(g, "DataSource", t);
                Say("已删除一行，点保存生效");
            }
            catch (Exception ex)
            {
                Say("删除失败 " + ex.Message);
            }
        }

        // ---------------------------------------------------------------- 保存

        private void Save()
        {
            try
            {
                string month = Scripter.GetParameterValue("DutyMonth");
                if (month == null || month.Trim().Length == 0)
                {
                    month = DateTime.Now.ToString("yyyy-MM");
                    Scripter.SetParameterValue("DutyMonth", month);
                }

                Scripter.SetParameterValue("SaturdayPayload", BuildJson(G1, false));
                Scripter.SetParameterValue("EarlyPayload", BuildJson(G2, true));

                Scripter.RunMethod("SaveScheduleData");
                Say("已保存 " + month);
            }
            catch (Exception ex)
            {
                Say("保存失败 " + ex.Message);
            }
        }

        private string BuildJson(string gridName, bool early)
        {
            Control g = FindGrid(gridName);
            if (g == null) return "[]";

            DataTable t = GetTable(g);
            if (t == null) return "[]";

            StringBuilder sb = new StringBuilder();
            sb.Append("[");

            bool first = true;
            for (int i = 0; i < t.Rows.Count; i++)
            {
                DataRow r = t.Rows[i];

                string d = Cell(r, early ? "ShiftDate" : "DutyDate");
                string n = Cell(r, "EmployeeNo");
                string m = Cell(r, "EmployeeName");
                string k = Cell(r, "Remark");
                string s = Cell(r, "ShiftName");

                if (d.Length == 0 && n.Length == 0) continue;

                if (!first) sb.Append(",");
                first = false;

                sb.Append("{");
                sb.Append("\"d\":\"").Append(Esc(d)).Append("\",");
                if (early) sb.Append("\"s\":\"").Append(Esc(s)).Append("\",");
                sb.Append("\"n\":\"").Append(Esc(n)).Append("\",");
                sb.Append("\"m\":\"").Append(Esc(m)).Append("\",");
                sb.Append("\"k\":\"").Append(Esc(k)).Append("\"");
                sb.Append("}");
            }

            sb.Append("]");
            return sb.ToString();
        }

        private static string Cell(DataRow r, string col)
        {
            try
            {
                if (!r.Table.Columns.Contains(col)) return "";
                object v = r[col];
                if (v == null || v == DBNull.Value) return "";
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
            return s.Replace("\\", "\\\\").Replace("\"", "\\\"");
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