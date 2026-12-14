"""Export the offline Jiban SQLite index for the workbench."""
import json
import sqlite3
from collections import defaultdict
from pathlib import Path

root = Path(__file__).resolve().parents[1]
database = root / "knowledge/jiban/jiban.sqlite"
output = root / "server/fixtures/jiban-function-catalog.json"

with sqlite3.connect(database.as_uri() + "?mode=ro", uri=True) as db:
    db.row_factory = sqlite3.Row
    bindings = defaultdict(dict)
    for row in db.execute("""
        SELECT o.function_id, e.target, e.label, e.kind
        FROM objects o JOIN edges e ON e.origin = o.node
        WHERE e.kind IN ('configured-sql', 'unresolved-config')
    """):
        bindings[row["function_id"]][row["label"]] = row["kind"]
    objects = defaultdict(list)
    for row in db.execute("SELECT function_id, name FROM objects ORDER BY name"):
        if row["name"]:
            objects[row["function_id"]].append(row["name"])
    catalog = []
    for row in db.execute("""
        SELECT id, channel, command, name, kind, plugin_file, script_count, issues
        FROM functions ORDER BY command, channel, id
    """):
        entry = dict(row)
        entry["objects"] = list(dict.fromkeys(objects[row["id"]]))
        entry["bindings"] = sorted(bindings[row["id"]].items())
        catalog.append(entry)

output.write_text(json.dumps(catalog, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
print(f"{len(catalog)} 个发布入口")
