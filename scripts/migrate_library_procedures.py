"""把功能目录里的存储过程搬到 library/{库}/_procedures/。

- 功能目录 library/{库}/{命令}/ 只留过程名，object.json 里的 file 字段删掉。
- 过程源码统一放 library/{库}/_procedures/，同名的按一份算。
- index.json 记拉取时间、库里的修改时间和历史版本号（库里 dbo.SQLGitVersion）。

可以重复执行：已经搬过的文件直接跳过，冲突单独报出来。
用法：.venv/Scripts/python.exe -I -X utf8 scripts/migrate_library_procedures.py [--no-db]
"""

from __future__ import annotations

import argparse
import json
import shutil
import sys
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from server import procedure_store


def iso_mtime(path: Path) -> str:
    stamp = datetime.fromtimestamp(path.stat().st_mtime).astimezone()
    return stamp.isoformat(timespec="seconds")


def strip_file_fields(objects: list) -> None:
    for item in objects or []:
        for proc in item.get("procedures") or []:
            proc.pop("file", None)
        for entry in item.get("valueLists") or []:
            entry.pop("file", None)
        style = item.get("style")
        if not isinstance(style, dict):
            continue
        for group in (style.get("main") or {}).get("groups") or []:
            for method in group.get("methods") or []:
                method.pop("file", None)


def move_sql_files(command_dir: Path, target_dir: Path, report: dict) -> None:
    for sql_file in sorted(command_dir.glob("*.sql")):
        target = target_dir / sql_file.name
        report["moved"] += 1
        if not target.exists():
            target_dir.mkdir(parents=True, exist_ok=True)
            shutil.move(str(sql_file), str(target))
            continue
        same = target.read_bytes() == sql_file.read_bytes()
        report["same" if same else "conflict"] += 1
        if same:
            sql_file.unlink()
            continue
        # 同名不同内容：留拉取时间晚的那份，另一份删掉
        keep_new = sql_file.stat().st_mtime > target.stat().st_mtime
        report["conflicts"].append({
            "name": sql_file.name,
            "kept": str(sql_file.parent),
            "from": str(command_dir),
        })
        if keep_new:
            shutil.move(str(sql_file), str(target))
        else:
            sql_file.unlink()


def migrate_plant(plant_dir: Path, plant: str) -> tuple[dict, dict]:
    report = {"plant": plant, "moved": 0, "same": 0, "conflict": 0, "conflicts": [], "commands": 0}
    target_dir = procedure_store.procedures_folder(plant)
    sources: dict[str, str] = {}
    pulled: dict[str, str] = {}
    used_by: dict[str, set[str]] = {}

    for command_dir in sorted(path for path in plant_dir.iterdir() if path.is_dir()):
        if command_dir.name.startswith("_"):
            continue
        page = command_dir / "object.json"
        if not page.is_file():
            move_sql_files(command_dir, target_dir, report)
            continue
        report["commands"] += 1
        data = json.loads(page.read_text(encoding="utf-8"))
        source = str(data.get("source") or "")
        for name in procedure_store.referenced_names(data):
            used_by.setdefault(name, set()).add(command_dir.name)
        strip_file_fields(data.get("objects") or [])
        page.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        move_sql_files(command_dir, target_dir, report)

    for sql_file in sorted(target_dir.glob("*.sql")):
        name = sql_file.stem
        pulled.setdefault(name, iso_mtime(sql_file))
        if name not in sources:
            sources[name] = ""

    # 过程来自哪个库，看引用它的功能的 object.json
    for command_dir in sorted(path for path in plant_dir.iterdir() if path.is_dir()):
        page = command_dir / "object.json"
        if not page.is_file():
            continue
        data = json.loads(page.read_text(encoding="utf-8"))
        source = str(data.get("source") or "")
        for name in procedure_store.referenced_names(data):
            if source and not sources.get(name):
                sources[name] = source

    index = procedure_store.load_index(plant)
    procedures = index["procedures"]
    for sql_file in sorted(target_dir.glob("*.sql")):
        name = sql_file.stem
        text = sql_file.read_text(encoding="utf-8")
        entry = {
            "file": sql_file.name,
            "path": f"library/{plant}/{procedure_store.PROCEDURES_DIRNAME}/{sql_file.name}",
            "source": sources.get(name, ""),
            "pulledAt": pulled.get(name, iso_mtime(sql_file)),
            "sha256": procedure_store.digest(text),
            "size": len(text.encode("utf-8")),
            "usedBy": sorted(used_by.get(name, set())),
        }
        procedures[name] = entry
    index["procedures"] = procedures
    if procedures:
        procedure_store.save_index(plant, index)
    else:
        procedure_store.index_path(plant).unlink(missing_ok=True)
    return index, report


def enrich_from_db(plant: str, index: dict) -> None:
    """补上库里现在的修改时间和历史版本号。"""
    from server import app

    procedures = index.get("procedures") or {}
    sources = {str(entry.get("source") or "") for entry in procedures.values()}
    sources = {source for source in sources if source}
    if not sources:
        return
    for source in sorted(sources):
        if not (app.CATALOG / source).is_file():
            print(f"  {source}: 库里没有配置，跳过")
            continue
        names = sorted(name for name, entry in procedures.items() if entry.get("source") == source)
        if not names:
            continue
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
            meta = live_meta.get(name)
            if meta:
                entry["dbCreatedAt"] = procedure_store.iso(meta.get("create_date"))
                entry["dbModifiedAt"] = procedure_store.iso(meta.get("modify_date"))
            entry.update(procedure_store.version_entry(versions.get(name, {})))
            live = live_defs.get(name)
            if live is None:
                continue
            live_sha = procedure_store.digest(live)
            entry["liveSha256"] = live_sha
            entry["upToDate"] = live_sha == entry.get("sha256")
            version_sha = str(entry.get("versionSha256") or "")
            if version_sha:
                entry["matchesVersion"] = live_sha == version_sha

        procedure_store.save_index(plant, index)
        print(f"  {source}: 已补 {len(names)} 个过程的库内版本")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--no-db", action="store_true", help="不连库，只搬文件和写索引")
    args = parser.parse_args()

    total_conflicts = 0
    for plant_dir in sorted(path for path in (ROOT / "library").iterdir() if path.is_dir()):
        plant = plant_dir.name
        if plant.startswith("_"):
            continue
        index, report = migrate_plant(plant_dir, plant)
        total_conflicts += len(report["conflicts"])
        print(
            f"{plant}: 功能 {report['commands']} 个，过程 {report['moved']} 份"
            f"（去重 {report['same']}，冲突 {report['conflict']}），索引 {len(index['procedures'])} 条"
        )
        for item in report["conflicts"]:
            print(f"  冲突：{item['name']} 保留{ item['kept'] }版，来自 {item['from']}")

    if not args.no_db:
        print("补库内版本信息：")
        for plant_dir in sorted(path for path in (ROOT / "library").iterdir() if path.is_dir()):
            plant = plant_dir.name
            if plant.startswith("_"):
                continue
            index = procedure_store.load_index(plant)
            enrich_from_db(plant, index)

    print(f"完成，冲突 {total_conflicts} 处")


if __name__ == "__main__":
    main()
