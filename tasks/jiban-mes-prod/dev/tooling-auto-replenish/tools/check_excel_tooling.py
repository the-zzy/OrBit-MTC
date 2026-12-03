"""核对 PMC「DIP-2车间生产计划表」Excel 里的品号，在 MES 里有没有挂工具类别。

只读脚本：不写库。读 Excel 正表取品号 → 查 Product.ToolGroupid → 出汇总 + 明细 CSV。

用法：
    .venv/Scripts/python.exe -I tasks/jiban-mes-prod/dev/tooling-auto-replenish/tools/check_excel_tooling.py \
        --env jiban-mes-prod [--xlsx <路径>] [--out-dir <目录>]
"""
from __future__ import annotations

import argparse
import csv
import re
import sys
import zipfile
import xml.etree.ElementTree as ET
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
sys.path.insert(0, str(ROOT / "scripts"))

try:
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass

NS = "{http://schemas.openxmlformats.org/spreadsheetml/2006/main}"

DEFAULT_XLSX = ROOT / "tasks/jiban-mes-prod/dev/tooling-auto-replenish/DIP-2车间生产计划表2026-11-09.xlsx"


def colof(ref: str) -> int:
    m = re.match(r"([A-Z]+)", ref)
    n = 0
    for ch in m.group(1):
        n = n * 26 + ord(ch) - 64
    return n


def load_sst(z):
    try:
        root = ET.fromstring(z.read("xl/sharedStrings.xml"))
    except KeyError:
        return []
    return ["".join(t.text or "" for t in si.iter(NS + "t")) for si in root]


def cellval(c, sst):
    t = c.get("t")
    v = c.find(NS + "v")
    if t == "s" and v is not None:
        return sst[int(v.text)]
    if t == "inlineStr":
        isn = c.find(NS + "is")
        return "".join(x.text or "" for x in isn.iter(NS + "t")) if isn is not None else ""
    return v.text if v is not None else ""


def read_prdnames(xlsx: Path) -> list[str]:
    """正表：数据行从第 6 行起，E 列(5) 是品号。"""
    z = zipfile.ZipFile(xlsx)
    sst = load_sst(z)
    names: list[str] = []
    seen: set[str] = set()
    with z.open("xl/worksheets/sheet1.xml") as f:
        for ev, el in ET.iterparse(f, events=("end",)):
            if el.tag != NS + "row":
                continue
            rn = int(el.get("r"))
            if rn >= 6:
                for c in el.findall(NS + "c"):
                    if colof(c.get("r")) == 5:
                        v = cellval(c, sst).strip()
                        if v and v not in seen:
                            seen.add(v)
                            names.append(v)
                        break
            el.clear()
    return names


def connect(env_name: str):
    import pymssql
    from secret_env import load_env
    cfg = load_env(env_name)
    host = cfg.get("DB_HOST") or cfg.get("HOST")
    db = cfg.get("DB_NAME") or cfg.get("DB") or "OrBitXIZC"
    user = cfg.get("DB_USER") or cfg.get("USER")
    pwd = cfg.get("DB_PASSWORD") or cfg.get("PASSWORD")
    port = cfg.get("DB_PORT") or cfg.get("PORT")
    if not (host and db and user):
        raise SystemExit(f"{env_name} 凭据缺少 HOST/DB/USER")
    if port:
        return pymssql.connect(server=host, port=int(port), database=db, user=user,
                               password=pwd, charset="UTF-8")
    return pymssql.connect(server=host, database=db, user=user, password=pwd, charset="UTF-8")


SQL = """
SELECT RTRIM(p.prdname) AS PrdName,
       RTRIM(ISNULL(p.ToolGroupid, N'')) AS ToolGroupId,
       RTRIM(ISNULL(g.GroupName, N'')) AS GroupName,
       RTRIM(ISNULL(g.Tooltype, N'')) AS GroupToolTypes
FROM dbo.Product p WITH(NOLOCK)
LEFT JOIN dbo.ToolGroup g WITH(NOLOCK) ON g.ToolGroupId = p.ToolGroupid
WHERE p.prdname IN ({items})
"""


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--env", default="jiban-mes-prod")
    ap.add_argument("--xlsx", default=str(DEFAULT_XLSX))
    ap.add_argument("--out-dir", default=str(Path(__file__).resolve().parent))
    args = ap.parse_args()

    prdnames = read_prdnames(Path(args.xlsx))
    print(f"Excel 正上品号（去重）: {len(prdnames)}")

    conn = connect(args.env)
    cur = conn.cursor()

    found: dict[str, tuple[str, str, str]] = {}
    batch = 200
    for i in range(0, len(prdnames), batch):
        chunk = prdnames[i:i + batch]
        items = ",".join("N'" + n.replace("'", "''") + "'" for n in chunk)
        cur.execute(SQL.format(items=items))
        for prd, tg, gname, gtypes in cur.fetchall():
            found[prd] = (tg, gname, gtypes)

    # 组内明细（每组合含哪些工装类型、各需几套）
    cur.execute("""
        SELECT RTRIM(g.GroupName) AS GroupName,
               RTRIM(gi.ToolTypeid) AS ToolTypeId,
               RTRIM(ISNULL(uc.UserCodeName, N'')) AS ToolTypeName,
               gi.NeedQty
        FROM dbo.ToolGroupItem gi WITH(NOLOCK)
        INNER JOIN dbo.ToolGroup g WITH(NOLOCK) ON g.ToolGroupId = gi.ToolGroupId
        LEFT JOIN dbo.UserCode uc WITH(NOLOCK) ON uc.UserCodeId = gi.ToolTypeid
        ORDER BY g.GroupName, gi.ToolTypeid
    """)
    group_items = cur.fetchall()
    conn.close()

    out_dir = Path(args.out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)

    rows = []
    for prd in prdnames:
        tg, gname, gtypes = found.get(prd, ("", "", ""))
        rows.append({
            "PrdName": prd,
            "InProduct": "Y" if prd in found else "N",
            "ToolGroupId": tg,
            "GroupName": gname,
            "GroupToolTypes": gtypes,
            "HasTooling": "Y" if tg else "N",
        })

    csv_path = out_dir / "excel-prdname-tooling.csv"
    with csv_path.open("w", encoding="utf-8-sig", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=list(rows[0].keys()))
        w.writeheader()
        w.writerows(rows)

    hit = [r for r in rows if r["InProduct"] == "Y"]
    with_group = [r for r in hit if r["HasTooling"] == "Y"]
    no_group = [r for r in hit if r["HasTooling"] == "N"]
    not_in_product = [r for r in rows if r["InProduct"] == "N"]

    print(f"Excel 品号总数            : {len(rows)}")
    print(f"  命中 MES Product        : {len(hit)}")
    print(f"    其中已挂工具类别组    : {len(with_group)}")
    print(f"    其中未挂工具类别组    : {len(no_group)}")
    print(f"  Product 里查不到        : {len(not_in_product)}")

    dist = Counter(r["GroupName"] or "(未挂组)" for r in hit)
    print("组合分布:")
    for name, cnt in dist.most_common():
        print(f"  {name}: {cnt} 个品号")

    print(f"明细 CSV: {csv_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
