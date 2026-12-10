"""存储过程共享库。

功能目录 library/{plant}/{command}/ 只留过程名，过程源码统一放
library/{plant}/_procedures/，同目录 index.json 记拉取时间、库里的修改时间和
历史版本号（库里 dbo.SQLGitVersion 是过程的 git 式历史）。

功能目录里不再放 .sql：过程被几个功能共用时只存一份。
"""

from __future__ import annotations

import hashlib
import json
import re
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROCEDURES_DIRNAME = "_procedures"
INDEX_NAME = "index.json"
PLANT_PATTERN = re.compile(r"[a-z0-9]+(?:-[a-z0-9]+)*")
NAME_PATTERN = re.compile(r"[A-Za-z0-9_]+")


def library_root() -> Path:
    """库目录以 server.app.LIBRARY 为准，测试里换目录后这里也跟着换。"""
    try:
        from server import app

        return Path(app.LIBRARY)
    except Exception:
        return ROOT / "library"


def now_iso() -> str:
    return datetime.now().astimezone().isoformat(timespec="seconds")


def iso(value) -> str:
    if value is None:
        return ""
    if isinstance(value, datetime):
        return value.astimezone().isoformat(timespec="seconds")
    return str(value)


def normalize(text: str) -> str:
    """存储过程统一写为 LF，避免 Windows 换行转换把 \\r\\n 变成 \\r\\r\\n。"""
    return (text or "").replace("\r\n", "\n").replace("\r", "\n")


def digest(text: str) -> str:
    return hashlib.sha256(normalize(text).encode("utf-8")).hexdigest()


def fix_text(value) -> str:
    """库里 CreateUser 是 varchar 存的中文，按 latin-1 读出来是乱码，试着还原。"""
    text = str(value or "").strip()
    if not text:
        return ""
    try:
        return text.encode("latin-1").decode("gbk")
    except (UnicodeEncodeError, UnicodeDecodeError):
        return text


def procedures_folder(plant: str) -> Path:
    return library_root() / plant / PROCEDURES_DIRNAME


def procedure_path(plant: str, name: str) -> Path:
    return procedures_folder(plant) / f"{name}.sql"


def relative_path(plant: str, name: str) -> str:
    return f"library/{plant}/{PROCEDURES_DIRNAME}/{name}.sql"


def valid_name(name: str) -> bool:
    return bool(NAME_PATTERN.fullmatch(str(name or "")))


def read_procedure(plant: str, name: str) -> str:
    if not valid_name(name):
        return ""
    path = procedure_path(plant, name)
    if not path.is_file():
        entry = (load_index(plant).get("procedures") or {}).get(name)
        file_name = str((entry or {}).get("file") or "")
        if file_name:
            path = procedures_folder(plant) / file_name
    if not path.is_file():
        return ""
    return path.read_text(encoding="utf-8")


def index_path(plant: str) -> Path:
    return procedures_folder(plant) / INDEX_NAME


def load_index(plant: str) -> dict:
    path = index_path(plant)
    data: dict = {}
    if path.is_file():
        try:
            loaded = json.loads(path.read_text(encoding="utf-8"))
        except (json.JSONDecodeError, OSError):
            loaded = {}
        if isinstance(loaded, dict):
            data = loaded
    data["plant"] = plant
    procedures = data.get("procedures")
    if not isinstance(procedures, dict):
        data["procedures"] = {}
    return data


def save_index(plant: str, index: dict) -> None:
    folder = procedures_folder(plant)
    folder.mkdir(parents=True, exist_ok=True)
    index["plant"] = plant
    index["generatedAt"] = now_iso()
    index_path(plant).write_text(
        json.dumps(index, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )


def referenced_names(data: dict) -> set[str]:
    """功能包里引用到的过程名：数据对象过程、值列表过程、元对象方法。"""
    names: set[str] = set()
    for item in data.get("objects") or []:
        for proc in item.get("procedures") or []:
            name = str(proc.get("name") or "").strip()
            if name:
                names.add(name)
        for entry in item.get("valueLists") or []:
            name = str(entry.get("name") or "").strip()
            if name:
                names.add(name)
        style = item.get("style")
        if not isinstance(style, dict):
            continue
        for group in (style.get("main") or {}).get("groups") or []:
            for method in group.get("methods") or []:
                name = str(method.get("sql") or "").strip()
                if name:
                    names.add(name)
    return names


def sync_usage(plant: str, command: str, names: set[str]) -> None:
    """记下哪些功能在用这个过程。"""
    index = load_index(plant)
    procedures = index["procedures"]
    changed = False
    for name, entry in procedures.items():
        if not isinstance(entry, dict):
            continue
        used = [item for item in entry.get("usedBy") or [] if item != command]
        if name in names and command not in used:
            used.append(command)
            used.sort()
        if used != list(entry.get("usedBy") or []):
            entry["usedBy"] = used
            changed = True
    if changed:
        save_index(plant, index)


def live_definition(cursor, name: str) -> str | None:
    cursor.execute(
        "SELECT definition FROM sys.sql_modules WHERE object_id = OBJECT_ID(%s)", (f"dbo.{name}",)
    )
    rows = cursor.fetchall()
    if not rows:
        return None
    return rows[0].get("definition") or ""


def live_meta(cursor, name: str) -> dict:
    """SQL Server 2016 的 sys.sql_modules 没有时间列，去 sys.objects 取。"""
    cursor.execute(
        "SELECT create_date, modify_date FROM sys.objects WHERE object_id = OBJECT_ID(%s)",
        (f"dbo.{name}",),
    )
    rows = cursor.fetchall()
    if not rows:
        return {}
    return {
        "dbCreatedAt": iso(rows[0].get("create_date")),
        "dbModifiedAt": iso(rows[0].get("modify_date")),
    }


def version_table_columns(cursor) -> dict:
    """各库的 SQLGitVersion 列不一样，先看有哪些列。表没有就返回空。"""
    try:
        cursor.execute("SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = 'SQLGitVersion'")
        rows = cursor.fetchall()
    except Exception:
        return {}
    return {str(row["COLUMN_NAME"]).lower(): str(row["COLUMN_NAME"]) for row in rows}


def latest_versions(cursor, names: list[str]) -> dict:
    """一次取一批过程的最新版本。库里 dbo.SQLGitVersion 是过程的 git 式历史。"""
    if not names:
        return {}
    columns = version_table_columns(cursor)
    name_column = columns.get("procedurename")
    version_column = columns.get("version")
    if not name_column or not version_column:
        return {}
    wanted = [
        column for column in ("Version", "CreateDate", "CreateUser", "EventType", "Content")
        if column.lower() in columns
    ]
    select = ", ".join(f"g.{columns[column.lower()]}" for column in wanted)
    placeholders = ", ".join(["%s"] * len(names))
    order = f"g.{version_column} DESC"
    if "seq" in columns:
        order += f", g.{columns['seq']} DESC"
    sql = (
        f"SELECT g.{name_column} AS proc_name, {select} FROM dbo.SQLGitVersion g "
        f"JOIN (SELECT {name_column} AS proc_name, MAX({version_column}) AS proc_version "
        f"FROM dbo.SQLGitVersion WITH (NOLOCK) WHERE {name_column} IN ({placeholders}) GROUP BY {name_column}) m "
        f"ON m.proc_name = g.{name_column} AND m.proc_version = g.{version_column} ORDER BY {order}"
    )
    try:
        cursor.execute(sql, tuple(names))
        rows = cursor.fetchall()
    except Exception:
        return {}
    result: dict[str, dict] = {}
    for row in rows:
        name = str(row.get("proc_name") or "")
        if name and name not in result:
            result[name] = row
    return result


def version_entry(row: dict) -> dict:
    if not row or row.get("Version") is None:
        return {}
    return {
        "version": int(row["Version"]),
        "versionAt": iso(row.get("CreateDate")),
        "versionBy": fix_text(row.get("CreateUser")),
        "versionEvent": str(row.get("EventType") or ""),
        "versionSha256": digest(row.get("Content") or ""),
    }


def latest_version(cursor, name: str) -> dict:
    return version_entry(latest_versions(cursor, [name]).get(name, {}))


def history(cursor, name: str, top: int = 50) -> list[dict]:
    columns = version_table_columns(cursor)
    name_column = columns.get("procedurename")
    version_column = columns.get("version")
    if not name_column or not version_column:
        return []
    wanted = [
        column for column in ("Version", "CreateDate", "CreateUser", "EventType", "Content")
        if column.lower() in columns
    ]
    select = ", ".join(columns[column.lower()] for column in wanted)
    order = f"{version_column} DESC"
    if "seq" in columns:
        order += f", {columns['seq']} DESC"
    try:
        cursor.execute(
            f"SELECT TOP {int(top)} {select} FROM dbo.SQLGitVersion WITH (NOLOCK) "
            f"WHERE {name_column} = %s ORDER BY {order}",
            (name,),
        )
        rows = cursor.fetchall()
    except Exception:
        return []
    return [
        {
            "version": row.get("Version"),
            "createdAt": iso(row.get("CreateDate")),
            "createdBy": fix_text(row.get("CreateUser")),
            "event": str(row.get("EventType") or ""),
            "size": len(row.get("Content") or ""),
        }
        for row in rows
    ]


def store_procedure(plant: str, source: str, name: str, definition: str, cursor=None) -> dict:
    """落盘一个过程，并刷新 index.json 里的拉取时间和版本。"""
    if not valid_name(name):
        raise ValueError(f"过程名不合法：{name}")
    folder = procedures_folder(plant)
    folder.mkdir(parents=True, exist_ok=True)
    text = normalize(definition)

    index = load_index(plant)
    procedures = index["procedures"]
    old = procedures.get(name)
    old = old if isinstance(old, dict) else {}
    # 同一个库目录里两个库源重名时另存，不互相覆盖。
    # 索引键也跟着分开，否则测试库的拉取会把正式库的条目改成测试库的来源。
    file_name = f"{name}.sql"
    key = name
    if old.get("source") and str(old.get("source")) != str(source):
        file_name = f"{name}__{source}.sql"
        key = f"{name}__{source}"
        existing = procedures.get(key)
        old = existing if isinstance(existing, dict) else {}
    path = folder / file_name
    path.write_text(text, encoding="utf-8", newline="\n")

    entry = {
        "file": file_name,
        "path": f"library/{plant}/{PROCEDURES_DIRNAME}/{file_name}",
        "source": source,
        "pulledAt": now_iso(),
        "sha256": digest(text),
        "size": len(text.encode("utf-8")),
        "usedBy": list(old.get("usedBy") or []),
    }
    if cursor is not None:
        entry.update(live_meta(cursor, name))
        entry.update(latest_version(cursor, name))
        live = live_definition(cursor, name)
        if live is not None:
            entry["liveSha256"] = digest(live)
            entry["upToDate"] = entry["liveSha256"] == entry["sha256"]
            version_sha = str(entry.get("versionSha256") or "")
            if version_sha:
                entry["matchesVersion"] = entry["liveSha256"] == version_sha
    procedures[key] = entry
    save_index(plant, index)
    return entry


def list_procedures(plant: str) -> list[dict]:
    index = load_index(plant)
    rows = []
    for name, entry in (index.get("procedures") or {}).items():
        if not isinstance(entry, dict):
            continue
        rows.append({"name": name, **entry})
    rows.sort(key=lambda item: str(item.get("name") or "").lower())
    return rows
