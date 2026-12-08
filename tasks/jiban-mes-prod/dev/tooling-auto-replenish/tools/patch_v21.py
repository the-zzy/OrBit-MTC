"""给 ObjectScript.v2.cs 打 v2.1 补丁：修 sheet 选择 + 无年份日期识别。

用法：
    .venv/Scripts/python.exe -I -X utf8 tasks/jiban-mes-prod/dev/tooling-auto-replenish/tools/patch_v21.py
"""
from __future__ import annotations

from pathlib import Path

P = Path(__file__).resolve().parents[1] / "ObjectScript.v2.cs"

t = P.read_text(encoding="utf-8")


def rep(old: str, new: str) -> None:
    global t
    assert old in t, old[:70]
    t = t.replace(old, new, 1)


# P1 sheet 名列表：跳过命名区域，保留整表名（带 $）
rep(
    """                    for (int i = 0; i < sheets.Rows.Count; i++)
                    {
                        string nm = Convert.ToString(sheets.Rows[i]["TABLE_NAME"]);
                        if (nm == null || nm.EndsWith("$"))
                            continue;
                        if (!names.Contains(nm))
                            names.Add(nm);
                    }""",
    """                    for (int i = 0; i < sheets.Rows.Count; i++)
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
                    }""",
)

# P2 PickSheet：整表名优先
rep(
    """            string first = null;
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
            return first;""",
    """            string first = null;
            string whole = null;
            for (int i = 0; i < sheets.Rows.Count; i++)
            {
                string nm = Convert.ToString(sheets.Rows[i]["TABLE_NAME"]);
                if (nm == null || nm.Contains("_xlnm#"))
                    continue;
                if (nm == sheetName)
                    return nm;
                if (nm == sheetName + "$")
                    whole = nm;              // ACE 的整表名：正表$
                if (first == null && nm.EndsWith("$"))
                    first = nm;              // 兜底：第一个整表
            }
            if (whole != null)
                return whole;
            return first;""",
)

# P3 基准日期字段
rep(
    """        // 导入批次号 = Excel 制表日期（同一批次重复导入幂等覆盖）
        private static string _batchNo = "";""",
    """        // 导入批次号 = Excel 制表日期（同一批次重复导入幂等覆盖）
        private static string _batchNo = "";
        // 制表日期（基准日）：日期行里若是「11/9」这种无年份日期，用它补年份
        private static string _baseDate = "";""",
)

# P4 SelectFile 顺序：先取制表日期（基准日），再找日期行
rep(
    """            // 2) 日期行：日期值最多的一行（序列号 / 真日期 都算）→ 日期列
            int dateRow = FindDateRow(sheet, headerRow, colPrd);""",
    """            // 2) 先取制表日期（既是批次号，也是给无年份日期补年份的基准）
            _batchNo = ReadBatchNo(sheet, headerRow);

            // 3) 日期行：日期值最多的一行（序列号 / 真日期 / 11/9 这种月日 都算）→ 日期列
            int dateRow = FindDateRow(sheet, headerRow, colPrd);""",
)

rep(
    """            // 3) 批次号：制表日期那一格
            _batchNo = ReadBatchNo(sheet, dateRow);

""",
    "",
)

# P5 CountDateCells：月日也算
rep(
    """                string ds;
                if (TryDateValue(GetCell(sheet, row, c), out ds))
                    cnt++;""",
    """                object v = GetCell(sheet, row, c);
                string ds;
                int mm, dd;
                if (TryDateValue(v, out ds) || TryMonthDay(v, out mm, out dd))
                    cnt++;""",
)

# P6 BuildDateCols：月日补年份
rep(
    """            for (int c = 1; c <= sheet.Columns.Count; c++)
            {
                string ds;
                if (TryDateValue(GetCell(sheet, dateRow, c), out ds))
                    all[c] = ds;
            }""",
    """            for (int c = 1; c <= sheet.Columns.Count; c++)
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
            }""",
)

# P7 ReadBatchNo：设置基准日
rep(
    """        private static string ReadBatchNo(DataTable sheet, int dateRow)
        {
            for (int r = dateRow - 1; r >= 1; r--)""",
    """        private static string ReadBatchNo(DataTable sheet, int dateRow)
        {
            _baseDate = "";
            for (int r = dateRow - 1; r >= 1; r--)""",
)

rep(
    """                        if (m.Success)
                        {
                            return m.Groups[1].Value + "-" +
                                   m.Groups[2].Value.PadLeft(2, ZERO) + "-" +
                                   m.Groups[3].Value.PadLeft(2, ZERO);
                        }""",
    """                        if (m.Success)
                        {
                            string bd = m.Groups[1].Value + "-" +
                                        m.Groups[2].Value.PadLeft(2, ZERO) + "-" +
                                        m.Groups[3].Value.PadLeft(2, ZERO);
                            _baseDate = bd;
                            return bd;
                        }""",
)

# P8 新增 TryMonthDay / WithYear
rep(
    """        // 一个单元格是不是日期：DateTime / 序列号(36526~73415) / 日期文字""",
    """        // 一个单元格是不是「月/日」（无年份），例如 ACE 把日期格式单元格读成字符串 11/9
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
            string[] parts = s.Split(new char[] { (char)47, (char)45 });   // '/' 与 '-'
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
            DateTime base1;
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

        // 一个单元格是不是日期：DateTime / 序列号(36526~73415) / 日期文字""",
)

# P9 版本注释
rep(
    "// 需求5：套模、工装数量自动补充及申请 —— 客户端脚本 v2",
    "// 需求5：套模、工装数量自动补充及申请 —— 客户端脚本 v2.1",
)

P.write_text(t, encoding="utf-8")
bad = [(i + 1, l) for i, l in enumerate(t.splitlines()) if "'" in l or "/*" in l]
print("补丁完成；剩余单引号/块注释行:", bad)
print("字符数:", len(t))
