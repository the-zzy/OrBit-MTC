"""Export Jiban production configuration and SQL definitions to a new local snapshot."""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from collections import Counter
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_OUTPUT = Path(__file__).resolve().parent / "snapshot"
SOURCE = "jiban-mes-prod"
DATABASE = "OrBitXIZC"
BATCH_SIZE = 500

# The module supports isolated-mode invocation from any working directory.
sys.path.insert(0, str(ROOT))
from server import app


CONFIGURATION = (
    "SysPlugIn",
    "OrDroidPlugin",
    "OrDroid_MobileObject",
    "OrDroidPluginSpecification",
    "SysMetadata",
    "SysMetadataFieldGroup",
    "SysMetadataField",
    "SysMetadataQuery",
    "SysMetadataMethod",
    "SysObject",
    "SysObjectColumn",
    "MESTxnObject",
    "MESTxnObjectParameter",
    "MESTxnObjectMethod",
    "MESTxnObjectSpecification",
    "MobileObject",
    "MobileObjectParameter",
    "MobileObjectMethod",
    "MobileObjectSpecification",
    "WorkflowRoot",
    "Workflow",
    "WorkflowStep",
    "WorkflowPath",
    "WorkflowPathSelector",
    "Specification",
    "SpecificationRoot",
    "Specification_MESTxnObject",
    "Specification_MESTxnObjectSelector",
    "SpecificationGroup",
    "SpecificationGroup_Spec",
    "SysText",
    "ReportExportContent",
    "ReportExportSheet",
    "ReportExportFilter",
    "ReportExportParameter",
    "ReportExportRelate",
)

CONFIG_QUERIES = {
    name: f"SELECT * FROM dbo.[{name}]" for name in CONFIGURATION
}
CONFIG_QUERIES.update({
    "ReportExportProject": """
        SELECT ReportExportProjectId, CustomerId, ProjectName, DocumentName, DocumentUrl,
               PROC_FileName, IsAutoName, FileMode, Description, IsEncrypt, ModifyDate, CreateDate
        FROM dbo.ReportExportProject
    """,
    "SysApplication": """
        SELECT ApplicationId, ApplicationName, ApplicationDescription,
               ApplicationType, IsActivity, IsHidden
        FROM dbo.SysApplication
    """,
    "SysUserGroup": """
        SELECT UserGroupId, UserGroupName, UserGroupDescription, ApplicationId,
               IsActivity, IsHidden
        FROM dbo.SysUserGroup
    """,
    "SysMenuGroup": """
        SELECT MenuGroupId, MenuGroupName, UserGroupId
        FROM dbo.SysMenuGroup
    """,
    "SysMenu": """
        SELECT MenuId, MenuGroupId, PlugInId, MenuSequence
        FROM dbo.SysMenu
    """,
    "SysMenuOD": """
        SELECT SysMenuODId, MenuGroupId, OrDroidPluginId, MenuSequence
        FROM dbo.SysMenuOD
    """,
    "SysParameter": """
        SELECT p.ParameterId, p.ParameterName, p.ParameterValue, p.ParameterValueEx,
               p.CreateDate, p.ModifyDate
        FROM dbo.SysParameter p
        WHERE EXISTS (
            SELECT 1 FROM dbo.SysPlugIn x
            WHERE RTRIM(x.PluginParameter) = p.ParameterName
              AND (
                (RTRIM(x.PluginFileName) = 'PluginMESStaticTxn.dll' AND EXISTS (
                    SELECT 1 FROM dbo.MESTxnObject t
                    WHERE RTRIM(t.MESTxnObjectName) = RTRIM(p.ParameterValue)
                ))
                OR (RTRIM(x.PluginFileName) = 'PluginMESMobile.dll' AND EXISTS (
                    SELECT 1 FROM dbo.MobileObject t
                    WHERE RTRIM(t.MobileObjectName) = RTRIM(p.ParameterValue)
                       OR RTRIM(t.MobileObjectDesc) = RTRIM(p.ParameterValue)
                ))
              )
        )
        ORDER BY p.ParameterName, p.ParameterValueEx, p.CreateDate, p.ParameterId
    """,
})

MODULE_TYPES = "'P','PC','V','FN','IF','TF','FS','FT','AF','TR','TA','RF','X'"
OBJECTS_SQL = """
    SELECT o.object_id, s.name AS [schema], o.name, o.type, o.type_desc,
           o.parent_object_id, o.create_date, o.modify_date
    FROM sys.objects o
    JOIN sys.schemas s ON s.schema_id = o.schema_id
    WHERE o.is_ms_shipped = 0 AND o.type NOT IN ('S','IT','ST')
    ORDER BY o.object_id
"""
COLUMNS_SQL = """
    SELECT c.object_id, c.column_id, c.name, c.max_length, c.precision, c.scale,
           c.is_nullable, c.is_identity, c.is_computed, c.collation_name,
           ts.name AS type_schema, t.name AS type_name,
           dc.definition AS default_definition, cc.definition AS computed_definition,
           CAST(ep.value AS nvarchar(4000)) AS description
    FROM sys.columns c
    JOIN sys.objects o ON o.object_id = c.object_id
    JOIN sys.types t ON t.user_type_id = c.user_type_id
    JOIN sys.schemas ts ON ts.schema_id = t.schema_id
    LEFT JOIN sys.default_constraints dc ON dc.object_id = c.default_object_id
    LEFT JOIN sys.computed_columns cc ON cc.object_id = c.object_id AND cc.column_id = c.column_id
    LEFT JOIN sys.extended_properties ep ON ep.class = 1 AND ep.name = N'MS_Description'
        AND ep.major_id = c.object_id AND ep.minor_id = c.column_id
    WHERE o.is_ms_shipped = 0 AND o.type IN ('U','V','IF','TF','FT')
    ORDER BY c.object_id, c.column_id
"""
PARAMETERS_SQL = f"""
    SELECT p.object_id, p.parameter_id, p.name, p.max_length, p.precision, p.scale,
           p.is_output, p.is_readonly, p.has_default_value,
           CONVERT(nvarchar(4000), p.default_value) AS default_value,
           ts.name AS type_schema, t.name AS type_name
    FROM sys.parameters p
    JOIN sys.objects o ON o.object_id = p.object_id
    JOIN sys.types t ON t.user_type_id = p.user_type_id
    JOIN sys.schemas ts ON ts.schema_id = t.schema_id
    WHERE o.is_ms_shipped = 0 AND o.type IN ({MODULE_TYPES})
    ORDER BY p.object_id, p.parameter_id
"""
SYNONYMS_SQL = """
    SELECT object_id, SCHEMA_NAME(schema_id) AS [schema], name, base_object_name
    FROM sys.synonyms
    WHERE is_ms_shipped = 0
    ORDER BY object_id
"""
DEPENDENCIES_SQL = """
    SELECT d.referencing_id, d.referencing_minor_id, d.referencing_class,
           d.referencing_class_desc, d.is_schema_bound_reference,
           d.referenced_class, d.referenced_class_desc, d.referenced_server_name,
           d.referenced_database_name, d.referenced_schema_name,
           d.referenced_entity_name, d.referenced_id, d.referenced_minor_id,
           d.is_caller_dependent, d.is_ambiguous,
           COALESCE(rs.name, SCHEMA_NAME(tt.schema_id)) AS referencing_schema,
           COALESCE(ro.name, tr.name, tt.name) AS referencing_name,
           COALESCE(ro.type, tr.type) AS referencing_type
    FROM sys.sql_expression_dependencies d
    LEFT JOIN sys.objects ro ON d.referencing_class = 1 AND ro.object_id = d.referencing_id
    LEFT JOIN sys.schemas rs ON rs.schema_id = ro.schema_id
    LEFT JOIN sys.triggers tr ON d.referencing_class = 12 AND tr.object_id = d.referencing_id
    LEFT JOIN sys.table_types tt ON d.referencing_class = 6 AND tt.user_type_id = d.referencing_id
    ORDER BY d.referencing_class, d.referencing_id, d.referencing_minor_id,
             d.referenced_class, d.referenced_id, d.referenced_minor_id
"""
MODULES_SQL = f"""
    SELECT TOP ({BATCH_SIZE})
           o.object_id, s.name AS [schema], o.name, o.type, o.type_desc,
           o.create_date, o.modify_date, o.parent_object_id, m.definition,
           CAST(OBJECTPROPERTY(o.object_id,'IsEncrypted') AS int) AS is_encrypted
    FROM sys.objects o
    JOIN sys.schemas s ON s.schema_id = o.schema_id
    LEFT JOIN sys.sql_modules m ON m.object_id = o.object_id
    WHERE o.is_ms_shipped = 0 AND o.type IN ({MODULE_TYPES})
      AND o.object_id > %s
    ORDER BY o.object_id
"""
DATABASE_TRIGGERS_SQL = """
    SELECT tr.object_id, '@database' AS [schema], tr.name, tr.type, tr.type_desc,
           tr.create_date, tr.modify_date, tr.parent_id AS parent_object_id, m.definition,
           CAST(OBJECTPROPERTY(tr.object_id,'IsEncrypted') AS int) AS is_encrypted
    FROM sys.triggers tr
    LEFT JOIN sys.sql_modules m ON m.object_id = tr.object_id
    WHERE tr.is_ms_shipped = 0 AND tr.parent_class = 0
    ORDER BY tr.object_id
"""

WINDOWS_RESERVED = re.compile(r"(?i)^(con|prn|aux|nul|com[1-9]|lpt[1-9])(?:[.]|$)")
PROCEDURES = {"P", "PC", "RF", "X"}


def rows(cursor, sql, args=()):
    cursor.execute(sql, args)
    while batch := cursor.fetchmany(BATCH_SIZE):
        yield from batch


def write_jsonl(output, name, records):
    path = output / name
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix(".partial")
    count = 0
    digest = hashlib.sha256()
    with temporary.open("wb") as stream:
        for record in records:
            data = (json.dumps(record, ensure_ascii=False, default=app.snapshot_value) + "\n").encode("utf-8")
            stream.write(data)
            digest.update(data)
            count += 1
    temporary.replace(path)
    print(f"{name}: {count:,} rows", flush=True)
    return {"rows": count, "size": path.stat().st_size, "sha256": digest.hexdigest()}


def existing_jsonl(path):
    digest = hashlib.sha256()
    count = 0
    with path.open("rb") as stream:
        for line in stream:
            json.loads(line)
            digest.update(line)
            count += 1
    return {"rows": count, "size": path.stat().st_size, "sha256": digest.hexdigest()}


def safe_name(name):
    if re.fullmatch(r"[\w@.-]{1,135}", name) and not name.endswith(".") and not WINDOWS_RESERVED.match(name):
        return name
    return "__" + hashlib.sha256(name.encode("utf-8")).hexdigest()[:24]


def module_record(output, row, paths):
    row["type"] = row["type"].strip()
    definition = row.pop("definition")
    encrypted = row.pop("is_encrypted")
    if definition is None:
        row["definition_status"] = "encrypted" if encrypted else "unavailable"
        return {**row, "file": None, "size": 0, "sha256": None}

    directory = Path("sql") / safe_name(row["schema"])
    filename = safe_name(row["name"])
    path = directory / f"{filename}.sql"
    if path.as_posix().casefold() in paths:
        path = directory / f"{filename}.{row['object_id']}.sql"
    paths.add(path.as_posix().casefold())
    payload = definition.encode("utf-8")
    target = output / path
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(payload)
    return {
        **row, "definition_status": "readable", "file": path.as_posix(),
        "size": len(payload), "sha256": hashlib.sha256(payload).hexdigest(),
    }


def module_rows(cursor, output, counts):
    paths = set()
    last_id = -2_147_483_649
    while True:
        batch = list(rows(cursor, MODULES_SQL, (last_id,)))
        if not batch:
            break
        for row in batch:
            record = module_record(output, row, paths)
            counts["types"][record["type"]] += 1
            counts["statuses"][record["definition_status"]] += 1
            if record["type"] in PROCEDURES:
                counts["procedures"][record["definition_status"]] += 1
            yield record
        last_id = batch[-1]["object_id"]
        print(f"SQL modules: {sum(counts['types'].values()):,}", flush=True)

    for row in rows(cursor, DATABASE_TRIGGERS_SQL):
        record = module_record(output, row, paths)
        counts["types"][record["type"]] += 1
        counts["statuses"][record["definition_status"]] += 1
        yield record


def verify(output):
    manifest = json.loads((output / "manifest.json").read_text(encoding="utf-8"))
    for name, expected in manifest["files"].items():
        digest = hashlib.sha256()
        count = 0
        with (output / name).open("rb") as stream:
            for line in stream:
                record = json.loads(line)
                digest.update(line)
                count += 1
                if name == "modules.jsonl" and record["file"]:
                    payload = (output / record["file"]).read_bytes()
                    if len(payload) != record["size"] or hashlib.sha256(payload).hexdigest() != record["sha256"]:
                        raise ValueError(f"SQL body changed: {record['file']}")
        if digest.hexdigest() != expected["sha256"] or count != expected["rows"]:
            raise ValueError(f"JSONL file changed: {name}")
    print(f"Verified {len(manifest['files'])} JSONL files and every exported SQL body.", flush=True)


def export(output, resume=False):
    if output.exists() and not resume:
        raise FileExistsError(f"{output} already exists. Choose another output directory.")
    if resume and (
        not output.is_dir()
        or (output / "manifest.json").exists()
        or (output / "sql").exists()
        or (output / "modules.jsonl").exists()
    ):
        raise ValueError("Resume requires an incomplete snapshot that has not started writing SQL files.")
    connection = app.open_database(SOURCE)
    files = {}
    counts = {key: Counter() for key in ("types", "statuses", "procedures")}
    started_at = datetime.now().astimezone().isoformat()
    try:
        connection.autocommit(True)
        cursor = connection.cursor(as_dict=True)
        cursor.execute("SET LOCK_TIMEOUT 5000")
        cursor.execute(
            "SELECT DB_NAME() AS db, SYSDATETIMEOFFSET() AS captured_at, "
            "HAS_PERMS_BY_NAME(DB_NAME(), 'DATABASE', 'VIEW DEFINITION') AS view_definition"
        )
        identity = cursor.fetchone()
        if identity["db"] != DATABASE:
            raise RuntimeError(f"Expected {DATABASE}, connected to {identity['db']}")
        output.mkdir(parents=True, exist_ok=resume)

        for name, sql in (
            *((f"tables/{table}.jsonl", query) for table, query in CONFIG_QUERIES.items()),
            ("objects.jsonl", OBJECTS_SQL),
            ("columns.jsonl", COLUMNS_SQL),
            ("parameters.jsonl", PARAMETERS_SQL),
            ("synonyms.jsonl", SYNONYMS_SQL),
            ("dependencies.jsonl", DEPENDENCIES_SQL),
        ):
            path = output / name
            if resume and path.is_file():
                files[name] = existing_jsonl(path)
                print(f"{name}: using {files[name]['rows']:,} previously written rows", flush=True)
            else:
                files[name] = write_jsonl(output, name, rows(cursor, sql))
        files["modules.jsonl"] = write_jsonl(output, "modules.jsonl", module_rows(cursor, output, counts))
    finally:
        connection.close()

    manifest = {
        "format_version": 1,
        "source": SOURCE,
        "database": DATABASE,
        "captured_at": identity["captured_at"],
        "started_at": started_at,
        "finished_at": datetime.now().astimezone().isoformat(),
        "database_view_definition": identity["view_definition"],
        "resumed": resume,
        "consistency": "independent read-committed statements; separate batches may reflect different times",
        "excluded_fields": ["SysApplication OLAP connection fields", "ReportExportProject.PasswordStr"],
        "files": files,
        "modules": counts,
    }
    (output / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2, default=app.snapshot_value) + "\n",
        encoding="utf-8",
    )
    verify(output)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--verify", action="store_true", help="Verify an existing snapshot without connecting.")
    parser.add_argument("--resume", action="store_true", help="Continue an interrupted export before SQL body extraction.")
    options = parser.parse_args()
    if options.verify:
        verify(options.output.resolve())
    else:
        export(options.output.resolve(), options.resume)


if __name__ == "__main__":
    main()
