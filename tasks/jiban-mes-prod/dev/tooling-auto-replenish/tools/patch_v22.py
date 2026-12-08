"""v2.2 补丁：日期行判定收紧 + sheet 选择优先目标 sheet。

本地实测（ACE 12.0 + 正表）：
  - 正表$      → 表头 r5、日期行 r3、日期列 40 个（2026-11-09 ~ 2026-12-18）✓
  - 已完工$    → 表头 r1，数据行里混着「11/12」这种日期，会被误判成日期行 ✗
  → 所以：日期行只在表头行上方找；表头下方只认紧邻的 1~2 行且要 ≥5 个连续日期；
    sheet 选择优先 SHEET_NAME 对应的整表名（正表$）。

用法：
    .venv/Scripts/python.exe -I -X utf8 tasks/jiban-mes-prod/dev/tooling-auto-replenish/tools/patch_v22.py
"""
from __future__ import annotations

from pathlib import Path

P = Path(__file__).resolve().parents[1] / "ObjectScript.v2.cs"
t = P.read_text(encoding="utf-8")


def rep(old: str, new: str) -> None:
    global t
    assert old in t, old[:70]
    t = t.replace(old, new, 1)


# P-A FindDateRow：只在表头行上方找；下方兜底收紧
rep(
    """            int limit = headerRow - 1;
            if (limit < 1) limit = sheet.Rows.Count < 30 ? sheet.Rows.Count : 30;
            if (limit > 30) limit = 30;
            for (int r = 1; r <= limit; r++)
            {
                int cnt = CountDateCells(sheet, r);
                if (cnt > bestCnt) { bestCnt = cnt; best = r; }
            }
            if (bestCnt >= 3)
                return best;

            // 兜底：表头行下面几行里，品号列为空的那几行（有的模板把日期行放表头下面）
            for (int r = headerRow + 1; r <= headerRow + 5 && r <= sheet.Rows.Count; r++)
            {
                if (colPrd > 0 && GetText(sheet, r, colPrd) != "")
                    continue;
                int cnt = CountDateCells(sheet, r);
                if (cnt >= 3)
                    return r;
            }
            return -1;""",
    """            // 只在表头行上方找日期行（PMC 模板的日期行在表头之上）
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
            return -1;""",
)

# P-B ReadBestSheet：优先目标 sheet（正表 / 正表$）
rep(
    """        private DataTable ReadBestSheet(string fileUrl, string sheetName)
        {
            List<string> names = ListSheetNames(fileUrl);
            DataTable fallback = null;
            for (int i = 0; i < names.Count; i++)
            {
                DataTable dt = null;
                try
                {
                    dt = ReadSheetByName(fileUrl, names[i]);
                }
                catch
                {
                    dt = null;
                }
                if (dt == null || dt.Rows.Count == 0)
                    continue;
                if (fallback == null)
                    fallback = dt;
                int headerRow = FindHeaderRow(dt);
                if (headerRow <= 0)
                    continue;
                int colPrd = FindHeaderCol(dt, headerRow, HEAD_PRD);
                if (FindDateRow(dt, headerRow, colPrd) > 0)
                    return dt;
            }
            return fallback;
        }""",
    """        private DataTable ReadBestSheet(string fileUrl, string sheetName)
        {
            List<string> names = ListSheetNames(fileUrl);
            DataTable fallback = null;
            // 第一轮只看目标 sheet（正表 / 正表$），第二轮再看其它 sheet
            for (int pass = 0; pass < 2; pass++)
            {
                for (int i = 0; i < names.Count; i++)
                {
                    bool isTarget = IsTargetSheet(names[i], sheetName);
                    if (pass == 0 && !isTarget)
                        continue;
                    DataTable dt = null;
                    try
                    {
                        dt = ReadSheetByName(fileUrl, names[i]);
                    }
                    catch
                    {
                        dt = null;
                    }
                    if (dt == null || dt.Rows.Count == 0)
                        continue;
                    if (fallback == null)
                        fallback = dt;
                    int headerRow = FindHeaderRow(dt);
                    if (headerRow <= 0)
                        continue;
                    int colPrd = FindHeaderCol(dt, headerRow, HEAD_PRD);
                    if (FindDateRow(dt, headerRow, colPrd) > 0)
                        return dt;
                    // 目标 sheet 有表头行就先用它（宁可后面再报错，也不要换成别的 sheet）
                    if (isTarget)
                        return dt;
                }
            }
            return fallback;
        }

        // 目标 sheet 的整表名：ACE 返回带 $（正表$），也可能不带（正表）
        private static bool IsTargetSheet(string name, string sheetName)
        {
            if (name == null || sheetName == null)
                return false;
            return name == sheetName || name == sheetName + "$";
        }""",
)

P.write_text(t, encoding="utf-8")
bad = [(i + 1, l) for i, l in enumerate(t.splitlines()) if "'" in l or "/*" in l]
print("v2.2 补丁完成；剩余单引号/块注释行:", bad)
print("字符数:", len(t))
