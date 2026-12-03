"""按 Excel「组件规格描述」给品号匹配工具类别组，输出待挂载清单（先不写库）。

规则按优先级匹配，命中不了的一律标 REVIEW 交人工判定。

用法：
    .venv/Scripts/python.exe -I tasks/jiban-mes-prod/dev/tooling-auto-replenish/tools/assign_tool_groups.py
    （加 --apply 才写库，写库前会先备份这批品号的现值）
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
XLSX = ROOT / "tasks/jiban-mes-prod/dev/tooling-auto-replenish/DIP-2车间生产计划表2026-11-09.xlsx"
OUT_DIR = Path(__file__).resolve().parent

# 组名 → ToolGroupId（正式库实测，2026-12-03）
GROUP_IDS = {
    "夹具1组": "TGUP000000RT",   # TV电源板（套模/高压工装/测试工装）
    "夹具2组": "TGUP000000RV",   # TV解码分体板(套模/测试工装/手压工装)
    "夹具3组": "TGUP000000RX",   # TV解码纯贴板（测试工装/手压工装）
    "夹具4组": "TGUP000000RY",   # TV解码一体板（套模/高压/测试/手压）
    "夹具5组": "TGUP000000RZ",   # TV按键板（套模/手压）
    "夹具6组": "TGUP000000S1",   # TV按键纯贴片（手压）  ← 组内 0 行，空组
    "夹具7组": "TGUP000000S3",   # AV机型(套模/测试工装)
    "夹具8组": "TGUP000000S5",   # AV机型(分板/测试工装)
    "夹具9组": "TGUP000000S6",   # AV机型(套模/分板/测试工装)
    "夹具10组": "TGUP000000S7",  # AV机型(测试工装)
    "夹具11组": "TGUP000000S8",  # AV机型(套模/WIFI测试工装)
    "夹具12组": "TGUP000000S9",  # AV机型(分板/WIFI测试工装)
    "夹具13组": "TGUP000000SA",  # AV机型(分板/套模/WIFI测试工装)
    "夹具14组": "TGUP000000SB",  # AV机型(WIFI测试工装)
}

# (关键词正则, 规则名, 组名) —— 顺序即优先级，先命中先算
# 说明：R5/R6 的『主板组件B/C/D』『解码板组件』是按 Excel 描述里的类别字母归的，
#       字母与板型（分体/一体）的对应关系**待工艺确认**，挂库前请复核 CSV。
RULES = [
    (r"电源|发送板", "R1 电源/发送板类", "夹具1组"),
    (r"纯贴片", "R2 含『纯贴片』", "夹具6组"),
    (r"纯贴板", "R3 含『纯贴板』", "夹具3组"),
    (r"按键", "R4 含『按键』", "夹具5组"),
    (r"一体", "R5 含『一体』（解码一体板）", "夹具4组"),
    (r"分体|主板组件[B-F]|解码板组件|monitor主板组件[B-F]", "R6 解码板类", "夹具2组"),
    (r"^AV|AV机型|\bAV\b", "R7 AV 机型", "夹具9组"),
]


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


def read_rows(xlsx: Path):
    z = zipfile.ZipFile(xlsx)
    sst = load_sst(z)
    out: dict[str, dict[str, str]] = {}
    with z.open("xl/worksheets/sheet1.xml") as f:
        for ev, el in ET.iterparse(f, events=("end",)):
            if el.tag != NS + "row":
                continue
            rn = int(el.get("r"))
            if rn >= 6:
                vals: dict[int, str] = {}
                for c in el.findall(NS + "c"):
                    v = cellval(c, sst).strip()
                    if v:
                        vals[colof(c.get("r"))] = v
                prd = vals.get(5, "")
                if prd and prd not in out:
                    out[prd] = {
                        "PrdName": prd,
                        "Spec": vals.get(4, ""),
                        "Model": vals.get(10, ""),
                        "Line": vals.get(6, ""),
                    }
            el.clear()
    return out


def classify(spec: str) -> tuple[str, str]:
    for pat, rule, grp in RULES:
        if re.search(pat, spec, re.IGNORECASE):
            return rule, grp
    return "未匹配", ""


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--apply", action="store_true", help="真的写库（默认只出清单）")
    ap.add_argument("--env", default="jiban-mes-prod")
    ap.add_argument("--out-dir", default=str(OUT_DIR))
    args = ap.parse_args()

    rows = read_rows(XLSX)
    print(f"Excel 品号（去重）: {len(rows)}")

    result = []
    for prd, info in rows.items():
        rule, grp = classify(info["Spec"])
        result.append({
            "PrdName": prd,
            "Spec": info["Spec"],
            "Model": info["Model"],
            "Line": info["Line"],
            "Rule": rule,
            "GroupName": grp,
            "ToolGroupId": GROUP_IDS.get(grp, ""),
            "Action": "SET" if grp else "REVIEW",
        })

    out_dir = Path(args.out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    csv_path = out_dir / "tool-group-assignment.csv"
    with csv_path.open("w", encoding="utf-8-sig", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=list(result[0].keys()))
        w.writeheader()
        w.writerows(result)

    dist = Counter(r["GroupName"] or "(未匹配)" for r in result)
    print("\n按规则分到的组合:")
    for name, cnt in dist.most_common():
        print(f"  {name}: {cnt}")

    review = [r for r in result if r["Action"] == "REVIEW"]
    print(f"\n需人工判定: {len(review)}")
    for r in review[:15]:
        print(f"  {r['PrdName']} | {r['Spec'][:70]}")
    print(f"\n清单 CSV: {csv_path}")

    if not args.apply:
        print("\n(--apply 未加，本次没有写库)")
        return 0

    # ---- 写库：先备份现值，再 UPDATE ----
    import pymssql
    from secret_env import load_env
    cfg = load_env(args.env)
    host = cfg.get("DB_HOST")
    db = cfg.get("DB_NAME") or cfg.get("DB") or "OrBitXIZC"
    user = cfg.get("DB_USER")
    pwd = cfg.get("DB_PASSWORD")
    port = cfg.get("DB_PORT")
    conn = (pymssql.connect(server=host, port=int(port), database=db, user=user, password=pwd, charset="UTF-8")
            if port else
            pymssql.connect(server=host, database=db, user=user, password=pwd, charset="UTF-8"))
    cur = conn.cursor()

    backup = out_dir / "product-toolgroupid-backup.csv"
    names = [r["PrdName"] for r in result]
    backup_rows = []
    for i in range(0, len(names), 200):
        chunk = names[i:i + 200]
        items = ",".join("N'" + n.replace("'", "''") + "'" for n in chunk)
        cur.execute(f"SELECT RTRIM(prdname), RTRIM(ISNULL(ToolGroupid,'')) FROM dbo.Product WITH(NOLOCK) WHERE prdname IN ({items})")
        backup_rows.extend(cur.fetchall())
    with backup.open("w", encoding="utf-8-sig", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(["PrdName", "OldToolGroupId"])
        w.writerows(backup_rows)
    print(f"\n备份现值: {backup} ({len(backup_rows)} 行)")

    # pymssql 的 autocommit 是只读属性；连接默认就是显式事务，靠 commit()/rollback() 控制
    updated = 0
    try:
        for r in result:
            if r["Action"] != "SET":
                continue
            cur.execute(
                "UPDATE dbo.Product SET ToolGroupid = %s WHERE prdname = %s AND ISNULL(ToolGroupid,'') <> %s",
                (r["ToolGroupId"], r["PrdName"], r["ToolGroupId"]))
            updated += cur.rowcount
        conn.commit()
    except Exception as e:
        conn.rollback()
        print(f"更新失败已回滚: {e}")
        return 1
    conn.close()
    print(f"已更新 {updated} 个品号的 ToolGroupid")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
