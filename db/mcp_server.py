"""OrBit 单库 MCP 服务。每个进程只读取 --source 指定的一套库。"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
import time
from datetime import date, datetime, time as time_value
from decimal import Decimal
from pathlib import Path
from typing import Any

import pymssql
from mcp.server.fastmcp import FastMCP
from mcp.types import ToolAnnotations

ROOT = Path(__file__).resolve().parents[1]
# 过程快照要写 library/，用 server.procedure_store；它按仓库根找目录。
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))
CATALOG = ROOT / "db" / "catalog"
SECRETS = ROOT / "secrets"
SOURCE_PATTERN = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")
PROCEDURE_PATTERN = re.compile(r"^(?:[A-Za-z_][A-Za-z0-9_]*\.)?[A-Za-z_][A-Za-z0-9_]*$")
TABLE_PATTERN = re.compile(r"^(?:[A-Za-z_][A-Za-z0-9_]*\.)?[A-Za-z_][A-Za-z0-9_]*$")
IDENTIFIER_PATTERN = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")
PARAMETER_PATTERN = re.compile(r"^@?[A-Za-z_][A-Za-z0-9_]*$")
CONNECT_ATTEMPTS = 3
MAX_ROWS = 1000
MAX_CELL_CHARS = 4000
MAX_INSERT_ROWS = 200
MAX_WHERE_COLUMNS = 20
TRANSACTION_PATTERN = re.compile(r"\b(?:BEGIN|COMMIT|ROLLBACK)\s+(?:TRAN|TRANSACTION)\b", re.I)
GO_PATTERN = re.compile(r"^\s*GO\s*(--.*)?$", re.I | re.M)


def read_env(path: Path) -> dict[str, str]:
    values: dict[str, str] = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, raw = line.split("=", 1)
        values[key.strip()] = raw.strip().strip("'\"")
    return values


def truncate_cell(text: str) -> str:
    if len(text) <= MAX_CELL_CHARS:
        return text
    return text[:MAX_CELL_CHARS] + f"...[truncated {len(text) - MAX_CELL_CHARS} chars]"


def json_value(value: Any) -> Any:
    if value is None or isinstance(value, (int, float, bool)):
        return value
    if isinstance(value, str):
        return truncate_cell(value)
    if isinstance(value, (datetime, date, time_value)):
        return value.isoformat()
    if isinstance(value, Decimal):
        return truncate_cell(str(value))
    if isinstance(value, (bytes, bytearray)):
        return truncate_cell("0x" + bytes(value).hex())
    return truncate_cell(str(value))


def json_row(row: dict) -> dict:
    return {str(key): json_value(value) for key, value in row.items()}


def sql_error(error: Exception) -> str:
    parts = []
    for value in getattr(error, "args", ()):
        if isinstance(value, bytes):
            parts.append(value.decode("utf-8", errors="replace"))
        else:
            parts.append(str(value))
    return " ".join(parts).strip() or str(error)


def transient_connect_error(error: Exception) -> bool:
    if isinstance(error, (TimeoutError, ConnectionError)):
        return True
    text = sql_error(error).casefold()
    return any(text_part in text for text_part in (
        "unable to connect", "server is unavailable", "timed out", "timeout",
        "network", "connection reset", "connection refused", "broken pipe",
    ))


def validate_query(sql: str) -> str:
    statement = sql.strip()
    if not statement:
        raise ValueError("请输入 SELECT 查询")
    # 查询工具只允许单条 SELECT（含 CTE）。字符串和注释先移除，避免误判其中的关键字。
    code = re.sub(r"'(?:''|[^'])*'", "''", statement)
    code = re.sub(r"--[^\r\n]*|/\*.*?\*/", " ", code, flags=re.DOTALL)
    code = re.sub(r"\[[^\]]*\]", " ", code)
    if not re.match(r"^(?:SELECT|WITH)\b", code, flags=re.IGNORECASE):
        raise ValueError("query 只允许 SELECT 查询；执行存储过程请使用 execute")
    if re.search(r";\s*\S", code):
        raise ValueError("query 一次只能执行一条查询")
    forbidden = r"\b(?:INSERT|UPDATE|DELETE|MERGE|EXECUTE|EXEC|ALTER|DROP|CREATE|TRUNCATE|GRANT|REVOKE|DENY|BACKUP|RESTORE|DBCC|INTO)\b"
    if re.search(forbidden, code, flags=re.IGNORECASE):
        raise ValueError("query 是只读工具，不允许写入或管理操作")
    return statement


def validate_procedure(name: str) -> str:
    name = name.strip()
    if not PROCEDURE_PATTERN.fullmatch(name):
        raise ValueError("存储过程名只支持 名称 或 dbo.名称")
    return name if "." in name else f"dbo.{name}"


def split_table(name: str) -> tuple[str, str]:
    """表名拆成 (schema, 表名)，只认标识符，不接受表达式。"""
    table_name = name.strip()
    if not TABLE_PATTERN.fullmatch(table_name):
        raise ValueError("表名不合法，写成 表名 或 dbo.表名")
    parts = table_name.split(".")
    schema, table = ("dbo", parts[0]) if len(parts) == 1 else (parts[0], parts[1])
    for part in (schema, table):
        if not IDENTIFIER_PATTERN.fullmatch(part):
            raise ValueError("表名只支持字母、数字和下划线")
    return schema, table


def quote(identifier: str) -> str:
    return "[" + identifier.replace("]", "]]") + "]"


def sql_literal(value: Any) -> str:
    """把值写成 SQL 字面量，只用于给人工看的语句文本。"""
    if value is None:
        return "NULL"
    if isinstance(value, bool):
        return "1" if value else "0"
    if isinstance(value, (int, float, Decimal)):
        return str(value)
    if isinstance(value, (datetime, date, time_value)):
        return "'" + value.isoformat(sep=" ") + "'"
    return "'" + str(value).replace("'", "''") + "'"


def split_batches(text: str) -> list[str]:
    """按 GO 分批。GO 不是 T-SQL 语句，只能在客户端拆。"""
    parts = [item.strip() for item in GO_PATTERN.split(text)]
    return [item for item in parts if item]


def normalize_sql(text: str) -> str:
    """过程源码统一写为 LF，和 library 快照的哈希口径保持一致。"""
    return (text or "").replace("\r\n", "\n").replace("\r", "\n")


def sha256_text(text: str) -> str:
    return hashlib.sha256(normalize_sql(text).encode("utf-8")).hexdigest()


class MesDatabase:
    """连接不跨调用复用，避免失效连接污染后续对话。"""

    def __init__(self, source: str, *, read_only: bool = False):
        if not SOURCE_PATTERN.fullmatch(source):
            raise ValueError("数据源名称不合法")
        catalog_path = CATALOG / source
        secret_path = SECRETS / f"{source}.env"
        if not catalog_path.is_file() or not secret_path.is_file():
            raise ValueError(f"没有 {source} 的数据库配置")
        self.source = source
        self.catalog = read_env(catalog_path)
        self.secrets = read_env(secret_path)
        # 工具描述里带上真实库和环境，调用前就能核对，不靠记工具名。
        stage = "测试" if self.catalog.get("STAGE") == "test" else "正式"
        host = self.secrets.get("DB_HOST") or self.catalog.get("HOST", "")
        label = self.catalog.get("LABEL", source)
        self.scope = f"{label}（{self.catalog.get('DB', '')} @ {host}，{stage}库）"
        self.tools = {
            item.strip().rsplit("-", 1)[-1]
            for item in self.catalog.get("TOOLS", "").split(",")
            if item.strip()
        }
        if "procwrite" in self.tools:
            self.tools.add("procpull")
        if read_only:
            self.tools.discard("execute")
            self.tools.discard("write")
            self.tools.discard("procwrite")
        # library/{plant}/_procedures/ 的落盘目录，过程快照按 plant 归集。
        self.plant = self.catalog.get("PLANT", "") or ""

    def allows(self, tool: str) -> bool:
        return tool in self.tools

    def connect(self):
        options = {
            "server": self.secrets.get("DB_HOST") or self.catalog.get("HOST", ""),
            "port": int(self.secrets.get("DB_PORT") or "1433"),
            "user": self.secrets.get("DB_USER", ""),
            "password": self.secrets.get("DB_PASSWORD", ""),
            "database": self.catalog.get("DB", ""),
            "login_timeout": 10,
            "timeout": 45,
            "as_dict": True,
        }
        for attempt in range(CONNECT_ATTEMPTS):
            try:
                return pymssql.connect(**options)
            except Exception as error:
                if attempt + 1 >= CONNECT_ATTEMPTS or not transient_connect_error(error):
                    raise RuntimeError(f"连不上 {self.source}: {sql_error(error)}") from None
                time.sleep(0.25 * (2 ** attempt))
        raise AssertionError("unreachable")

    @staticmethod
    def result_set(cursor, limit: int) -> dict:
        rows = cursor.fetchmany(limit + 1)
        return {
            "columns": [str(item[0]) for item in (cursor.description or [])],
            "rows": [json_row(row) for row in rows[:limit]],
            "truncated": len(rows) > limit,
        }

    def query(self, sql: str, limit: int) -> dict:
        statement = validate_query(sql)
        limit = max(1, min(int(limit), MAX_ROWS))
        connection = self.connect()
        try:
            cursor = connection.cursor()
            cursor.execute(statement)
            result = self.result_set(cursor, limit)
            return {"source": self.source, **result, "rowCount": len(result["rows"])}
        finally:
            try:
                connection.rollback()
            except Exception:
                pass
            connection.close()

    def list_tables(self, prefix: str = "", limit: int = 200) -> dict:
        limit = max(1, min(int(limit), MAX_ROWS))
        pattern = f"{prefix.strip()}%" if prefix.strip() else "%"
        connection = self.connect()
        try:
            cursor = connection.cursor()
            cursor.execute(
                """
                SELECT s.name AS schema_name, t.name AS table_name,
                       ISNULL(SUM(CASE WHEN p.index_id IN (0, 1) THEN p.rows ELSE 0 END), 0) AS row_count
                FROM sys.tables AS t
                JOIN sys.schemas AS s ON s.schema_id = t.schema_id
                LEFT JOIN sys.partitions AS p ON p.object_id = t.object_id
                WHERE t.name LIKE %s
                GROUP BY s.name, t.name
                ORDER BY row_count DESC, s.name, t.name
                """,
                (pattern,),
            )
            result = self.result_set(cursor, limit)
            return {"source": self.source, **result, "rowCount": len(result["rows"])}
        finally:
            connection.close()

    def _missing_table(self, cursor, table_name: str) -> dict:
        bare = table_name.split(".")[-1]
        cursor.execute(
            """
            SELECT TOP 10 s.name AS schema_name, t.name AS table_name
            FROM sys.tables AS t
            JOIN sys.schemas AS s ON s.schema_id = t.schema_id
            WHERE t.name = %s OR t.name LIKE %s
            ORDER BY CASE WHEN t.name = %s THEN 0 ELSE 1 END, t.name
            """,
            (bare, f"{bare}%", bare),
        )
        candidates = [f"{row['schema_name']}.{row['table_name']}" for row in cursor.fetchall()]
        message = f"库里没有 {table_name} 这张表，或没有查看权限。"
        if candidates:
            message += " 相近的表：" + "，".join(candidates) + "。"
        return {
            "source": self.source,
            "name": table_name,
            "found": False,
            "candidates": candidates,
            "message": message,
        }

    def describe_table(self, name: str) -> dict:
        table_name = name.strip()
        if not TABLE_PATTERN.fullmatch(table_name):
            raise ValueError("表名不合法，写成 表名 或 dbo.表名")
        started = time.monotonic()
        connection = self.connect()
        try:
            cursor = connection.cursor()
            cursor.execute(
                """
                SELECT c.column_id, c.name AS column_name, ty.name AS type_name,
                       c.max_length, c.precision, c.scale, c.is_nullable, c.is_identity,
                       OBJECT_DEFINITION(c.default_object_id) AS default_value
                FROM sys.columns AS c
                JOIN sys.types AS ty ON ty.user_type_id = c.user_type_id
                WHERE c.object_id = OBJECT_ID(%s)
                ORDER BY c.column_id
                """,
                (table_name,),
            )
            columns = [json_row(row) for row in cursor.fetchall()]
            if not columns:
                # 表名写错或表不存在时给结构化结果，不抛异常打断整轮对话。
                return self._missing_table(cursor, table_name)
            cursor.execute(
                """
                SELECT c.name AS column_name
                FROM sys.indexes AS i
                JOIN sys.index_columns AS ic
                  ON ic.object_id = i.object_id AND ic.index_id = i.index_id
                JOIN sys.columns AS c
                  ON c.object_id = ic.object_id AND c.column_id = ic.column_id
                WHERE i.object_id = OBJECT_ID(%s) AND i.is_primary_key = 1
                ORDER BY ic.key_ordinal
                """,
                (table_name,),
            )
            primary_key = [str(row["column_name"]) for row in cursor.fetchall()]
            return {
                "source": self.source,
                "name": table_name,
                "found": True,
                "columnCount": len(columns),
                "columns": columns,
                "primaryKey": primary_key,
                "elapsed": round(time.monotonic() - started, 2),
            }
        except Exception as error:
            raise RuntimeError(
                f"{self.source} 查 {table_name} 失败：{sql_error(error)}"
                f"（耗时 {time.monotonic() - started:.1f} 秒）"
            ) from None
        finally:
            connection.close()

    # ---------- 写操作 ----------

    def table_columns(self, cursor, schema: str, table: str) -> list[str]:
        cursor.execute(
            """
            SELECT c.name AS column_name
            FROM sys.columns AS c
            JOIN sys.tables AS t ON t.object_id = c.object_id
            JOIN sys.schemas AS s ON s.schema_id = t.schema_id
            WHERE s.name = %s AND t.name = %s
            ORDER BY c.column_id
            """,
            (schema, table),
        )
        rows = cursor.fetchall()
        if not rows:
            raise ValueError(f"库里没有 {schema}.{table} 这张表")
        return [str(row["column_name"]) for row in rows]

    def table_row_count(self, cursor, schema: str, table: str) -> int:
        cursor.execute(
            """
            SELECT ISNULL(SUM(CASE WHEN p.index_id IN (0, 1) THEN p.rows ELSE 0 END), 0) AS row_count
            FROM sys.partitions AS p
            JOIN sys.tables AS t ON t.object_id = p.object_id
            JOIN sys.schemas AS s ON s.schema_id = t.schema_id
            WHERE s.name = %s AND t.name = %s
            """,
            (schema, table),
        )
        row = cursor.fetchone() or {}
        return int(row.get("row_count") or 0)

    @staticmethod
    def check_columns(known: list[str], columns: list[str], label: str) -> None:
        lowered = {item.lower() for item in known}
        unknown = [item for item in columns if item.lower() not in lowered]
        if unknown:
            raise ValueError(
                f"{label} 里没有这些列：{'、'.join(unknown)}；实际列：{'、'.join(known)}"
            )

    def table_insert(self, table: str, rows: list[dict], preview: bool = False) -> dict:
        schema, name = split_table(table)
        if not rows:
            raise ValueError("rows 不能为空")
        if len(rows) > MAX_INSERT_ROWS:
            raise ValueError(f"一次最多插入 {MAX_INSERT_ROWS} 行")
        columns = list(rows[0].keys())
        if not columns:
            raise ValueError("每行至少要有一列")
        for row in rows:
            if set(row.keys()) != set(columns):
                raise ValueError("所有行的列要一致")
        connection = self.connect()
        try:
            cursor = connection.cursor()
            known = self.table_columns(cursor, schema, name)
            self.check_columns(known, columns, f"表 {schema}.{name}")
            column_list = ", ".join(quote(item) for item in columns)
            placeholders = "(" + ", ".join(["%s"] * len(columns)) + ")"
            statement = (
                f"INSERT INTO {quote(schema)}.{quote(name)} ({column_list}) VALUES "
                + ", ".join([placeholders] * len(rows))
            )
            if preview:
                literal_rows = ", ".join(
                    "(" + ", ".join(sql_literal(row[item]) for item in columns) + ")" for row in rows
                )
                return {
                    "preview": True,
                    "executed": False,
                    "sql": f"INSERT INTO {quote(schema)}.{quote(name)} ({column_list}) VALUES {literal_rows}",
                    "rowCount": len(rows),
                }
            try:
                cursor.execute(statement, tuple(row[item] for row in rows for item in columns))
                affected = cursor.rowcount
                connection.commit()
            except Exception:
                connection.rollback()
                raise
            return {
                "source": self.source,
                "table": f"{schema}.{name}",
                "columns": columns,
                "rowCount": len(rows),
                "affectedRows": affected,
                "executed": True,
            }
        finally:
            connection.close()

    def table_update(self, table: str, values: dict, where: dict, preview: bool = False) -> dict:
        schema, name = split_table(table)
        if not values:
            raise ValueError("values 不能为空")
        if not where:
            raise ValueError("必须给 where 条件，避免全表更新；确实要全表更新请先用 preview 看语句")
        if len(where) > MAX_WHERE_COLUMNS:
            raise ValueError(f"where 条件最多 {MAX_WHERE_COLUMNS} 个")
        connection = self.connect()
        try:
            cursor = connection.cursor()
            known = self.table_columns(cursor, schema, name)
            self.check_columns(known, list(values.keys()), f"表 {schema}.{name}")
            self.check_columns(known, list(where.keys()), f"表 {schema}.{name}")
            rows = self.table_row_count(cursor, schema, name)
            set_clause = ", ".join(f"{quote(item)} = %s" for item in values)
            where_clause = " AND ".join(f"{quote(item)} = %s" for item in where)
            statement = f"UPDATE {quote(schema)}.{quote(name)} SET {set_clause} WHERE {where_clause}"
            if preview:
                literal_set = ", ".join(f"{quote(item)} = {sql_literal(value)}" for item, value in values.items())
                literal_where = " AND ".join(f"{quote(item)} = {sql_literal(value)}" for item, value in where.items())
                return {
                    "preview": True,
                    "executed": False,
                    "sql": f"UPDATE {quote(schema)}.{quote(name)} SET {literal_set} WHERE {literal_where}",
                    "tableRows": rows,
                }
            try:
                cursor.execute(statement, tuple(values.values()) + tuple(where.values()))
                affected = cursor.rowcount
                connection.commit()
            except Exception:
                connection.rollback()
                raise
            result = {
                "source": self.source,
                "table": f"{schema}.{name}",
                "affectedRows": affected,
                "executed": True,
            }
            if rows > 10_000_000:
                result["warning"] = f"表有 {rows} 行，where 条件要能走索引，否则会长时间持锁"
            return result
        finally:
            connection.close()

    def table_delete_sql(self, table: str, where: dict) -> dict:
        """只生成删除语句，不执行。删除由人工在客户端做。"""
        schema, name = split_table(table)
        connection = self.connect()
        try:
            cursor = connection.cursor()
            known = self.table_columns(cursor, schema, name)
            if where:
                self.check_columns(known, list(where.keys()), f"表 {schema}.{name}")
            rows = self.table_row_count(cursor, schema, name)
        finally:
            connection.close()
        if where:
            clause = " AND ".join(f"{quote(item)} = {sql_literal(value)}" for item, value in where.items())
            statement = f"DELETE FROM {quote(schema)}.{quote(name)} WHERE {clause}"
            warning = ""
        else:
            statement = f"DELETE FROM {quote(schema)}.{quote(name)}"
            warning = f"这条语句会删掉 {schema}.{name} 全部 {rows} 行，执行前再确认一次。"
        return {
            "source": self.source,
            "table": f"{schema}.{name}",
            "sql": statement,
            "executed": False,
            "note": "删除由人工在客户端执行，本工具不执行删除。",
            "warning": warning,
        }

    # ---------- 存储过程写操作 ----------

    def plant_folder(self) -> str:
        if not self.plant:
            raise ValueError(f"catalog 里没给 {self.source} 配 PLANT，过程快照不知道往哪放")
        return self.plant

    def _read_sql_file(self, sql_file: str) -> str:
        path = (ROOT / sql_file).resolve()
        if not path.is_relative_to(ROOT) or path.suffix.lower() != ".sql" or not path.is_file():
            raise ValueError("只接受工作区内的 .sql 文件")
        if path.is_relative_to((ROOT / "secrets").resolve()):
            raise ValueError("不读 secrets 目录下的文件")
        return path.read_text(encoding="utf-8")

    @staticmethod
    def _procedure_name_in_text(text: str) -> str:
        match = re.search(
            r"\bPROC(?:EDURE)?\s+(?:\[[^\]]+\]|[\w]+)\s*\.\s*(?:\[[^\]]+\]|[\w]+)",
            text,
            re.I,
        )
        if not match:
            return ""
        return match.group(0).split(".")[-1].strip().strip("[]").strip()

    def _check_procedure_text(self, text: str, procedure_name: str) -> list[str]:
        bare = procedure_name.split(".")[-1]
        if TRANSACTION_PATTERN.search(text):
            raise ValueError("过程里不能有显式事务（BEGIN/COMMIT/ROLLBACK TRANSACTION），按项目规则走 TRY/CATCH")
        if re.search(r"\bCREATE\s+OR\s+ALTER\b", text, re.I):
            raise ValueError("这个库是 SQL Server 2016 RTM，不支持 CREATE OR ALTER，文件里请写 CREATE 或 ALTER PROCEDURE")
        found = self._procedure_name_in_text(text)
        if not found:
            raise ValueError("文件里没找到 CREATE/ALTER PROCEDURE 语句")
        if found.lower() != bare.lower():
            raise ValueError(f"文件里定义的是 {found}，和要处理的 {bare} 不是同一个过程")
        warnings = []
        if not re.search(r"\bBEGIN\s+TRY\b", text, re.I):
            warnings.append("过程里没有 TRY/CATCH，异常会直接抛给调用方")
        return warnings

    def _swap_keyword(self, batches: list[str], mode: str) -> list[str]:
        keyword = "CREATE" if mode == "create" else "ALTER"
        pattern = re.compile(r"\b(?:CREATE|ALTER)\s+(PROC(?:EDURE)?)\b", re.I)
        result = []
        replaced = False
        for batch in batches:
            if not replaced:
                batch, count = pattern.subn(f"{keyword} \\1", batch, count=1)
                replaced = count > 0
            result.append(batch)
        if not replaced:
            raise ValueError("文件里没找到 CREATE/ALTER PROCEDURE 语句")
        return result

    @staticmethod
    def _drain(cursor) -> None:
        while cursor.description:
            cursor.fetchall()

    def _parse_only(self, cursor, batches: list[str]) -> None:
        cursor.execute("SET PARSEONLY ON")
        try:
            for batch in batches:
                cursor.execute(batch)
                self._drain(cursor)
        finally:
            cursor.execute("SET PARSEONLY OFF")
            self._drain(cursor)

    def _live_definition(self, cursor, procedure_name: str) -> str | None:
        cursor.execute(
            "SELECT OBJECT_DEFINITION(OBJECT_ID(%s)) AS definition",
            (procedure_name,),
        )
        row = cursor.fetchone() or {}
        definition = row.get("definition")
        return None if definition is None else definition

    def _procedure_exists(self, cursor, procedure_name: str) -> bool:
        cursor.execute("SELECT OBJECT_ID(%s) AS object_id", (procedure_name,))
        row = cursor.fetchone() or {}
        return row.get("object_id") is not None

    def _procedure_meta(self, cursor, procedure_name: str) -> str:
        cursor.execute(
            "SELECT CONVERT(varchar(64), modify_date, 121) AS modify_date "
            "FROM sys.objects WHERE object_id = OBJECT_ID(%s)",
            (procedure_name,),
        )
        row = cursor.fetchone() or {}
        return str(row.get("modify_date") or "")

    def _snapshot_entry(self, plant: str, name: str) -> tuple[str, dict]:
        """按当前库源找本地过程快照条目。同名但来源不同的另存成 名称__库源。"""
        from server import procedure_store

        procedures = procedure_store.load_index(plant).get("procedures") or {}
        entry = procedures.get(name)
        if isinstance(entry, dict) and str(entry.get("source") or "") == self.source:
            return name, entry
        alt = procedures.get(f"{name}__{self.source}")
        if isinstance(alt, dict):
            return f"{name}__{self.source}", alt
        return name, entry if isinstance(entry, dict) else {}

    # ---------- 过程落盘位置 ----------

    def proc_folder(self) -> Path:
        """过程读取位置，和 ops-proc-read 技能一致：var/procs/{MCP名}/。"""
        return ROOT / "var" / "procs" / self.source

    def proc_file(self, name: str) -> Path:
        return self.proc_folder() / f"{name}.sql"

    def _baseline_path(self) -> Path:
        return self.proc_folder() / "_baseline.json"

    def _load_baseline(self) -> dict:
        path = self._baseline_path()
        if not path.is_file():
            return {}
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            return {}
        return data if isinstance(data, dict) else {}

    def _save_baseline(self, name: str, entry: dict) -> None:
        path = self._baseline_path()
        path.parent.mkdir(parents=True, exist_ok=True)
        data = self._load_baseline()
        data[name] = entry
        path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    def _baseline(self, name: str) -> str:
        """修改前版本的哈希：先看本库拉取记录，再看 library 快照里的同源条目。"""
        record = self._load_baseline().get(name)
        if isinstance(record, dict) and record.get("sha256"):
            return str(record["sha256"])
        if not self.plant:
            return ""
        _, entry = self._snapshot_entry(self.plant, name)
        return str(entry.get("sha256") or "")

    def _write_proc_file(self, name: str, definition: str) -> Path:
        """把库里现网定义落到 var/procs/{MCP名}/{过程名}.sql。"""
        target = self.proc_file(name)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(normalize_sql(definition), encoding="utf-8", newline="\n")
        return target

    def procedure_pull(self, name: str) -> dict:
        """从库里拉过程定义到本地文件。看过程正文只能走这个工具，再用 Read/Grep 看文件。"""
        procedure_name = validate_procedure(name)
        bare = procedure_name.split(".")[-1]
        connection = self.connect()
        try:
            cursor = connection.cursor()
            definition = self._live_definition(cursor, procedure_name)
            if definition is None:
                return {
                    "source": self.source,
                    "name": procedure_name,
                    "found": False,
                    "message": f"库里没有 {procedure_name} 这个存储过程，或没有查看权限。",
                }
            meta = self._procedure_meta(cursor, procedure_name)
        finally:
            connection.close()
        target = self._write_proc_file(bare, definition)
        text = target.read_text(encoding="utf-8")
        record = {
            "sha256": sha256_text(text),
            "pulledAt": datetime.now().astimezone().isoformat(timespec="seconds"),
            "dbModifiedAt": meta,
        }
        self._save_baseline(bare, record)
        return {
            "source": self.source,
            "name": procedure_name,
            "found": True,
            "path": target.relative_to(ROOT).as_posix(),
            "sha256": record["sha256"],
            "size": len(text.encode("utf-8")),
            "pulledAt": record["pulledAt"],
            "dbModifiedAt": meta,
            "note": "已落到本地文件，用 Read/Grep 看文件，不要把正文贴进对话。",
        }

    def procedure_create(self, name: str, sql_file: str) -> dict:
        """按工作区里的 .sql 文件在库里新建过程，成功后把现网版本拉回本地文件。"""
        procedure_name = validate_procedure(name)
        bare = procedure_name.split(".")[-1]
        text = self._read_sql_file(sql_file)
        warnings = self._check_procedure_text(text, procedure_name)
        batches = split_batches(text)
        if not batches:
            raise ValueError("文件里没有可执行的语句")
        connection = self.connect()
        try:
            cursor = connection.cursor()
            if self._procedure_exists(cursor, procedure_name):
                raise ValueError(f"库里已经有 {procedure_name}，要改用 procedure_update")
            batches = self._swap_keyword(batches, "create")
            self._parse_only(cursor, batches)
            for batch in batches:
                cursor.execute(batch)
                self._drain(cursor)
            connection.commit()
            definition = self._live_definition(cursor, procedure_name) or ""
            meta = self._procedure_meta(cursor, procedure_name)
        except Exception:
            try:
                connection.rollback()
            except Exception:
                pass
            raise
        finally:
            connection.close()
        target = self._write_proc_file(bare, definition)
        record = {
            "sha256": sha256_text(definition),
            "pulledAt": datetime.now().astimezone().isoformat(timespec="seconds"),
            "dbModifiedAt": meta,
        }
        self._save_baseline(bare, record)
        return {
            "source": self.source,
            "name": procedure_name,
            "created": True,
            "path": target.relative_to(ROOT).as_posix(),
            "sha256": record["sha256"],
            "dbModifiedAt": meta,
            "warnings": warnings,
        }

    def procedure_update(self, name: str, sql_file: str = "") -> dict:
        """更新过程。更新前校验本地修改前版本与库里现网版本一致，不一致直接拒绝。"""
        procedure_name = validate_procedure(name)
        bare = procedure_name.split(".")[-1]
        baseline = self._baseline(bare)
        if not baseline:
            raise ValueError(f"本地没有 {bare} 的修改前版本，先用 procedure_pull 拉一份再改")
        target = sql_file.strip() or self.proc_file(bare).relative_to(ROOT).as_posix()
        text = self._read_sql_file(target)
        warnings = self._check_procedure_text(text, procedure_name)
        batches = split_batches(text)
        if not batches:
            raise ValueError("文件里没有可执行的语句")
        connection = self.connect()
        try:
            cursor = connection.cursor()
            live = self._live_definition(cursor, procedure_name)
            if live is None:
                raise ValueError(f"库里没有 {procedure_name}，要建请用 procedure_create")
            live_sha = sha256_text(live)
            if live_sha != baseline:
                raise RuntimeError(
                    "库里版本和本地修改前版本不一致，拒绝更新。\n"
                    f"本地修改前 sha256：{baseline}\n"
                    f"库里现网 sha256：{live_sha}\n"
                    "库里有人改过这个过程，或本地版本没同步。先 procedure_pull 拉现网版本比对，确认后再改。"
                )
            batches = self._swap_keyword(batches, "update")
            self._parse_only(cursor, batches)
            for batch in batches:
                cursor.execute(batch)
                self._drain(cursor)
            connection.commit()
            definition = self._live_definition(cursor, procedure_name) or ""
            meta = self._procedure_meta(cursor, procedure_name)
        except Exception:
            try:
                connection.rollback()
            except Exception:
                pass
            raise
        finally:
            connection.close()
        target_path = self._write_proc_file(bare, definition)
        record = {
            "sha256": sha256_text(definition),
            "pulledAt": datetime.now().astimezone().isoformat(timespec="seconds"),
            "dbModifiedAt": meta,
        }
        self._save_baseline(bare, record)
        return {
            "source": self.source,
            "name": procedure_name,
            "updated": True,
            "baselineSha256": baseline,
            "liveSha256Before": live_sha,
            "sha256": record["sha256"],
            "path": target_path.relative_to(ROOT).as_posix(),
            "dbModifiedAt": meta,
            "warnings": warnings,
        }

    def execute(self, name: str, parameters: dict[str, Any]) -> dict:
        procedure_name = validate_procedure(name)
        if any(not PARAMETER_PATTERN.fullmatch(key) for key in parameters):
            raise ValueError("存储过程参数名不合法")
        connection = self.connect()
        try:
            cursor = connection.cursor()
            # 执行类工具绝不自动重试，避免网络故障导致重复业务写入。
            cursor.callproc(procedure_name, parameters)
            results = []
            while True:
                if cursor.description:
                    results.append(self.result_set(cursor, MAX_ROWS))
                if not cursor.nextset():
                    break
            connection.commit()
            return {"source": self.source, "name": procedure_name, "resultSets": results}
        except Exception:
            try:
                connection.rollback()
            except Exception:
                pass
            raise
        finally:
            connection.close()


def create_server(database: MesDatabase) -> FastMCP:
    read_only = ToolAnnotations(readOnlyHint=True)
    server = FastMCP(database.source, log_level="WARNING")

    if database.allows("query"):
        @server.tool(description=f"在 {database.scope} 执行一条只读 SELECT 查询，支持 CTE；默认最多返回 200 行，单个值超过 4000 字符会截断并标注。", annotations=read_only)
        def query(sql: str, limit: int = 200) -> dict:
            return database.query(sql, limit)

        @server.tool(description=f"列出 {database.scope} 的表名和行数；prefix 只做前缀过滤，按行数从大到小返回。", annotations=read_only)
        def list_tables(prefix: str = "", limit: int = 200) -> dict:
            return database.list_tables(prefix, limit)

        @server.tool(description=f"查看 {database.scope} 一张表的字段、类型、可空、默认值和主键。name 写成 表名 或 dbo.表名。", annotations=read_only)
        def describe_table(name: str) -> dict:
            return database.describe_table(name)

    if database.allows("execute"):
        @server.tool(description=f"在 {database.scope} 执行一个存储过程。parameters 使用参数名到参数值的 JSON 对象；该操作可能写入业务数据。")
        def execute(name: str, parameters: dict[str, Any] = {}) -> dict:
            return database.execute(name, parameters)

    write = ToolAnnotations(readOnlyHint=False, destructiveHint=True, openWorldHint=False)

    if database.allows("write"):
        @server.tool(description=f"在 {database.scope} 往表里插入数据（INSERT）。rows 是列名到值的字典列表，所有行的列要一致，最多 {MAX_INSERT_ROWS} 行。preview=True 只返回 SQL 不执行。", annotations=write)
        def table_insert(table: str, rows: list[dict], preview: bool = False) -> dict:
            return database.table_insert(table, rows, preview)

        @server.tool(description=f"在 {database.scope} 更新表数据（UPDATE）。values 是要改的列，where 是条件（必须给，避免全表更新）。preview=True 只返回 SQL 不执行。", annotations=write)
        def table_update(table: str, values: dict, where: dict, preview: bool = False) -> dict:
            return database.table_update(table, values, where, preview)

        @server.tool(description=f"生成 {database.scope} 的 DELETE 语句交给人工执行，本工具不执行删除。table 是表名，where 是条件；不给条件会删整表，语句里会带警告。", annotations=read_only)
        def table_delete_sql(table: str, where: dict = {}) -> dict:
            return database.table_delete_sql(table, where)

    if database.allows("procpull"):
        @server.tool(description=(
            f"从 {database.scope} 拉取存储过程到本地文件 var/procs/{database.source}/{{过程名}}.sql。"
            "看过程正文的唯一路径：先找到对应的功能（功能目录里引用的过程名），再拉到这里，用 Read/Grep 看文件；"
            "没有直接返回过程正文的工具，也不要把正文贴进对话。"
        ), annotations=write)
        def procedure_pull(name: str) -> dict:
            return database.procedure_pull(name)

    if database.allows("procwrite"):
        @server.tool(description=(
            f"按工作区里的 .sql 文件在 {database.scope} 新建存储过程，成功后把现网版本拉回本地文件。"
            "文件里的过程名要和 name 一致。"
        ), annotations=write)
        def procedure_create(name: str, sql_file: str) -> dict:
            return database.procedure_create(name, sql_file)

        @server.tool(description=(
            f"更新 {database.scope} 的存储过程。更新前先校验本地修改前版本与库里现网版本一致，不一致直接拒绝；"
            f"更新到库成功后才覆盖本地版本。sql_file 不传就用 var/procs/{database.source}/{{过程名}}.sql。"
        ), annotations=write)
        def procedure_update(name: str, sql_file: str = "") -> dict:
            return database.procedure_update(name, sql_file)

    return server


def main() -> None:
    sources = sorted(path.name for path in CATALOG.iterdir() if path.is_file() and SOURCE_PATTERN.fullmatch(path.name))
    parser = argparse.ArgumentParser(description="OrBit 单库 MCP 服务")
    parser.add_argument("--source", required=True, choices=sources)
    parser.add_argument("--read-only", action="store_true")
    args = parser.parse_args()
    create_server(MesDatabase(args.source, read_only=args.read_only)).run(transport="stdio")


if __name__ == "__main__":
    main()
