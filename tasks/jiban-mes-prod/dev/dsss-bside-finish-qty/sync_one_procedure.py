"""把一个过程按库里的现网定义同步进 library/{库}/_procedures/，并刷新索引。

跟 scripts/sync_library_procedures.py 同口径（以库为准），只是只处理一个过程。

用法：
  .venv/Scripts/python.exe -I -X utf8 tasks/jiban-mes-prod/dev/dsss-bside-finish-qty/sync_one_procedure.py --source jiban-mes-prod --name Txn_AOIAutoScanBSide
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT))

from server import app  # noqa: E402
from server import procedure_store  # noqa: E402


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", required=True, help="库名，如 jiban-mes-prod")
    parser.add_argument("--name", required=True, help="过程名")
    parser.add_argument("--plant", default="jiban")
    args = parser.parse_args()

    index = procedure_store.load_index(args.plant)
    procedures = index.get("procedures") or {}
    name = args.name

    connection = app.open_database(args.source)
    try:
        cursor = connection.cursor(as_dict=True)
        cursor.execute(
            "SELECT o.name, o.create_date, o.modify_date FROM sys.objects o "
            "WHERE o.type = 'P' AND o.schema_id = SCHEMA_ID('dbo') AND o.name = %s",
            (name,),
        )
        meta = cursor.fetchone()
        cursor.execute(
            "SELECT m.definition FROM sys.sql_modules m "
            "JOIN sys.objects o ON o.object_id = m.object_id "
            "WHERE o.type = 'P' AND o.schema_id = SCHEMA_ID('dbo') AND o.name = %s",
            (name,),
        )
        row = cursor.fetchone()
        versions = procedure_store.latest_versions(cursor, [name])
    finally:
        connection.close()

    if not row:
        print(f"{name}: 库里没有这个过程，未改本地")
        return 1

    text = procedure_store.normalize(row.get("definition") or "")
    entry = dict(procedures.get(name) or {})
    file_name = str(entry.get("file") or f"{name}.sql")
    path = procedure_store.procedures_folder(args.plant) / file_name
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="\n")

    digest = procedure_store.digest(text)
    entry.update(
        {
            "file": file_name,
            "path": path.relative_to(ROOT).as_posix(),
            "source": args.source,
            "pulledAt": procedure_store.now_iso(),
            "sha256": digest,
            "liveSha256": digest,
            "size": len(text.encode("utf-8")),
            "upToDate": True,
        }
    )
    if meta:
        entry["dbCreatedAt"] = procedure_store.iso(meta.get("create_date"))
        entry["dbModifiedAt"] = procedure_store.iso(meta.get("modify_date"))
    entry.update(procedure_store.version_entry(versions.get(name, {})))
    version_sha = str(entry.get("versionSha256") or "")
    if version_sha:
        entry["matchesVersion"] = digest == version_sha
    procedures[name] = entry
    index["procedures"] = procedures
    procedure_store.save_index(args.plant, index)

    print(f"{name}: 已按 {args.source} 现网版本同步")
    print(f"  文件 {entry['path']}")
    print(f"  库内修改时间 {entry.get('dbModifiedAt')}，版本 {entry.get('version')}")
    print(f"  sha256 {digest}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
