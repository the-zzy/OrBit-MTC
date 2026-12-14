"""Pull missing definitions from the jiban production catalog using SELECT only."""
import csv
import json
import re
import sys
from collections import defaultdict
from pathlib import Path

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here.parents[3]))
from server import app, procedure_store as store

source = "jiban-mes-prod"
plant = "jiban"
folder = store.procedures_folder(plant)
references = defaultdict(set)
with (here / "procedure-references.csv").open(encoding="utf-8-sig", newline="") as f:
    for row in csv.DictReader(f):
        name = row["procedure"]
        if re.fullmatch(r"[A-Za-z_][A-Za-z_0-9]*", name):
            references[name.casefold()].add(row["command"])
existing = {p.stem.casefold() for p in folder.glob("*.sql")}
wanted = sorted(references.keys() - existing)
found = {}
if wanted:
    with app.open_database(source) as conn:
        cursor = conn.cursor(as_dict=True)
        for start in range(0, len(wanted), 400):
            names = wanted[start:start + 400]
            marks = ", ".join(["%s"] * len(names))
            cursor.execute(
                "SELECT o.name, o.create_date, o.modify_date, m.definition "
                "FROM sys.procedures o LEFT JOIN sys.sql_modules m ON o.object_id=m.object_id "
                "WHERE o.schema_id=SCHEMA_ID('dbo') AND o.is_ms_shipped=0 "
                f"AND o.name COLLATE Latin1_General_100_CI_AS IN ({marks})",
                tuple(names),
            )
            for row in cursor.fetchall():
                found.setdefault(row["name"].casefold(), []).append(row)

report = {"source": source, "requested": len(wanted), "saved": [],
          "not_visible_in_dbo": [], "no_definition": [], "conflicts": []}
index = store.load_index(plant)
existing = {p.stem.casefold() for p in folder.glob("*.sql")}
indexed = {name.casefold() for name in index["procedures"]}
for key in wanted:
    rows = found.get(key, [])
    if not rows:
        report["not_visible_in_dbo"].append(key)
        continue
    if len(rows) != 1 or key in existing or key in indexed:
        report["conflicts"].append(key)
        continue
    row = rows[0]
    name = row["name"]
    definition = row["definition"]
    if not definition:
        report["no_definition"].append(name)
        continue
    text = store.normalize(definition)
    filename = name + ".sql"
    try:
        with (folder / filename).open("x", encoding="utf-8", newline="\n") as f:
            f.write(text)
    except FileExistsError:
        report["conflicts"].append(name)
        continue
    digest = store.digest(text)
    index["procedures"][name] = dict(
        file=filename, path=f"library/{plant}/_procedures/{filename}",
        source=source, pulledAt=store.now_iso(), sha256=digest,
        liveSha256=digest, upToDate=True, size=len(text.encode("utf-8")),
        usedBy=sorted(references[key]), dbCreatedAt=store.iso(row["create_date"]),
        dbModifiedAt=store.iso(row["modify_date"]),
    )
    report["saved"].append(name)
if report["saved"]:
    store.save_index(plant, index)
(here / "procedure-pull-result.json").write_text(
    json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8",
)
print({k: len(v) if isinstance(v, list) else v for k, v in report.items()})
