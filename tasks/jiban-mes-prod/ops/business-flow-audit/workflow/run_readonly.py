"""Run an individual checked read-only workflow audit query."""

import argparse
import hashlib
import json
import sys
from pathlib import Path

DIRECTORY = Path(__file__).resolve().parent
ROOT = DIRECTORY.parents[4]
sys.path.insert(0, str(ROOT))
import pymssql
from server import app

SOURCE = "jiban-mes-prod"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("query", choices=[
        "01-table-footprint", "02-config", "03-mo-prod", "04-activity-events", "05-collaboration",
        "06-report-footprint", "07-daily-output", "08-skd-first-step", "09-repair-events",
        "10-skd-last-day",
    ])
    parser.add_argument("--plan", action="store_true")
    options = parser.parse_args()
    sql = (DIRECTORY / (options.query + ".sql")).read_text(encoding="utf-8")
    catalog, credentials = app.environment_secrets(SOURCE)
    connection = pymssql.connect(
        server=credentials.get("DB_HOST") or catalog["HOST"],
        port=credentials.get("DB_PORT") or "1433",
        user=credentials["DB_USER"], password=credentials["DB_PASSWORD"],
        database=catalog["DB"], login_timeout=5, timeout=15, autocommit=True,
    )
    try:
        cursor = connection.cursor(as_dict=True)
        cursor.execute("SET LOCK_TIMEOUT 5000")
        if options.plan:
            cursor.execute("SET SHOWPLAN_XML ON")
            cursor.execute(sql)
            plan = cursor.fetchone()
            (DIRECTORY / (options.query + ".plan.xml")).write_text(next(iter(plan.values())), encoding="utf-8")
            return
        cursor.execute(sql)
        records = cursor.fetchall()
        for record in records:
            if record.get("indexes"):
                record["indexes"] = json.loads(record["indexes"])
                for index in record["indexes"]:
                    if isinstance(index.get("columns"), str):
                        index["columns"] = json.loads(index["columns"])
        result = {
            "source": SOURCE, "database": catalog["DB"],
            "sql_sha256": hashlib.sha256((DIRECTORY / (options.query + ".sql")).read_bytes()).hexdigest(),
            "records": records,
        }
        (DIRECTORY / (options.query + ".json")).write_text(
            json.dumps(result, ensure_ascii=False, indent=2, default=app.snapshot_value) + "\n",
            encoding="utf-8",
        )
        print(f"{options.query}: {len(records)} aggregate or catalog rows")
    finally:
        connection.close()


if __name__ == "__main__":
    main()
