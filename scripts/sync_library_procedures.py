"""把 library/{库}/_procedures/ 里的过程同步成库里现网的版本。

以库为准：每个过程都按 sys.sql_modules 的现网定义重写文件，并刷新索引里的
拉取时间、库内修改时间和历史版本号。库里已经不存在的过程保留文件，标记
missingInDb。

用法：.venv/Scripts/python.exe -I -X utf8 scripts/sync_library_procedures.py [库名 ...]
"""

from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from server import app
from server import procedure_store


def sync_plant(plant: str) -> dict:
    index = procedure_store.load_index(plant)
    procedures = index.get("procedures") or {}
    report = {"plant": plant, "total": len(procedures), "updated": 0, "changed": 0, "missing": 0}
    if not procedures:
        return report

    by_source: dict[str, list[str]] = {}
    for name, entry in procedures.items():
        source = str(entry.get("source") or f"{plant}-mes-prod")
        by_source.setdefault(source, []).append(name)

    for source, names in sorted(by_source.items()):
        if not (app.CATALOG / source).is_file():
            print(f"  {source}: 库里没有配置，跳过")
            continue
        names = sorted(names)
        connection = app.open_database(source)
        try:
            cursor = connection.cursor(as_dict=True)
            placeholders = ", ".join(["%s"] * len(names))

            cursor.execute(
                f"SELECT o.name, o.create_date, o.modify_date FROM sys.objects o "
                f"WHERE o.type = 'P' AND o.schema_id = SCHEMA_ID('dbo') AND o.name IN ({placeholders})",
                tuple(names),
            )
            live_meta = {str(row["name"]): row for row in cursor.fetchall()}

            cursor.execute(
                f"SELECT o.name, m.definition FROM sys.sql_modules m "
                f"JOIN sys.objects o ON o.object_id = m.object_id "
                f"WHERE o.type = 'P' AND o.schema_id = SCHEMA_ID('dbo') AND o.name IN ({placeholders})",
                tuple(names),
            )
            live_defs = {str(row["name"]): row.get("definition") or "" for row in cursor.fetchall()}

            versions = procedure_store.latest_versions(cursor, names)
        finally:
            connection.close()

        for name in names:
            entry = procedures[name]
            live = live_defs.get(name)
            if live is None:
                entry["missingInDb"] = True
                report["missing"] += 1
                continue
            entry.pop("missingInDb", None)
            text = procedure_store.normalize(live)
            path = procedure_store.procedures_folder(plant) / str(entry.get("file") or f"{name}.sql")
            path.parent.mkdir(parents=True, exist_ok=True)
            old_sha = str(entry.get("sha256") or "")
            path.write_text(text, encoding="utf-8", newline="\n")
            digest = procedure_store.digest(text)
            if old_sha and old_sha != digest:
                report["changed"] += 1
            entry["sha256"] = digest
            entry["size"] = len(text.encode("utf-8"))
            entry["pulledAt"] = procedure_store.now_iso()
            entry["liveSha256"] = digest
            entry["upToDate"] = True
            meta = live_meta.get(name)
            if meta:
                entry["dbCreatedAt"] = procedure_store.iso(meta.get("create_date"))
                entry["dbModifiedAt"] = procedure_store.iso(meta.get("modify_date"))
            entry.update(procedure_store.version_entry(versions.get(name, {})))
            version_sha = str(entry.get("versionSha256") or "")
            if version_sha:
                entry["matchesVersion"] = digest == version_sha
            report["updated"] += 1

    procedure_store.save_index(plant, index)
    return report


def main() -> None:
    wanted = set(sys.argv[1:])
    for plant_dir in sorted(path for path in (ROOT / "library").iterdir() if path.is_dir()):
        plant = plant_dir.name
        if plant.startswith("_") or (wanted and plant not in wanted):
            continue
        report = sync_plant(plant)
        if not report["total"]:
            continue
        print(
            f"{plant}: 共 {report['total']} 个，已同步 {report['updated']}，"
            f"内容有变化 {report['changed']}，库里已没有 {report['missing']}"
        )


if __name__ == "__main__":
    main()
