"""Local-only SQL Server procedure development via Windows authentication."""
from __future__ import annotations

import hashlib
import json
import locale
import re
import subprocess
import sys
import tempfile
from datetime import datetime, timezone
from difflib import unified_diff
from pathlib import Path
from uuid import uuid4

from mcp.server.fastmcp import FastMCP

ROOT = Path(__file__).resolve().parents[1]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from db.procedure_rules import check_procedures

DATABASE = "orbit_jiban_local"
server = FastMCP("orbit-local-sql", log_level="WARNING")

IDENTIFIER = r"(?:\[[^\]\r\n]+\]|[A-Za-z_][\w@$#]*)"
PROCEDURE_HEADER = re.compile(
    rf"\s*(?:(?:--[^\n]*(?:\n|$)|/\*.*?\*/)\s*)*"
    rf"(?:(?P<create>CREATE)(?:\s+OR\s+ALTER)?|ALTER)\s+PROC(?:EDURE)?\b\s*"
    rf"(?:(?P<schema>{IDENTIFIER})\s*\.\s*)?(?P<name>{IDENTIFIER})"
    r"(?=\s|\(|;|$)", re.IGNORECASE | re.DOTALL,
)


def source_file(path: str) -> Path:
    requested = Path(path)
    file = ROOT / requested
    if not file.is_relative_to(ROOT) or ".." in requested.parts:
        raise ValueError("SQL 路径必须在当前仓库内")
    parts = file.relative_to(ROOT).parts
    if len(parts) != 4 or parts[0] != "library" or file.suffix.lower() != ".sql":
        raise ValueError("使用 library/库/_procedures/过程名.sql 或对应的仓库内绝对路径")
    if file.resolve() != file or not file.parent.is_dir():
        raise ValueError("存储过程目录必须已存在，且路径不能指向其他位置")
    return file


def procedure_name(sql: str, file: Path, *, creating: bool = False) -> str:
    header = PROCEDURE_HEADER.match(sql)
    if not header:
        raise ValueError("源码开头需要有存储过程定义")
    if creating and not header["create"]:
        raise ValueError("新增源码使用 CREATE PROCEDURE 或 CREATE OR ALTER PROCEDURE")
    name = header["name"].strip("[]")
    if name.casefold() != file.stem.casefold():
        raise ValueError("过程名必须与 SQL 文件名一致")
    return (header["schema"] or "dbo").strip("[]").casefold() + "." + name.casefold()


@server.tool()
def edit_procedure_source(path: str, old_text: str, new_text: str, apply: bool = False) -> dict:
    """Replace one exact, unique block in library/plant/_procedures/name.sql. Preview the diff by default; apply=true edits the same source file. Does not deploy SQL."""
    file = source_file(path)
    raw = file.read_bytes()
    sql = raw.decode("utf-8-sig")
    newline = re.search(r"\r\n|\n|\r", sql)
    ending = newline.group() if newline else "\n"
    # Preserve the existing file's line endings outside the edited block.
    old = re.sub(r"\r\n|\n|\r", lambda _: ending, old_text)
    new = re.sub(r"\r\n|\n|\r", lambda _: ending, new_text)
    if not old or sql.count(old) != 1:
        raise ValueError("旧片段必须原样且只出现一次，请补上相邻代码消除歧义")
    updated = sql.replace(old, new, 1)
    if procedure_name(sql, file) != procedure_name(updated, file):
        raise ValueError("修改前后的过程名和架构必须相同")
    label = file.relative_to(ROOT).as_posix()
    diff = "\n".join(unified_diff(sql.splitlines(), updated.splitlines(), f"a/{label}", f"b/{label}", n=2, lineterm=""))
    if apply and updated != sql:
        encoding = "utf-8-sig" if raw.startswith(b"\xef\xbb\xbf") else "utf-8"
        with tempfile.NamedTemporaryFile(dir=file.parent, delete=False) as stream:
            temp = Path(stream.name)
            stream.write(updated.encode(encoding))
        try:
            if file.read_bytes() != raw:
                raise ValueError("文件已被其他操作修改，请重新读取再编辑")
            temp.replace(file)
        finally:
            temp.unlink(missing_ok=True)
    return {"path": label, "saved": apply and updated != sql, "diff": diff}


@server.tool()
def add_procedure_source(path: str, sql: str, apply: bool = False) -> dict:
    """Preview or add a procedure's source file in library/plant/_procedures/. Use CREATE or CREATE OR ALTER. apply=true saves it; never deploys or overwrites existing source."""
    file = source_file(path)
    name = procedure_name(sql, file, creating=True)
    for candidate in file.parent.parent.glob("*/*.sql"):
        if candidate.stem.casefold() == file.stem.casefold():
            raise ValueError(f"同库已有同名源码，请先核对 {candidate.relative_to(ROOT).as_posix()}")
    label = file.relative_to(ROOT).as_posix()
    diff = "\n".join(unified_diff([], sql.splitlines(), "/dev/null", f"b/{label}", lineterm=""))
    if apply:
        with file.open("x", encoding="utf-8", newline="") as stream:
            stream.write(sql if sql.endswith("\n") else sql + "\n")
    return {"path": label, "procedure": name, "saved": apply, "diff": diff}


def decode_sqlcmd_output(data: bytes) -> str:
    try:
        return data.decode("utf-8-sig")
    except UnicodeDecodeError:
        # 旧版 Windows sqlcmd 的诊断可能仍使用系统代码页。
        return data.decode(locale.getencoding(), errors="replace")


def run_sql(sql: str, database: str = "master") -> str:
    if database not in ("master", DATABASE):
        raise ValueError("只允许访问固定的本机开发库")
    with tempfile.TemporaryDirectory(prefix="orbit-local-sql-") as folder:
        path = Path(folder) / "input.sql"
        path.write_text(sql, encoding="utf-8")
        result = subprocess.run(
            ["sqlcmd", "-X1", "-x", "-S", "lpc:.", "-E", "-d", database, "-b", "-l", "5", "-f", "65001", "-i", str(path)],
            capture_output=True, timeout=60,
        )
    output = "\n".join(filter(None, (
        decode_sqlcmd_output(result.stdout).strip(),
        decode_sqlcmd_output(result.stderr).strip(),
    )))
    if result.returncode:
        raise RuntimeError(output or f"sqlcmd exit {result.returncode}")
    return output


@server.tool()
def create_local_database() -> str:
    """Create the fixed local development database; never connects to a network host."""
    return run_sql("IF DB_ID(N'orbit_jiban_local') IS NULL CREATE DATABASE [orbit_jiban_local];")


@server.tool()
def list_local_procedures() -> str:
    """List procedure names in the fixed local development database."""
    return run_sql("SET NOCOUNT ON; SELECT s.name AS schema_name, p.name FROM sys.procedures p JOIN sys.schemas s ON p.schema_id=s.schema_id ORDER BY s.name,p.name;", DATABASE)


def read_procedure(path: str) -> tuple[str, str, bytes]:
    file = (ROOT / path).resolve()
    if not (file.is_relative_to(ROOT / "tasks") or file.is_relative_to(ROOT / "library" / "jiban")) or file.suffix.lower() != ".sql" or not file.is_file():
        raise ValueError("仅允许 tasks 或 library/jiban 下的 SQL 文件")
    raw = file.read_bytes()
    sql = raw.decode("utf-8-sig")
    # Only the CREATE batch is accepted: no preamble statements or trailing GO batches.
    match = re.search(r"(?im)^\s*CREATE\s+PROCEDURE\s*(?:\[?dbo\]?\s*\.\s*)?\[?([A-Za-z_][\w]*)\]?", sql)
    if not match:
        raise ValueError("未找到 CREATE PROCEDURE")
    prefix = sql[:match.start()]
    prefix = re.sub(r"/\*.*?\*/|--[^\r\n]*", "", prefix, flags=re.S)
    if prefix.strip():
        raise ValueError("过程定义前包含其他 SQL，需人工核对")
    body = re.sub(r"(?im)^\s*GO\s*(?:--[^\r\n]*)?\s*\Z", "", sql[match.start():])
    if re.search(r"(?im)^\s*GO(?:\s+\d+)?\s*(?:--[^\r\n]*)?$", body):
        raise ValueError("包含 GO 批次，需人工核对")
    return match.group(1), body, raw


@server.tool()
def create_local_procedure(path: str) -> str:
    """Create a new local procedure from a SQL file; never overwrites an existing procedure."""
    name, body, raw = read_procedure(path)
    check_procedures(raw.decode("utf-8-sig"), path, required_name=f"dbo.{name}")
    run_sql(body, DATABASE)
    return f"created dbo.{name} sha256={hashlib.sha256(raw).hexdigest()}"


def database_definition(name: str) -> str:
    query = f"SET NOCOUNT ON; SELECT CONVERT(varchar(max), CONVERT(varbinary(max), OBJECT_DEFINITION(OBJECT_ID(N'dbo.{name}', N'P'))), 2);"
    result = subprocess.run(["sqlcmd", "-X1", "-x", "-S", "lpc:.", "-E", "-d", DATABASE, "-b", "-l", "5", "-y", "0", "-w", "65535", "-Q", query], capture_output=True, timeout=60)
    encoded = b"".join(result.stdout.split())
    if result.returncode:
        message = decode_sqlcmd_output(result.stderr or result.stdout).strip()
        raise ValueError(f"无法读取原定义，未执行修改：{message or f'sqlcmd exit {result.returncode}'}")
    if not encoded or encoded == b"NULL":
        raise ValueError("过程不存在或无法读取原定义，未执行修改")
    try:
        return bytes.fromhex(encoded.decode("ascii")).decode("utf-16le")
    except (ValueError, UnicodeError) as exc:
        raise ValueError("无法完整读取原定义，未执行修改") from exc


@server.tool()
def update_local_procedure(path: str) -> dict:
    """Update a local dbo procedure, back it up and return a reference for the browser comparison."""
    name, body, raw = read_procedure(path)
    check_procedures(raw.decode("utf-8-sig"), path, required_name=f"dbo.{name}")
    previous = database_definition(name)
    backup_dir = ROOT / "tasks/workbench/dev/local-jiban-import/backups"
    backup_dir.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    backup = backup_dir / f"{name}-{stamp}.sql"
    backup.write_text(previous, encoding="utf-8")
    altered = re.sub(r"(?i)\bCREATE\s+PROCEDURE\b", "ALTER PROCEDURE", body, count=1)
    run_sql(altered, DATABASE)
    diff_id = uuid4().hex
    diff_dir = ROOT / "var/procedure-diffs"
    diff_dir.mkdir(parents=True, exist_ok=True)
    comparison = {"procedure": f"dbo.{name}", "database": DATABASE,
                  "before": previous, "after": database_definition(name)}
    (diff_dir / f"{diff_id}.json").write_text(json.dumps(comparison, ensure_ascii=False), encoding="utf-8")
    return {"procedure": f"dbo.{name}", "database": DATABASE, "procedureDiffId": diff_id,
            "backup": backup.relative_to(ROOT).as_posix(), "sha256": hashlib.sha256(raw).hexdigest()}


if __name__ == "__main__":
    server.run(transport="stdio")
