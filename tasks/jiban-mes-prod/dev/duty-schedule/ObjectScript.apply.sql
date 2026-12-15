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
    // 值班/早班排班页客户端脚本（静态事务对象 DutySchedule / 插件 SDTY）
    //
    // 交互：
    //   打开页面默认只读；点【编辑】解锁，整表可直接改单元格、底部模板行新增；
    //   点【删除当前行】删除选中行（弹确认）；点【保存】成功后自动锁回只读。
    //   日期列下拉日历，工号/姓名列下拉四人名单并两列联动。
    //
    // 约束：源码里不能出现任何 Infragistics 类型（包括 using、字段、方法签名）。
    // 客户端 12-11 升级后，脚本签名里只要出现 16.2 类型就整类加载失败且不报错。
    // 所以网格一律当 Control 处理，属性、样式、事件全部走反射。
    // 源码里也不能出现单引号（入库 SQL 直接嵌在 N 字符串里），字符统一双引号。
    public class OrBitClass
    {
        public OrBitScript.OrBitAPI Scripter = new OrBitScript.OrBitAPI();

        private const string G1 = "SaturdayDutyGrid";
        private const string G2 = "EarlyShiftGrid";

        // 当前脚本实例：事件委托由反射动态生成，只能回调静态方法
        private static OrBitClass _current = null;

        // 已挂过事件的网格控件（按控件实例记，页面重开新控件会重新挂）
        private List<Control> _hookedGrids = new List<Control>();

        // 最后一次点击所在的网格：新增/删除都按它判断操作哪张表
        private Control _lastGrid = null;

        // 编辑模式：默认只读
        private bool _editing = false;

        // 按钮回调防重入（保存/推送内部会 RunMethod，可能再触发 ButtonClick）
        private bool _busy = false;

        // 人员联动写另一列时防重入
        private bool _mirroring = false;

        // 四人名单（下拉值列表每次按网格新建，反射创建失败则退回普通文本列）
        private List<string> _empNos = new List<string>();
        private List<string> _empNames = new List<string>();

        private static readonly Dictionary<string, string> SatCaptions = new Dictionary<string, string>()
        {
            { "DutyDate", "值班日期" },
            { "EmployeeNo", "工号" },
            { "EmployeeName", "姓名" },
            { "Remark", "备注" }
        };

        private static readonly Dictionary<string, string> EarlyCaptions = new Dictionary<string, string>()
        {
            { "ShiftDate", "早班日期" },
            { "ShiftName", "班次" },
            { "EmployeeNo", "工号" },
            { "EmployeeName", "姓名" },
            { "Remark", "备注" }
        };

        // ============================================================
        // 入口
        // ============================================================

        public void ScriptLoad()
        {
            _current = this;
            _editing = false;
            try
            {
                SetDefaultMonth();
                PrepAll();
            }
            catch (Exception)
            {
            }
        }

        // 页签激活：两个读取方法已设自动执行并刷网格，这里只补默认月份和样式
        public void TabActive()
        {
            _current = this;
            try
            {
                SetDefaultMonth();
                PrepAll();
            }
            catch (Exception ex)
            {
                Message("页面初始化失败：" + ex.Message, true);
            }
        }

        public void ButtonClick(string buttonName)
        {
            _current = this;
            if (buttonName == null) return;

            string name = buttonName.Trim().ToUpperInvariant();
            if (name.Length == 0) return;

            // 保存/推送调 RunMethod 后会再回调 ButtonClick，直接忽略
            if (name == "SAVESCHEDULEDATA" || name == "PUSHSCHEDULEDATA") return;

            if (_busy) return;
            _busy = true;
            try
            {
                if (name == "EDITSCHEDULE")
                {
                    ToggleEdit();
                }
                else if (name == "SAVESCHEDULE")
                {
                    Save();
                }
                else if (name == "PUSHSCHEDULE")
                {
                    // 推送结果由服务端 ServerMessage 弹框，这里不另报成功
                    Scripter.RunMethod("PushScheduleData");
                }
                else if (name == "ADDSCHEDULEROW")
                {
                    AddRow();
                }
                else if (name == "DELETESCHEDULEROW")
                {
                    DeleteRow();
                }
                else if (name == "LOADSATURDAYDUTY" || name == "LOADEARLYSHIFT")
                {
                    // 客户端跑完服务端读取方法后回调这里，数据已进网格，补样式
                    PrepAll();
                }
            }
            catch (Exception ex)
            {
                Message("操作失败：" + ex.Message, true);
            }
            finally
            {
                _busy = false;
            }
        }

        // ============================================================
        // 编辑模式开关
        // ============================================================

        private void ToggleEdit()
        {
            _editing = !_editing;
            PrepAll();
            if (_editing)
            {
                Message("已进入编辑模式，改完点【保存】。", false);
            }
            else
            {
                Message("已锁定为只读。", false);
            }
        }

        private void SetReadOnly()
        {
            _editing = false;
            ApplyModeAll();
        }

        // ============================================================
        // 网格准备
        // ============================================================

        private void PrepAll()
        {
            PrepGrid(G1, SatCaptions);
            PrepGrid(G2, EarlyCaptions);
        }

        private void ApplyModeAll()
        {
            Control g1 = FindGrid(G1);
            if (g1 != null) ApplyEditMode(g1, _editing);
            Control g2 = FindGrid(G2);
            if (g2 != null) ApplyEditMode(g2, _editing);
        }

        // 把服务端数据复制成可写 DataTable，日期列转 DateTime，再绑回网格并按模式加锁
        private void PrepGrid(string gridName, Dictionary<string, string> captions)
        {
            Control grid = FindGrid(gridName);
            if (grid == null) return;

            try
            {
                DataTable table = ReadTable(grid, gridName);
                if (table == null || table.Columns.Count == 0) return;

                string dateCol = DateColumnOf(gridName);
                ConvertDateColumn(table, dateCol);
                try { table.AcceptChanges(); } catch (Exception) { }

                SetProp(grid, "DataSource", table);
                ApplyColumns(grid, gridName, captions, dateCol);
                ApplyEditMode(grid, _editing);
                HookGrid(grid);
            }
            catch (Exception ex)
            {
                Message("网格初始化失败（" + GridLabel(gridName) + "）：" + ex.Message, true);
            }
        }

        // 网格数据源 -> 可写副本。DataSource 为空时退回读网格参数自己的 DataSet
        private DataTable ReadTable(Control grid, string gridName)
        {
            object src = GetProp(grid, "DataSource");
            if (src == null)
            {
                try { src = Scripter.GetParameterDataSet(gridName); }
                catch (Exception) { src = null; }
            }
            return CopyTable(src);
        }

        // 当前绑定在网格上的 DataTable（未复制，改它直接反映到网格）
        private DataTable BoundTable(Control grid)
        {
            object src = GetProp(grid, "DataSource");
            DataTable dt = src as DataTable;
            if (dt != null) return dt;

            DataSet ds = src as DataSet;
            if (ds != null && ds.Tables.Count > 0) return ds.Tables[0];
            return null;
        }

        private static DataTable CopyTable(object src)
        {
            DataSet ds = src as DataSet;
            if (ds != null) return ds.Tables.Count > 0 ? ds.Tables[0].Copy() : null;

            DataTable dt = src as DataTable;
            if (dt != null) return dt.Copy();

            DataView dv = src as DataView;
            if (dv != null) return dv.Table.Copy();

            return null;
        }

        // 只读：不允许改、不允许模板行新增、不允许删；编辑：全开
        private void ApplyEditMode(Control grid, bool editing)
        {
            try
            {
                object layout = GetProp(grid, "DisplayLayout");
                if (layout == null) return;

                object[] targets = new object[] { GetProp(layout, "Override"), null };
                object band = GetBand(layout);
                if (band != null) targets[1] = GetProp(band, "Override");

                for (int i = 0; i < targets.Length; i++)
                {
                    object ov = targets[i];
                    if (ov == null) continue;

                    SetEnumProp(ov, "AllowUpdate", editing ? "True" : "False");
                    SetEnumProp(ov, "AllowDelete", editing ? "True" : "False");
                    SetEnumProp(ov, "AllowAddNew", editing ? "TemplateOnBottom" : "No");
                    SetEnumProp(ov, "RowSelectors", "True");
                    SetEnumProp(ov, "CellClickAction", editing ? "Edit" : "CellSelect");
                }

                // 列级激活再设一层，防止客户端忽略开关键
                object cols = GetProp(band, "Columns");
                if (cols != null)
                {
                    foreach (object col in (IEnumerable)cols)
                    {
                        string key = Convert.ToString(GetProp(col, "Key"));
                        if (key.Length == 0) continue;
                        SetEnumProp(col, "CellActivation", editing ? "AllowEdit" : "ActivateOnly");
                    }
                }
            }
            catch (Exception)
            {
            }
        }

        // 表头中文、日期列日历、工号/姓名列下拉
        private void ApplyColumns(Control grid, string gridName, Dictionary<string, string> captions, string dateCol)
        {
            try
            {
                object layout = GetProp(grid, "DisplayLayout");
                object band = GetBand(layout);
                if (band == null) return;

                object cols = GetProp(band, "Columns");
                if (cols == null) return;

                EnsureEmployees();

                // 每个网格各建一份 ValueList：同一个 ValueList 挂第二个网格会被拒绝
                object listByNo = null;
                object listByName = null;

                foreach (object col in (IEnumerable)cols)
                {
                    string key = Convert.ToString(GetProp(col, "Key"));
                    if (key.Length == 0) continue;

                    string cap;
                    if (captions.TryGetValue(key, out cap))
                    {
                        // v16.2 列标题在 Header.Caption，col.Caption 是对象
                        object header = GetProp(col, "Header");
                        if (header != null) SetProp(header, "Caption", cap);
                    }

                    if (key == dateCol)
                    {
                        SetEnumProp(col, "Style", "DropDownCalendar");
                        try { SetProp(col, "Format", "yyyy-MM-dd"); } catch (Exception) { }
                    }
                    else if (key == "EmployeeNo")
                    {
                        if (listByNo == null) listByNo = BuildValueList(_empNos);
                        if (listByNo != null)
                        {
                            SetEnumProp(col, "Style", "DropDownList");
                            SetProp(col, "ValueList", listByNo);
                        }
                    }
                    else if (key == "EmployeeName")
                    {
                        if (listByName == null) listByName = BuildValueList(_empNames);
                        if (listByName != null)
                        {
                            SetEnumProp(col, "Style", "DropDownList");
                            SetProp(col, "ValueList", listByName);
                        }
                    }
                }
            }
            catch (Exception)
            {
            }
        }

        // 日期列由字符串改成 DateTime，单元格才会弹日历
        private void ConvertDateColumn(DataTable table, string colName)
        {
            if (!table.Columns.Contains(colName)) return;

            DataColumn old = table.Columns[colName];
            if (old.DataType == typeof(DateTime)) return;

            int ordinal = old.Ordinal;
            List<object> values = new List<object>();
            for (int i = 0; i < table.Rows.Count; i++)
            {
                string s = Convert.ToString(table.Rows[i][colName]).Trim();
                DateTime d;
                values.Add(DateTime.TryParse(s, out d) ? (object)d : DBNull.Value);
            }

            table.Columns.Remove(old);
            DataColumn nc = new DataColumn(colName, typeof(DateTime));
            table.Columns.Add(nc);
            nc.SetOrdinal(ordinal);

            for (int i = 0; i < table.Rows.Count; i++)
            {
                table.Rows[i][colName] = values[i];
            }
        }

        // ============================================================
        // 人员名单与下拉值列表（反射创建 Infragistics.Win.ValueList）
        // ============================================================

        private void EnsureEmployees()
        {
            if (_empNos.Count == 0) LoadEmployees();
        }

        // 反射创建 Infragistics.Win.ValueList：值 = 显示文本 = 名单项；失败返回 null
        private static object BuildValueList(List<string> items)
        {
            if (items == null || items.Count == 0) return null;

            try
            {
                Type vlType = FindType("Infragistics.Win.ValueList");
                if (vlType == null) return null;

                object vl = Activator.CreateInstance(vlType);
                object listItems = GetProp(vl, "ValueListItems");
                if (listItems == null) return null;

                MethodInfo add = FindAddMethod(listItems.GetType());
                if (add == null) return null;

                for (int i = 0; i < items.Count; i++)
                {
                    add.Invoke(listItems, new object[] { items[i], items[i] });
                }
                return vl;
            }
            catch (Exception)
            {
                return null;
            }
        }

        private static MethodInfo FindAddMethod(Type itemCollectionType)
        {
            MethodInfo[] all = itemCollectionType.GetMethods();
            for (int i = 0; i < all.Length; i++)
            {
                if (all[i].Name != "Add") continue;
                ParameterInfo[] ps = all[i].GetParameters();
                if (ps.Length == 2 && ps[0].ParameterType == typeof(object) && ps[1].ParameterType == typeof(string))
                {
                    return all[i];
                }
            }
            return null;
        }

        private void LoadEmployees()
        {
            try
            {
                char q = (char)39;
                StringBuilder sql = new StringBuilder();
                sql.Append("SELECT RTRIM(EmployeeNo) AS EmployeeNo, RTRIM(UserDescription) AS EmployeeName ");
                sql.Append("FROM dbo.SysUser WITH(NOLOCK) WHERE RTRIM(EmployeeNo) IN (");
                sql.Append(q).Append("1003439").Append(q).Append(",");
                sql.Append(q).Append("1003153").Append(q).Append(",");
                sql.Append(q).Append("1003076").Append(q).Append(",");
                sql.Append(q).Append("2061399").Append(q).Append(") ORDER BY EmployeeNo");

                DataSet ds = Scripter.GetSqlDataSet(sql.ToString());
                if (ds != null && ds.Tables.Count > 0)
                {
                    DataTable t = ds.Tables[0];
                    for (int i = 0; i < t.Rows.Count; i++)
                    {
                        string no = Convert.ToString(t.Rows[i][0]).Trim();
                        string name = Convert.ToString(t.Rows[i][1]).Trim();
                        if (no.Length == 0 || name.Length == 0) continue;
                        _empNos.Add(no);
                        _empNames.Add(name);
                    }
                }
            }
            catch (Exception)
            {
            }

            if (_empNos.Count > 0) return;

            // 查不到就按固定四人兜底
            _empNos.Add("1003439"); _empNames.Add("卓镇宇");
            _empNos.Add("1003153"); _empNames.Add("熊思思");
            _empNos.Add("1003076"); _empNames.Add("杨欣雨");
            _empNos.Add("2061399"); _empNames.Add("饶友明");
        }

        // 工号 / 姓名任一列变了，另一列跟着变
        private void HandlePersonCell(object e)
        {
            if (_mirroring) return;

            try
            {
                object cell = GetProp(e, "Cell");
                if (cell == null) return;

                object col = GetProp(cell, "Column");
                string key = col == null ? "" : Convert.ToString(GetProp(col, "Key"));
                if (key != "EmployeeNo" && key != "EmployeeName") return;

                object gridRow = GetProp(cell, "Row");
                if (gridRow == null) return;

                object listObject = GetProp(gridRow, "ListObject");
                DataRowView view = listObject as DataRowView;
                if (view == null) return;

                DataRow dr = view.Row;
                if (dr == null || dr.Table == null) return;
                if (!dr.Table.Columns.Contains("EmployeeNo") || !dr.Table.Columns.Contains("EmployeeName")) return;

                string no = Convert.ToString(dr["EmployeeNo"]).Trim();
                string name = Convert.ToString(dr["EmployeeName"]).Trim();
                if (_empNos.Count == 0) LoadEmployees();

                int idx = -1;
                if (key == "EmployeeNo" && no.Length > 0) idx = _empNos.IndexOf(no);
                else if (key == "EmployeeName" && name.Length > 0) idx = _empNames.IndexOf(name);
                if (idx < 0) return;

                _mirroring = true;
                try
                {
                    if (_empNos[idx] != Convert.ToString(dr["EmployeeNo"]).Trim()) dr["EmployeeNo"] = _empNos[idx];
                    if (_empNames[idx] != Convert.ToString(dr["EmployeeName"]).Trim()) dr["EmployeeName"] = _empNames[idx];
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
        // 事件挂接（委托类型是 16.2 的，只能运行时用 DynamicMethod 生成）
        // ============================================================

        private void HookGrid(Control grid)
        {
            if (_hookedGrids.Contains(grid)) return;
            _hookedGrids.Add(grid);

            HookEvent(grid, "ClickCell", "OnGridCellClick");
            HookEvent(grid, "AfterCellUpdate", "OnCellChanged");
            HookEvent(grid, "CellChange", "OnCellChanged");
            HookEvent(grid, "CellListSelect", "OnCellChanged");
        }

        private void HookEvent(Control grid, string eventName, string handlerName)
        {
            try
            {
                EventInfo ei = grid.GetType().GetEvent(eventName);
                if (ei == null) return;

                MethodInfo invoke = ei.EventHandlerType.GetMethod("Invoke");
                if (invoke == null) return;

                ParameterInfo[] ps = invoke.GetParameters();
                if (ps.Length != 2) return;

                // 注意：CreateDelegate 不能绑定 target，否则参数个数对不上会抛 ArgumentException
                DynamicMethod dm = new DynamicMethod(
                    handlerName + "_" + grid.GetHashCode(),
                    typeof(void),
                    new Type[] { ps[0].ParameterType, ps[1].ParameterType },
                    typeof(OrBitClass).Module,
                    true);

                ILGenerator il = dm.GetILGenerator();
                il.Emit(OpCodes.Ldarg_0);
                il.Emit(OpCodes.Ldarg_1);
                il.Emit(OpCodes.Call, typeof(OrBitClass).GetMethod(handlerName));
                il.Emit(OpCodes.Ret);

                Delegate d = dm.CreateDelegate(ei.EventHandlerType);
                ei.AddEventHandler(grid, d);
            }
            catch (Exception)
            {
            }
        }

        // 网格里任意单元格被点：记住当前操作的是哪张网格
        public static void OnGridCellClick(object sender, object e)
        {
            OrBitClass self = _current;
            if (self == null) return;

            Control grid = sender as Control;
            if (grid != null && !grid.IsDisposed) self._lastGrid = grid;
        }

        public static void OnCellChanged(object sender, object e)
        {
            OrBitClass self = _current;
            if (self == null) return;

            Control grid = sender as Control;
            if (grid != null && !grid.IsDisposed) self._lastGrid = grid;

            self.HandlePersonCell(e);
        }

        // ============================================================
        // 行操作
        // ============================================================

        private void AddRow()
        {
            if (!_editing)
            {
                Message("请先点【编辑】进入编辑模式。", true);
                return;
            }

            Control grid = CurrentGrid();
            if (grid == null) { Message("没有可用的网格。", true); return; }
            AddRowTo(grid);
        }

        private void AddRowTo(Control grid)
        {
            try
            {
                DataTable table = BoundTable(grid);
                if (table == null)
                {
                    Message("网格还没加载数据，无法新增。", true);
                    return;
                }

                DataRow row = table.NewRow();
                if (table.Columns.Contains("ShiftName")) row["ShiftName"] = "早班";
                table.Rows.Add(row);

                Message("已在【" + GridLabel(GridNameOf(grid)) + "】新增一行，填好后点保存。", false);
            }
            catch (Exception ex)
            {
                Message("新增失败：" + ex.Message, true);
            }
        }

        private void DeleteRow()
        {
            if (!_editing)
            {
                Message("请先点【编辑】进入编辑模式。", true);
                return;
            }

            Control grid = CurrentGrid();
            if (grid == null) { Message("没有可用的网格。", true); return; }
            DeleteRowFrom(grid);
        }

        private void DeleteRowFrom(Control grid)
        {
            try
            {
                DataTable table = BoundTable(grid);
                if (table == null)
                {
                    Message("网格还没加载数据，无法删除。", true);
                    return;
                }

                object rowObj = GetProp(grid, "ActiveRow");
                if (rowObj == null)
                {
                    Message("请先点一下要删除的那一行。", true);
                    return;
                }

                // 模板行还没保存成数据行，不用删
                if (IsTemplateOrAddRow(rowObj))
                {
                    Message("这一行还没填，不用删。", false);
                    return;
                }

                DataRow row = ResolveDataRow(rowObj, table);
                if (row == null)
                {
                    Message("请先点一下要删除的那一行。", true);
                    return;
                }

                string gridLabel = GridLabel(GridNameOf(grid));
                DialogResult answer = MessageBox.Show(
                    "确定删除【" + gridLabel + "】里的这一行？点【保存】后才会真正作废。",
                    "删除",
                    MessageBoxButtons.YesNo,
                    MessageBoxIcon.Question);

                if (answer != DialogResult.Yes) return;

                if (row.RowState != DataRowState.Deleted) table.Rows.Remove(row);

                Message("已删除一行，点保存后生效。", false);
            }
            catch (Exception ex)
            {
                Message("删除失败：" + ex.Message, true);
            }
        }

        private static bool IsTemplateOrAddRow(object rowObj)
        {
            try
            {
                object t = GetPropStatic(rowObj, "IsTemplateAddRow");
                if (t is bool && (bool)t) return true;
                object a = GetPropStatic(rowObj, "IsAddRow");
                if (a is bool && (bool)a) return true;
            }
            catch (Exception)
            {
            }
            return false;
        }

        // 网格行 -> DataTable 行：优先用 ListObject（排序后也不会错行）
        private static DataRow ResolveDataRow(object rowObj, DataTable table)
        {
            if (rowObj == null) return null;

            try
            {
                object listObject = GetPropStatic(rowObj, "ListObject");
                DataRowView view = listObject as DataRowView;
                if (view != null && view.Row != null && view.Row.Table == table) return view.Row;
            }
            catch (Exception)
            {
            }

            try
            {
                object idx = GetPropStatic(rowObj, "Index");
                if (idx != null)
                {
                    int i = Convert.ToInt32(idx);
                    if (i >= 0 && i < table.Rows.Count) return table.Rows[i];
                }
            }
            catch (Exception)
            {
            }

            return null;
        }

        // 当前操作网格：最后点过的网格优先，其次看哪张有激活行
        private Control CurrentGrid()
        {
            try
            {
                if (_lastGrid != null && !_lastGrid.IsDisposed) return _lastGrid;
            }
            catch (Exception)
            {
            }

            Control g1 = FindGrid(G1);
            Control g2 = FindGrid(G2);
            if (g1 == null) return g2;
            if (g2 == null) return g1;

            object a1 = GetProp(g1, "ActiveRow");
            object a2 = GetProp(g2, "ActiveRow");
            if (a2 != null && a1 == null) return g2;
            return g1;
        }

        // ============================================================
        // 保存
        // ============================================================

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

                int badRow = 0;
                string satJson = BuildJson(G1, false, out badRow);
                if (badRow > 0)
                {
                    Message("周六值班第 " + badRow + " 行还没选日期，请补全后再保存。", true);
                    return;
                }

                string earlyJson = BuildJson(G2, true, out badRow);
                if (badRow > 0)
                {
                    Message("每月早班第 " + badRow + " 行还没选日期，请补全后再保存。", true);
                    return;
                }

                Scripter.SetParameterValue("SaturdayPayload", satJson);
                Scripter.SetParameterValue("EarlyPayload", earlyJson);
                Scripter.RunMethod("SaveScheduleData");

                // 服务端返回 -1 表示校验失败：保持编辑模式让用户继续改
                string result = "";
                try { result = Scripter.GetLastSPResult(); } catch (Exception) { }
                if (result != null && result.Trim() == "-1") return;

                // 保存成功：锁回只读（成功提示由服务端 ServerMessage 弹）
                SetReadOnly();
            }
            catch (Exception ex)
            {
                Message("保存失败：" + ex.Message, true);
            }
        }

        private string BuildJson(string gridName, bool early, out int badRow)
        {
            badRow = 0;

            Control grid = FindGrid(gridName);
            if (grid == null) return "[]";

            DataTable table = BoundTable(grid);
            if (table == null) return "[]";

            StringBuilder sb = new StringBuilder();
            sb.Append("[");

            bool first = true;
            for (int i = 0; i < table.Rows.Count; i++)
            {
                DataRow r = table.Rows[i];
                if (r.RowState == DataRowState.Deleted) continue;

                string d = Cell(r, early ? "ShiftDate" : "DutyDate");
                string no = Cell(r, "EmployeeNo");
                string name = Cell(r, "EmployeeName");
                string remark = Cell(r, "Remark");
                string shift = Cell(r, "ShiftName");

                if (d.Length == 0 && no.Length == 0 && name.Length == 0 && remark.Length == 0) continue;

                if (d.Length == 0)
                {
                    badRow = i + 1;
                    return "[]";
                }

                if (!first) sb.Append(",");
                first = false;

                sb.Append("{\"d\":\"").Append(Esc(d)).Append("\",");
                if (early) sb.Append("\"s\":\"").Append(Esc(shift)).Append("\",");
                sb.Append("\"n\":\"").Append(Esc(no)).Append("\",");
                sb.Append("\"m\":\"").Append(Esc(name)).Append("\",");
                sb.Append("\"k\":\"").Append(Esc(remark)).Append("\"}");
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

        // ============================================================
        // 通用
        // ============================================================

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

        private void Message(string text, bool warning)
        {
            try { Scripter.ShowMessage(text, warning); }
            catch (Exception) { }
        }

        private static string DateColumnOf(string gridName)
        {
            return (gridName == G2) ? "ShiftDate" : "DutyDate";
        }

        private static string GridNameOf(Control grid)
        {
            try
            {
                if (grid != null && string.Equals(grid.Name, G2, StringComparison.OrdinalIgnoreCase)) return G2;
            }
            catch (Exception)
            {
            }
            return G1;
        }

        private static string GridLabel(string gridName)
        {
            return (gridName == G2) ? "每月早班" : "周六值班";
        }

        // ============================================================
        // 找网格控件
        // ============================================================

        private Control FindGrid(string gridName)
        {
            try
            {
                Panel panel = Scripter.MESTxnPanel;
                if (panel == null) return null;

                foreach (Control c in panel.Controls)
                {
                    if (c != null && c.Name == gridName) return c;
                }

                foreach (Control c in panel.Controls)
                {
                    Control hit = FindDeep(c, gridName);
                    if (hit != null) return hit;
                }

                List<Control> grids = new List<Control>();
                CollectGrids(panel, grids);
                if (grids.Count == 0) return null;

                // 不能写匿名委托或 lambda：捕获变量的匿名方法会生成额外嵌套类，
                // 而 ScriptExecute 取的是编译结果的最后一个类型，会实例化成闭包类导致脚本不执行
                Control top = null;
                foreach (Control c in grids)
                {
                    if (top == null || c.Top < top.Top || (c.Top == top.Top && c.Left < top.Left)) top = c;
                }

                if (gridName == G1) return top;

                Control second = null;
                foreach (Control c in grids)
                {
                    if (c == top) continue;
                    if (second == null || c.Top < second.Top || (c.Top == second.Top && c.Left < second.Left)) second = c;
                }
                return second != null ? second : top;
            }
            catch (Exception)
            {
                return null;
            }
        }

        private static Control FindDeep(Control parent, string name)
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

        private static void CollectGrids(Control parent, List<Control> list)
        {
            if (parent == null) return;
            try
            {
                foreach (Control c in parent.Controls)
                {
                    if (c == null) continue;
                    if (IsGridType(c)) list.Add(c);
                    if (c.HasChildren) CollectGrids(c, list);
                }
            }
            catch (Exception)
            {
            }
        }

        private static bool IsGridType(Control c)
        {
            try
            {
                Type t = c.GetType();
                while (t != null)
                {
                    if (t.Name == "UltraGrid") return true;
                    t = t.BaseType;
                }
            }
            catch (Exception)
            {
            }
            return false;
        }

        // ============================================================
        // 反射工具
        // ============================================================

        private static Type FindType(string fullName)
        {
            try
            {
                Assembly[] asms = AppDomain.CurrentDomain.GetAssemblies();
                for (int i = 0; i < asms.Length; i++)
                {
                    Type t = asms[i].GetType(fullName, false);
                    if (t != null) return t;
                }
                return Type.GetType(fullName);
            }
            catch (Exception)
            {
                return null;
            }
        }

        private static object GetProp(object o, string name)
        {
            if (o == null) return null;
            try
            {
                PropertyInfo pi = o.GetType().GetProperty(name);
                return pi == null ? null : pi.GetValue(o, null);
            }
            catch (Exception)
            {
                return null;
            }
        }

        private static void SetProp(object o, string name, object value)
        {
            if (o == null) return;
            try
            {
                PropertyInfo pi = o.GetType().GetProperty(name);
                if (pi != null) pi.SetValue(o, value, null);
            }
            catch (Exception)
            {
            }
        }

        private static object GetPropStatic(object o, string name)
        {
            return GetProp(o, name);
        }

        private static void SetEnumProp(object target, string prop, string value)
        {
            if (target == null) return;
            try
            {
                PropertyInfo pi = target.GetType().GetProperty(prop);
                if (pi == null || !pi.PropertyType.IsEnum) return;
                pi.SetValue(target, Enum.Parse(pi.PropertyType, value), null);
            }
            catch (Exception)
            {
            }
        }

        private static object GetBand(object layout)
        {
            if (layout == null) return null;
            object bands = GetProp(layout, "Bands");
            if (bands == null) return null;

            try
            {
                PropertyInfo item = bands.GetType().GetProperty("Item", new Type[] { typeof(int) });
                return item == null ? null : item.GetValue(bands, new object[] { 0 });
            }
            catch (Exception)
            {
                return null;
            }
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