import json
import sys
from pathlib import Path
from time import perf_counter

task = Path(__file__).resolve().parent
sys.path.insert(0, str(task.parents[2]))
from db.mcp_server import MesDatabase

database = MesDatabase(sys.argv[1])
if database.source not in {"zongzhuang-mes-test", "vietnam-mes-prod"}:
    raise SystemExit("Unexpected database")
connection = database.connect()
try:
    cursor = connection.cursor()
    started = perf_counter()
    cursor.execute((task / "run.sql").read_text(encoding="utf-8-sig"))
    result_sets = []
    while True:
        if cursor.description:
            rows = [
                {key: row[key] for key in ("returnValue", "ReturnMessage", "BinKeyId", "KeyFileName") if key in row}
                for row in cursor.fetchall()
            ]
            result_sets.append(rows)
        if not cursor.nextset():
            break
    connection.rollback()
    print(json.dumps({"environment": database.source, "seconds": round(perf_counter() - started, 3),
                      "rolled_back": True, "result_sets": result_sets}, ensure_ascii=False, default=str))
finally:
    connection.close()
