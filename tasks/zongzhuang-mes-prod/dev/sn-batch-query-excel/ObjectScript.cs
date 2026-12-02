/* ============================================================
 * 需求3：SN 批量查询 MES 并回填 Excel —— 客户端脚本
 * 对象：SnBatchQuery（静态事务对象，PC 端）
 * 放到 MESTxnObject.ObjectScript（namespace ScriptProj / class OrBitClass）
 *
 * 三个按钮：
 *   SelectExcel  选 Excel → 读 SN 列 → 写参数 SnList / ExcelPath / SnColIndex → 触发 RunQuery
 *   RunQuery     走服务端过程 SnBatchQueryDoMethod，结果刷到网格 SnBatchResultList
 *   ExportExcel  按网格结果回填原 Excel 右侧新增列，另存 xxx_回填.xlsx（不覆盖原文件）
 *
 * 依赖程序集：Microsoft.Office.Interop.Excel.dll
 * ⚠️ 服务端没有脚本编译校验，本文件需客户端登入后编译；如客户端 API 名不同，
 *    以现场 OrBitScript.OrBitAPI 实际签名为准（README 已列核对点）。
 * ============================================================ */
using System;
using System.Collections.Generic;
using System.Data;
using System.Data.OleDb;
using System.Drawing;
using System.IO;
using System.Text;
using System.Windows.Forms;
using Microsoft.Office.Interop.Excel;

namespace ScriptProj
{
    public class OrBitClass
    {
        /// <summary>
        /// MES事务插件接口全局对象
        /// </summary>
        public OrBitScript.OrBitAPI Scripter = new OrBitScript.OrBitAPI();

        private Infragistics.Win.UltraWinGrid.UltraGrid grid = null;

        /* SN 列名候选（按需求表头写法兼容） */
        private static readonly string[] SnHeaderCandidates =
            new string[] { "SN", "sn", "Sn", "条码", "序列号", "SerialNo", "解码板SN", "主板SN", "整机SN" };

        /* 结果网格列名（与服务端结果集一致，全英文） */
        private const string ColSn = "SnBatchSN";
        private const string ColOrderNo = "SnBatchOrderNo";
        private const string ColOrderQty = "SnBatchOrderQty";
        private const string ColLine = "SnBatchLine";
        private const string ColTime = "SnBatchTime";
        private const string ColSite = "SnBatchSite";
        private const string ColStatus = "SnBatchStatus";

        public void ScriptLoad()
        {
            try
            {
                grid = (Infragistics.Win.UltraWinGrid.UltraGrid)Scripter.MESTxnPanel.Controls["SnBatchResultList"];
            }
            catch
            {
                grid = null;
            }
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
                    SelectExcel();
                }
                else if (ButtonName == "SnBatchExportExcel")
                {
                    SnBatchExportExcel();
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
            OpenFileDialog dlg = new OpenFileDialog();
            dlg.Filter = "文档(*.xls;*.xlsx)|*.xls;*.xlsx|所有文件(*.*)|*.*";
            dlg.RestoreDirectory = true;

            if (dlg.ShowDialog() != DialogResult.OK)
                return;
            if (String.IsNullOrEmpty(dlg.FileName))
                return;

            DataSet ds = ReadExcelData(dlg.FileName, null);
            if (ds == null || ds.Tables.Count == 0 || ds.Tables[0].Rows.Count < 1)
            {
                MessageBox.Show("Excel 里没有读到数据！", Scripter.PlugInCommand);
                return;
            }

            DataTable dt = ds.Tables[0];

            /* 找 SN 列：表头精确匹配优先，其次第一列 */
            int snCol = -1;
            for (int c = 0; c < dt.Columns.Count && snCol < 0; c++)
            {
                string head = Convert.ToString(dt.Columns[c].ColumnName).Trim();
                for (int k = 0; k < SnHeaderCandidates.Length; k++)
                {
                    if (String.Compare(head, SnHeaderCandidates[k], StringComparison.OrdinalIgnoreCase) == 0)
                    {
                        snCol = c;
                        break;
                    }
                }
            }
            if (snCol < 0)
            {
                MessageBox.Show("Excel 里没有找到 SN 列（表头可用：SN / 条码 / 序列号）！", Scripter.PlugInCommand);
                return;
            }

            /* 拼 SN 清单（去重、去空） */
            List<string> snList = new List<string>();
            Dictionary<string, bool> seen = new Dictionary<string, bool>();
            for (int r = 0; r < dt.Rows.Count; r++)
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

            StringBuilder sb = new StringBuilder();
            for (int i = 0; i < snList.Count; i++)
            {
                if (i > 0)
                    sb.Append("\r\n");
                sb.Append(snList[i]);
            }

            /* 写页面参数 */
            Scripter.SetParameterValue("SnBatchExcelPath", dlg.FileName);
            Scripter.SetParameterValue("SnBatchSnList", sb.ToString());
            Scripter.SetParameterValue("SnBatchColIndex", snCol.ToString());
            Scripter.SetParameterValue("SnRowCount", dt.Rows.Count.ToString());

            Scripter.ShowMessage("已读取 " + snList.Count + " 个 SN，开始查询……", false);

            /* 触发服务端查询（方法 RunQuery，结果刷到网格 SnBatchResultList） */
            Scripter.RunMethod("SnBatchRunQuery");
        }

        /* ============================================================
         * 导出回填：把网格结果写回原 Excel 右侧新增列，另存不覆盖
         * ============================================================ */
        private void SnBatchExportExcel()
        {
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

            /* 网格结果 → 字典（SN → 一行） */
            Dictionary<string, string[]> map = new Dictionary<string, string[]>();
            for (int i = 0; i < grid.Rows.Count; i++)
            {
                string sn = GetCellText(i, ColSn);
                if (String.IsNullOrEmpty(sn))
                    continue;
                map[sn] = new string[]
                {
                    GetCellText(i, ColOrderNo),
                    GetCellText(i, ColOrderQty),
                    GetCellText(i, ColLine),
                    GetCellText(i, ColTime),
                    GetCellText(i, ColSite),
                    GetCellText(i, ColStatus)
                };
            }

            /* SN 列在原文件里的列号（0 基）+ 表头所在行 */
            int snColIndex = 0;
            int.TryParse(Scripter.GetParameterValue("SnBatchColIndex"), out snColIndex);

            Application excel = null;
            Workbook book = null;
            Worksheet sheet = null;
            try
            {
                excel = new Application();
                excel.Visible = false;
                excel.DisplayAlerts = false;

                book = excel.Workbooks.Open(fileUrl, Missing.Value, Missing.Value, Missing.Value,
                                           Missing.Value, Missing.Value, Missing.Value, Missing.Value,
                                           Missing.Value, Missing.Value, Missing.Value, Missing.Value,
                                           Missing.Value, Missing.Value, Missing.Value);
                sheet = book.Worksheets[1];

                /* 定位 SN 列：从第一行开始找到表头行与列 */
                int headerRow = 1;
                int snCol = -1;
                for (int r = 1; r <= 10 && snCol < 0; r++)
                {
                    for (int c = 1; c <= sheet.UsedRange.Columns.Count; c++)
                    {
                        string head = Convert.ToString(sheet.Cells[r, c].Text).Trim();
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

                int lastRow = sheet.UsedRange.Rows.Count + headerRow - 1;
                int lastCol = sheet.UsedRange.Columns.Count;

                /* 右侧追加 6 列，写表头 */
                string[] headers = new string[] { "订单号", "订单数量", "生产线体", "生产时间", "站点", "状态" };
                for (int i = 0; i < headers.Length; i++)
                {
                    sheet.Cells[headerRow, lastCol + 1 + i].Value2 = headers[i];
                }

                /* 按 SN 回填 */
                int hit = 0;
                for (int r = headerRow + 1; r <= lastRow; r++)
                {
                    string sn = Convert.ToString(sheet.Cells[r, snCol].Text).Trim();
                    if (sn == "")
                        continue;
                    string[] row;
                    if (map.TryGetValue(sn, out row))
                    {
                        for (int i = 0; i < row.Length; i++)
                        {
                            sheet.Cells[r, lastCol + 1 + i].Value2 = row[i];
                        }
                        hit++;
                    }
                    else
                    {
                        sheet.Cells[r, lastCol + 1 + 5].Value2 = "未查到";
                    }
                }

                /* 另存为 xxx_回填.xlsx，不覆盖原文件 */
                string outPath = Path.Combine(Path.GetDirectoryName(fileUrl),
                                              Path.GetFileNameWithoutExtension(fileUrl) + "_回填.xlsx");
                book.SaveAs(outPath, 51);   /* 51 = xlOpenXMLWorkbook */

                Scripter.ShowMessage("已导出 " + outPath + "，命中 " + hit + " 条。", false);
            }
            catch (Exception ex)
            {
                MessageBox.Show(ex.Message, Scripter.PlugInCommand);
            }
            finally
            {
                if (book != null)
                {
                    book.Close(false, Missing.Value, Missing.Value);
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

        /* ---------- 网格取单元格文本 ---------- */
        private string GetCellText(int rowIndex, string columnKey)
        {
            try
            {
                Infragistics.Win.UltraWinGrid.UltraGridRow row = grid.Rows[rowIndex];
                foreach (Infragistics.Win.UltraWinGrid.UltraGridColumn col in grid.Columns)
                {
                    if (String.Compare(col.Key, columnKey, StringComparison.OrdinalIgnoreCase) == 0
                        || String.Compare(Convert.ToString(col.Caption.Text), columnKey, StringComparison.OrdinalIgnoreCase) == 0)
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
        private DataSet ReadExcelData(string fileUrl, string sheetName)
        {
            DataSet ds = new DataSet();

            try
            {
                string ext = Path.GetExtension(fileUrl).ToLower();
                string connStr;
                if (ext == ".xls")
                {
                    connStr = "Provider=Microsoft.Jet.OLEDB.4.0;Data Source= " + fileUrl
                              + ";Extended Properties='Excel 8.0;HDR=YES;IMEX=1'";
                }
                else
                {
                    connStr = "Provider=Microsoft.Ace.OLEDB.12.0;Data Source= " + fileUrl
                              + ";Extended Properties='Excel 8.0;HDR=YES;IMEX=1'";
                }

                OleDbConnection connection = new OleDbConnection(connStr);
                connection.Open();

                System.Data.DataTable schema = connection.GetOleDbSchemaTable(OleDbSchemaGuid.Tables, null);
                string useSheet = sheetName;
                if (String.IsNullOrEmpty(useSheet) && schema != null && schema.Rows.Count > 0)
                {
                    useSheet = Convert.ToString(schema.Rows[0][schema.Columns["TABLE_NAME"].Ordinal]);
                }
                if (!String.IsNullOrEmpty(useSheet))
                {
                    useSheet = useSheet.Replace("'", "''");
                }

                OleDbDataAdapter adapter = new OleDbDataAdapter("SELECT * FROM [" + useSheet + "]", connection);
                adapter.Fill(ds, "DataSet");
                connection.Close();
            }
            catch (Exception ex)
            {
                MessageBox.Show(ex.Message, Scripter.PlugInCommand);
            }

            return ds;
        }
    }
}
