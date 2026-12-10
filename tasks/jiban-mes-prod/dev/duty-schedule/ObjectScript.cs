// =============================================
// 需求：值班/早班排班维护页（基板正式库 jiban-mes-prod）
// 静态事务对象：DutySchedule（插件命令 SDTY）
// 客户端脚本：月份切换加载两个网格、网格直接增删改后回传保存、触发推送
// 依赖：Infragistics.Win.UltraWinGrid（UltraGrid）
// =============================================

using System;
using System.Collections.Generic;
using System.Data;
using System.Text;
using System.Windows.Forms;
using Infragistics.Win.UltraWinGrid;

namespace ScriptProj
{
    public class OrBitClass
    {
        private const string GridSaturday = "SaturdayDutyGrid";
        private const string GridEarly = "EarlyShiftGrid";

        private bool _running = false;

        public OrBitClass()
        {
        }

        /// <summary>
        /// 页签选中：开放网格增删行 + 加载当月数据
        /// </summary>
        public void TabActive()
        {
            try
            {
                PrepareGrid(GridSaturday);
                PrepareGrid(GridEarly);
                Reload();
            }
            catch (Exception ex)
            {
                Scripter.ShowMessage("页面初始化失败：" + ex.Message, true);
            }
        }

        /// <summary>
        /// 按钮主入口：按名字分派
        /// </summary>
        public void ButtonClick(string ButtonName)
        {
            if (_running) return;

            try
            {
                _running = true;

                if (string.Equals(ButtonName, "SaveSchedule", StringComparison.OrdinalIgnoreCase))
                {
                    DoSave();
                }
                else if (string.Equals(ButtonName, "PushSchedule", StringComparison.OrdinalIgnoreCase))
                {
                    Scripter.RunMethod("PushSchedule");
                    Scripter.ShowMessage("已推送当月排班到企业微信群。", false);
                }
                else if (string.Equals(ButtonName, "LoadSaturdayDuty", StringComparison.OrdinalIgnoreCase))
                {
                    Scripter.RunMethod("LoadSaturdayDuty");
                    Scripter.RunMethod("LoadEarlyShift");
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

        /// <summary>
        /// 月份回车：重新加载两个网格
        /// </summary>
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

        // ============================================================
        // 内部实现
        // ============================================================

        private void Reload()
        {
            Scripter.RunMethod("LoadSaturdayDuty");
            Scripter.RunMethod("LoadEarlyShift");
            PrepareGrid(GridSaturday);
            PrepareGrid(GridEarly);
        }

        /// <summary>
        /// 网格允许新增行 / 删除行 / 编辑单元格
        /// </summary>
        private void PrepareGrid(string gridName)
        {
            UltraGrid grid = FindGrid(gridName);
            if (grid == null) return;

            try
            {
                grid.AllowAddRows = true;
                grid.AllowDeleteRows = true;
                grid.DataSource = EnsureEditable(grid.DataSource);
            }
            catch (Exception)
            {
                // 控件不支持时忽略，不影响其余功能
            }
        }

        /// <summary>
        /// 取网格控件：优先按参数名找，找不到就退到第一个 UltraGrid
        /// </summary>
        private UltraGrid FindGrid(string gridName)
        {
            try
            {
                Control c = Scripter.MESTxnPanel.Controls[gridName];
                UltraGrid g = c as UltraGrid;
                if (g != null) return g;
            }
            catch (Exception)
            {
            }

            try
            {
                foreach (Control c in Scripter.MESTxnPanel.Controls)
                {
                    UltraGrid g = c as UltraGrid;
                    if (g != null) return g;
                }
            }
            catch (Exception)
            {
            }

            return null;
        }

        /// <summary>
        /// 网格数据源换成可写的 DataTable，才能新增行
        /// </summary>
        private object EnsureEditable(object source)
        {
            DataTable table = null;

            DataSet ds = source as DataSet;
            if (ds != null && ds.Tables.Count > 0)
            {
                table = ds.Tables[0];
            }
            else
            {
                table = source as DataTable;
            }

            if (table == null) return source;

            // 已经可写就直接用
            try
            {
                table.BeginLoadData();
                table.EndLoadData();
                return table;
            }
            catch (Exception)
            {
                return source;
            }
        }

        /// <summary>
        /// 保存：读两个网格 → JSON → 交给服务端方法
        /// </summary>
        private void DoSave()
        {
            UltraGrid sat = FindGrid(GridSaturday);
            UltraGrid early = FindGrid(GridEarly);

            string satJson = BuildSaturdayJson(sat);
            string earlyJson = BuildEarlyJson(early);

            Scripter.SetParameterValue("SaturdayPayload", satJson);
            Scripter.SetParameterValue("EarlyPayload", earlyJson);

            Scripter.RunMethod("SaveSchedule");

            Reload();
            Scripter.ShowMessage("保存完成。", false);
        }

        /// <summary>
        /// 周六值班网格 → JSON：[{"d":"2026-12-05","n":"1003439","m":"卓镇宇","k":"备注"}]
        /// </summary>
        private string BuildSaturdayJson(UltraGrid grid)
        {
            StringBuilder sb = new StringBuilder();
            sb.Append("[");

            bool first = true;
            foreach (UltraGridRow row in SafeRows(grid))
            {
                if (IsDeleted(row)) continue;

                string date = Cell(row, "DutyDate");
                string no = Cell(row, "EmployeeNo");
                string name = Cell(row, "EmployeeName");
                string remark = Cell(row, "Remark");

                // 新增的空行直接跳过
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

        /// <summary>
        /// 早班网格 → JSON：[{"d":"2026-12-01","s":"早班","n":"1003439","m":"卓镇宇","k":"备注"}]
        /// </summary>
        private string BuildEarlyJson(UltraGrid grid)
        {
            StringBuilder sb = new StringBuilder();
            sb.Append("[");

            bool first = true;
            foreach (UltraGridRow row in SafeRows(grid))
            {
                if (IsDeleted(row)) continue;

                string date = Cell(row, "ShiftDate");
                string shift = Cell(row, "ShiftName");
                string no = Cell(row, "EmployeeNo");
                string name = Cell(row, "EmployeeName");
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

        private List<UltraGridRow> SafeRows(UltraGrid grid)
        {
            List<UltraGridRow> rows = new List<UltraGridRow>();
            if (grid == null) return rows;

            try
            {
                foreach (UltraGridRow row in grid.Rows)
                {
                    if (row != null) rows.Add(row);
                }
            }
            catch (Exception)
            {
            }

            return rows;
        }

        /// <summary>
        /// 被用户删掉的行不提交（服务端按「网格里没有的行 = 作废」处理）
        /// </summary>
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
                if (v == null) return "";
                return Convert.ToString(v).Trim();
            }
            catch (Exception)
            {
                return "";
            }
        }

        /// <summary>
        /// JSON 字符串转义
        /// </summary>
        private static string Esc(string s)
        {
            if (s == null) return "";
            return s.Replace("\\", "\\\\").Replace("\"", "\\\"").Replace("\r", " ").Replace("\n", " ");
        }
    }
}
