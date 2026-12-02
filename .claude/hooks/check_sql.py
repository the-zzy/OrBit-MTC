"""PreToolUse hook：MCP 只读查询的自动体检。

上周实际踩的坑（184 条工具报错里 SQL 相关的 65 条）：
- 52 次列名靠猜（`Invalid column name 'IsActivity'` / `'PluginId'` / `'name'` …）。
- 5 次聚合里套子查询（SQL Server 130）。
- 5 次拿 `query` 去跑存储过程。
- 5 次语法/对象不存在。

这里在 `mcp__*__query` 执行前拦一次：
1. 静态红线：多语句、写操作、聚合套子查询、前导通配符、裸 TOP、P0 表裸查、P0 表全量排序。
2. 列名核对：先把 SQL 里引用的表结构取出来（本地缓存优先），把疑似列名的标识符
   和真实列名比对，对不上就报「这个表没有 X 列，真实列有 …」，并给相近列名建议。

拿不准（CTE、派生表、解析不出来、库连不上）一律放行，不误伤。
退出码 2 = 阻断，stderr 回喂给模型当原因。
"""

from __future__ import annotations

import difflib
import json
import re
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]  # .claude/hooks/ → 仓库根
sys.path.insert(0, str(ROOT / "scripts"))

CACHE_DIR = ROOT / "var" / "schema"
CACHE_TTL = 12 * 3600
CACHE_VERSION = 2
CONNECT_TIMEOUT = 6
QUERY_TIMEOUT = 10
MAX_UNKNOWN = 8  # 疑似列名超过这个数 → 认为解析失败，放行

# 规则：P0 禁止直查（.claude/rules/sql-query-safety.md）
P0_TABLES = {
    "datachainassembly", "datachain", "datachainmove", "lot", "testresultitem",
    "writedatatest", "testresultsub", "moitemlot", "material_poolhistory",
    "lotfirstmove", "interface_callapiservicelog", "t_download_log", "xml_test",
}

SQL_KEYWORDS = {
    "select", "from", "where", "and", "or", "not", "null", "is", "in", "exists",
    "like", "between", "case", "when", "then", "else", "end", "join", "inner",
    "left", "right", "full", "outer", "cross", "on", "as", "group", "by", "order",
    "having", "top", "distinct", "union", "all", "asc", "desc", "offset", "fetch",
    "with", "into", "values", "insert", "update", "delete", "merge", "exec",
    "execute", "declare", "set", "begin", "commit", "rollback", "if", "else",
    "while", "create", "alter", "drop", "truncate", "grant", "revoke", "deny",
    "rowcount", "nolock", "readpast", "readcommitted", "updlock", "xlock",
    "getdate", "sysdate", "current_timestamp", "newid", "isnull", "nullif",
    "count", "sum", "avg", "min", "max", "coalesce", "cast", "convert",
    "dense_rank", "row_number", "rank", "try_cast", "try_convert", "iif",
    "replicate", "stuff", "forxml", "path", "ltrim", "rtrim", "trim", "substring",
    "len", "upper", "lower", "replace", "concat", "str", "datepart",
    "eomonth", "dateadd", "datediff", "row", "over", "partition", "unpivot",
    "pivot", "apply", "each", "within", "grouping", "tablesample", "option",
    "recompile", "force", "matched",
    # 杂项
    "for", "xml", "raw", "value", "first", "last", "only", "some", "any", "all",
    "at", "identity", "inserted", "deleted", "rowsecurity", "output", "returns",
    "table", "view", "procedure", "function", "trigger", "database", "schema",
    # 日期部分
    "day", "month", "year", "hour", "minute", "second", "week", "quarter",
    "dayofyear", "dayofweek", "weekday", "millisecond", "microsecond",
    "nanosecond", "tzoffset", "iso_week", "sw", "ew", "week", "doy", "dy",
    # 类型名不在这里：CAST(x AS int) / AS date 里的类型名由 AS 别名规则兜住，
    # 放进来反而会让同名的列（如 SysText.Text）永远查不出问题
}

# 表名后面跟这些词时，那不是别名
NOT_ALIAS = {
    "join", "on", "where", "group", "order", "having", "union", "inner", "left",
    "right", "full", "cross", "outer", "apply", "and", "or", "select", "into",
    "values", "set", "option", "pivot", "unpivot", "with", "using", "for",
    "except", "intersect", "as", "desc", "asc", "left", "outer",
}

WRITE_WORDS = re.compile(
    r"(?is)\b(insert|update|delete|merge|drop|alter|create|truncate|exec|execute|"
    r"grant|revoke|deny|backup|restore|bulk)\b"
)
IDENT = re.compile(r"[^\W\d]\w*", re.UNICODE)
ALIAS_AS = re.compile(r"(?is)\bas\s+\[?(\w+)\]?")
ALIAS_AFTER_PAREN = re.compile(r"(?is)\)\s+(?:as\s+)?\[?(\w+)\]?(?![\w(])")
ALIAS_COLS = re.compile(r"(?is)\)\s*\[?(\w+)\]?\s*\(([^)]*)\)")
LIKE_LEADING = re.compile(r"(?is)\blike\s+N?'%")
TOP_NO_ORDER = re.compile(r"(?is)\btop\s*\(?\s*\d+\s*\)?")
AGG = re.compile(r"(?is)\b(sum|count|avg|min|max)\s*\(")
REF_HEAD = re.compile(r"(?is)\b(?:from|join)\s+")
QUALIFIED_COL = re.compile(r"(?is)([^\W\d]\w*)\s*\.\s*\[?(\w+)\]?")

# INFORMATION_SCHEMA 常见视图的列（不查库，直接内置）
IS_COLUMNS = {
    "tables": {
        "table_catalog", "table_schema", "table_name", "table_type", "table_guid",
        "table_privileges", "table_owner", "check_option", "is_insertable_into",
        "is_updatable", "is_triggered_at", "is_temporary",
    },
    "columns": {
        "table_catalog", "table_schema", "table_name", "column_name", "ordinal_position",
        "column_default", "is_nullable", "data_type", "character_maximum_length",
        "character_octet_length", "numeric_precision", "numeric_precision_radix",
        "numeric_scale", "datetime_precision", "character_set_catalog",
        "character_set_schema", "character_set_name", "collation_catalog",
        "collation_schema", "collation_name", "domain_catalog", "domain_schema",
        "domain_name", "udt_catalog", "udt_schema", "udt_name", "scope_catalog",
        "scope_schema", "scope_name", "maximum_cardinality", "is_identity",
        "identity_generation", "identity_start", "identity_increment", "is_rowguid",
        "is_filtered", "filter_definition", "is_sparse", "is_system_verified",
    },
    "views": {
        "table_catalog", "table_schema", "table_name", "view_definition", "check_option",
        "is_updatable", "is_system_verified", "is_insertable_into",
    },
}


def fail(message: str) -> int:
    sys.stderr.buffer.write(message.encode("utf-8"))
    return 2


# SQL Server 保留字：拿来当别名/CTE 名会报 Incorrect syntax near the keyword
RESERVED = {
    "plan", "file", "text", "order", "group", "table", "view", "procedure",
    "function", "trigger", "database", "index", "check", "constraint",
    "default", "delete", "insert", "update", "exec", "execute", "from",
    "where", "into", "values", "begin", "end", "break", "continue", "goto",
    "return", "waitfor", "while", "if", "else", "case", "when", "then",
    "with", "pivot", "unpivot", "outer", "apply", "over", "row", "rows",
    "alter", "and", "any", "as", "asc", "authorization", "backup", "between",
    "browse", "bulk", "by", "cascade", "catch", "char", "checkpoint", "close",
    "clustered", "coalesce", "collate", "column", "commit", "compute",
    "contains", "convert", "create", "cross", "current", "cursor",
    "deallocate", "declare", "deny", "desc", "distinct", "distributed",
    "double", "drop", "dump", "escape", "except", "exists", "exit", "external",
    "fetch", "fillfactor", "for", "foreign", "freetext", "freetexttable",
    "full", "grant", "having", "holdlock", "identity", "identitycol",
    "identity_insert", "in", "inner", "intersect", "is", "join", "kill",
    "left", "like", "lineno", "load", "merge", "national", "nocheck",
    "nonclustered", "not", "null", "nullif", "of", "off", "on", "open",
    "option", "or", "percent", "precision", "primary", "print", "proc",
    "public", "raiserror", "read", "readtext", "reconfigure", "references",
    "replication", "restore", "restrict", "revert", "revoke", "right",
    "rollback", "rowcount", "rowguidcol", "rule", "save", "schema",
    "securityaudit", "select", "session_user", "set", "setuser", "shutdown",
    "some", "statistics", "system_user", "tablesample", "textsize", "to",
    "top", "tran", "transaction", "truncate", "tsequal", "union", "unique",
    "updatetext", "use", "user", "varying", "when", "within", "writetext",
}
CTE_NAME = re.compile(r"(?is)\bwith\s+\[?(\w+)\]?\s+as\s*\(")
# CAST(x AS <类型>) 里的类型名不算别名
TYPE_NAMES = {
    "varchar", "nvarchar", "char", "nchar", "text", "ntext", "int", "integer",
    "bigint", "smallint", "tinyint", "bit", "decimal", "numeric", "float",
    "real", "money", "smallmoney", "date", "datetime", "datetime2",
    "smalldatetime", "time", "uniqueidentifier", "xml", "binary", "varbinary",
    "image", "sql_variant", "max",
}


# ---------- 环境与表结构 ----------

def env_of(tool_name: str) -> str:
    m = re.match(r"^mcp__([a-z0-9\-]+)__", tool_name)
    return m.group(1) if m else ""


def catalog_db(env: str) -> str:
    path = ROOT / "db" / "catalog" / env
    if not path.exists():
        return ""
    values = {}
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        k, v = line.split("=", 1)
        values[k.strip()] = v.strip().strip("'\"")
    return values.get("DB", "") or values.get("DATABASE", "")


_CONN_CACHE: dict[str, object] = {}


def connect(env: str):
    try:
        import pymssql
        from secret_env import load_env
    except Exception:
        return None
    creds = load_env(env)
    host = creds.get("DB_HOST", "")
    database = catalog_db(env)
    if not host or not database:
        return None
    if env in _CONN_CACHE:
        return _CONN_CACHE[env]
    try:
        _CONN_CACHE[env] = pymssql.connect(
            server=host,
            port=int(creds.get("DB_PORT") or 1433),
            user=creds.get("DB_USER", ""),
            password=creds.get("DB_PASSWORD", ""),
            database=database,
            login_timeout=CONNECT_TIMEOUT,
            timeout=QUERY_TIMEOUT,
            autocommit=True,
        )
        return _CONN_CACHE[env]
    except Exception:
        return None


def cache_path(env: str, schema: str, table: str) -> Path:
    return CACHE_DIR / env / f"{schema}.{table}.json"


def fetch_table_info(env: str, schema: str, table: str) -> dict | None:
    """取表结构 + 行数 + 体积。先看本地缓存。"""
    cpath = cache_path(env, schema, table)
    if cpath.exists():
        try:
            data = json.loads(cpath.read_text(encoding="utf-8"))
            if data.get("v") == CACHE_VERSION and time.time() - data.get("fetchedAt", 0) < CACHE_TTL:
                return data
        except Exception:
            pass

    if schema == "information_schema":
        cols = IS_COLUMNS.get(table.lower())
        if not cols:
            return None
        info = {"columns": sorted(cols), "rows": 0, "mb": 0.0, "fetchedAt": time.time(),
                "system": True, "v": CACHE_VERSION}
        try:
            cpath.parent.mkdir(parents=True, exist_ok=True)
            cpath.write_text(json.dumps(info, ensure_ascii=False), encoding="utf-8")
        except OSError:
            pass
        return info

    conn = connect(env)
    if conn is None:
        return None
    try:
        cur = conn.cursor()
        if schema == "sys":
            # 系统目录视图不在 sys.columns 里，用零行取列名
            try:
                cur.execute(f"SELECT * FROM sys.{table} WHERE 1 = 0")
                columns = [d[0] for d in (cur.description or [])]
            except Exception:
                columns = []
            info = {"columns": columns, "rows": 0, "mb": 0.0,
                    "fetchedAt": time.time(), "system": True}
            if not columns:
                info["missing"] = True
        else:
            cur.execute(
                "SELECT c.COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS c "
                "WHERE c.TABLE_SCHEMA = %s AND c.TABLE_NAME = %s ORDER BY c.ORDINAL_POSITION",
                (schema, table),
            )
            columns = [str(r[0]) for r in cur.fetchall()]
            if not columns:
                info = {"columns": [], "rows": 0, "mb": 0.0,
                        "fetchedAt": time.time(), "missing": True}
            else:
                cur.execute(
                    "SELECT ISNULL((SELECT SUM(p.rows) FROM sys.partitions p "
                    "  WHERE p.object_id = OBJECT_ID(%s) AND p.index_id IN (0,1)),0), "
                    "ISNULL((SELECT SUM(a.total_pages) * 8.0 / 1024 FROM sys.partitions p "
                    "  JOIN sys.allocation_units a "
                    "    ON (a.type IN (1,3) AND a.container_id = p.hobt_id) "
                    "    OR (a.type = 2 AND a.container_id = p.partition_id) "
                    "  WHERE p.object_id = OBJECT_ID(%s) AND p.index_id IN (0,1)),0)",
                    (f"{schema}.{table}", f"{schema}.{table}"),
                )
                row = cur.fetchone() or (0, 0)
                info = {"columns": columns, "rows": int(row[0] or 0),
                        "mb": float(row[1] or 0), "fetchedAt": time.time()}
        try:
            info["v"] = CACHE_VERSION
            cpath.parent.mkdir(parents=True, exist_ok=True)
            cpath.write_text(json.dumps(info, ensure_ascii=False), encoding="utf-8")
        except OSError:
            pass
        return info
    except Exception:
        return None
    finally:
        try:
            if conn not in _CONN_CACHE.values():
                conn.close()
        except Exception:
            pass


# ---------- SQL 解析 ----------

def sanitize(sql: str) -> str:
    """去掉字符串字面量、注释、变量、临时表名、数字，返回可做关键字/标识符分析的骨架。

    自己扫一遍（不是正则），因为注释里带引号、或字符串里带 -- 都会让正则互相吃掉。
    """
    out = []
    i, n = 0, len(sql)
    while i < n:
        ch = sql[i]
        if ch == "'":
            # N'...' 的 N 是前缀标记，别当成标识符
            if out and out[-1] in ("n", "N") and (len(out) < 2 or not (out[-2].isalnum() or out[-2] == "_")):
                out.pop()
            i += 1
            while i < n:
                if sql[i] == "'":
                    if i + 1 < n and sql[i + 1] == "'":
                        i += 2
                        continue
                    i += 1
                    break
                i += 1
            out.append(" ")
            continue
        if ch == "-" and sql.startswith("--", i):
            while i < n and sql[i] != "\n":
                i += 1
            continue
        if ch == "/" and sql.startswith("/*", i):
            i += 2
            while i < n and not sql.startswith("*/", i):
                i += 1
            i += 2
            continue
        if ch == "[":  # [dbo].[Table] 的方括号
            j = sql.find("]", i)
            if j != -1:
                out.append(sql[i:j + 1])
                i = j + 1
                continue
        out.append(ch)
        i += 1
    text = "".join(out)
    text = re.sub(r"(?is)WITH\s*\([^)]*\)", " ", text)
    text = re.sub(r"@\w+", " ", text)
    text = re.sub(r"#\w+", " ", text)
    text = re.sub(r"(?is)\b\d+(?:\.\d+)?\b", " ", text)
    return text


def parse_refs(sql: str) -> list[tuple[str | None, str | None, str | None]]:
    """返回 [(schema, table, alias)]；派生表用 (None, None, None)。"""
    refs: list[tuple[str | None, str | None, str | None]] = []
    for m in REF_HEAD.finditer(sql):
        rest = sql[m.end():]
        if rest.startswith("("):
            refs.append((None, None, None))
            continue
        mm = re.match(r"(?:\[?(\w+)\]?\s*\.\s*)?(?:\[?(\w+)\]?)", rest)
        if not mm:
            refs.append((None, None, None))
            continue
        schema, table = mm.group(1), mm.group(2)
        if not table or table.lower() == "select":
            refs.append((None, None, None))
            continue
        alias = None
        am = re.match(r"\s*(?:as\s+)?\[?(\w+)\]?", rest[mm.end():], re.IGNORECASE)
        if am:
            token = am.group(1)
            if token and token.lower() not in NOT_ALIAS and token.lower() not in SQL_KEYWORDS:
                alias = token
        refs.append((schema, table, alias))
    return refs



def type_context(body: str, pos: int) -> bool:
    """这个类型名是不是 CONVERT(x AS type) / CAST(x AS type) 里的类型（而不是列名）。"""
    before = body[max(0, pos - 30):pos].lower()
    return bool(re.search(r"(convert|cast|try_convert|try_cast)\s*\([^()]*$", before))

def alias_names(clean: str) -> set[str]:
    """收集各种别名写法：AS x、) x、) x(col,...) 等。"""
    names: set[str] = set()
    for a in ALIAS_AS.findall(clean):
        names.add(a.lower())
    for a in ALIAS_AFTER_PAREN.findall(clean):
        if a.lower() not in SQL_KEYWORDS:
            names.add(a.lower())
    for alias, cols in ALIAS_COLS.findall(clean):
        if alias.lower() not in SQL_KEYWORDS:
            names.add(alias.lower())
        for col in cols.split(","):
            col = col.strip()
            if col:
                names.add(col.lower())
    return names


def where_clause(sql: str) -> str:
    m = re.search(r"(?is)\bwhere\b(.*)$", sql)
    return m.group(1) if m else ""


# ---------- 静态检查 ----------

def static_check(sql: str, clean: str) -> str | None:
    text = sql.strip()
    if not re.match(r"(?is)^(select|with)\b", text):
        if re.match(r"(?is)^(exec|execute)\b", text):
            return (
                "MCP 的 query 只允许 SELECT。跑存储过程请用同库的 execute 工具"
                "（注意带参 execute 有已知传参缺陷，见 .claude/rules/mcp-execute-params.md）。"
            )
        return "query 只允许 SELECT 或 WITH 开头的只读查询；写操作不要塞进工作台会话。"

    if re.search(r";\s*\S", clean):
        return (
            "一次只能执行一条查询。去掉分号，拆成几条分别跑；"
            "需要变量就把值内联，不要用 DECLARE。"
        )

    if WRITE_WORDS.search(clean):
        return (
            "query 只允许只读 SELECT。这条语句里有写操作关键字，"
            "写数据走一次性直连脚本，不要塞进工作台会话。"
        )

    for m in AGG.finditer(clean):
        depth, i = 1, m.end()
        while i < len(clean) and depth:
            if clean[i] == "(":
                depth += 1
            elif clean[i] == ")":
                depth -= 1
            i += 1
        if re.search(r"(?is)\bselect\b", clean[m.end():i]):
            return (
                f"聚合函数 {m.group(1).upper()}() 里套了子查询，SQL Server 会报 130"
                "（Cannot perform an aggregate function on an expression containing "
                "an aggregate or a subquery）。\n"
                "改法：先在派生表里把 EXISTS / 子查询算成 0/1 列，外层再 SUM。"
            )
    return None


def reserved_check(clean: str) -> str | None:
    """别名 / CTE 名用了 SQL Server 保留字 → 会报 Incorrect syntax near the keyword。"""
    bad = []
    for name in CTE_NAME.findall(clean):
        if name.lower() in RESERVED:
            bad.append(f"CTE 名 {name}")
    for name in ALIAS_AS.findall(clean):
        if name.lower() in RESERVED and name.lower() not in TYPE_NAMES:
            bad.append(f"别名 AS {name}")
    if not bad:
        return None
    return (
        "这些名字是 SQL Server 保留字，会报 Incorrect syntax near the keyword："
        + "、".join(sorted(set(bad))) + "\n"
        "换个名字（加后缀或改措辞），比如 File → PluginFile、Plan → PlanRows、Text → TextValue。"
    )


# ---------- 列名核对 ----------

def column_check(sql: str, env: str, refs: list) -> str | None:
    if not refs:
        return None
    if re.match(r"(?is)^\s*with\b", sql):
        return None  # CTE 太复杂，不查
    if re.search(r"(?is)\bselect\b.*\binto\b", sql):
        return None

    known: set[str] = set()
    lowered: set[str] = set()
    aliases: set[str] = set()
    lines: list[str] = []
    missing: list[str] = []
    alias_cols: dict[str, set[str]] = {}   # 别名/表名 → 该表列名（小写）
    alias_table: dict[str, str] = {}      # 别名 → 表全名
    ambiguous_aliases: set[str] = set()

    for schema, table, alias in refs:
        if table is None:
            return None  # 派生表
        if table.startswith("#"):
            return None  # 临时表
        sch = (schema or "dbo").lower()
        info = fetch_table_info(env, sch, table)
        if info is None:
            return None  # 拿不到结构 → 不误伤
        if info.get("missing"):
            if sch != "sys":
                missing.append(f"{sch}.{table}")
            continue
        cols = info["columns"]
        colset = {c.lower() for c in cols}
        known.update(cols)
        lowered.update(colset)
        lowered.add(table.lower())
        lowered.add(sch)
        alias_cols.setdefault(table.lower(), colset)
        alias_table.setdefault(table.lower(), f"{sch}.{table}")
        if alias:
            aliases.add(alias.lower())
            if alias.lower() in alias_cols and alias_cols[alias.lower()] != colset:
                # 同一个别名在不同作用域指向不同表 → 别名有歧义，这个前缀不判
                ambiguous_aliases.add(alias.lower())
            alias_cols.setdefault(alias.lower(), colset)
            alias_table.setdefault(alias.lower(), f"{sch}.{table}")
        lines.append(f"  {sch}.{table}: " + ", ".join(cols[:40]) + (" ..." if len(cols) > 40 else ""))

    if missing:
        return (
            "表在当前库里不存在：" + ", ".join(missing) + "\n"
            "先确认表名和拼写（同一个库的表在别的库不一定有），"
            "或用 `scripts/query_meta.ps1 -Env {env} -Action search -Key {key}` 搜一下。"
        ).format(env=env, key=missing[0].split(".")[-1])

    if not known:
        return None

    body = sanitize(sql)
    aliases |= alias_names(body)

    unknown: dict[str, str] = {}   # 列名 → 出处（别名.列 / 裸列）
    undefined_alias: set[str] = set()

    # 1) 带前缀的列：按别名定位到具体表再判
    for m in QUALIFIED_COL.finditer(body):
        prefix, token = m.group(1), m.group(2)
        plow, tlow = prefix.lower(), token.lower()
        if tlow in SQL_KEYWORDS or tlow in aliases:
            continue
        if plow in ambiguous_aliases:
            continue
        if plow in alias_cols:
            if tlow not in alias_cols[plow]:
                unknown[f"{prefix}.{token}"] = alias_table.get(plow, plow)
        elif plow in {"dbo", "sys", "information_schema", "tempdb", "master"}:
            continue  # schema 前缀
        elif len(plow) <= 3 and plow.isalnum():
            undefined_alias.add(prefix)  # 短前缀且没定义 → 别名没写
        # 其余前缀（CTE、派生表）→ 不判

    # 2) 裸列名：只要在任一被引用表里存在就算合法
    for m in IDENT.finditer(body):
        token = m.group(0)
        low = token.lower()
        if low in SQL_KEYWORDS or low in aliases or low in lowered:
            continue
        if low in TYPE_NAMES and type_context(body, m.start()):
            continue
        after = body[m.end():m.end() + 1]
        before = body[max(0, m.start() - 1):m.start()]
        if after == "(" or after == "." or before == ".":
            continue
        unknown[token] = ""

    if not unknown:
        if undefined_alias:
            return (
                "别名没定义：" + "、".join(sorted(undefined_alias)) + "\n"
                "SQL 里用了 别名.列，但 FROM/JOIN 后面没有给它起这个别名"
                "（要么补 AS 别名，要么改用表名）。"
            )
        return None
    if len(unknown) > MAX_UNKNOWN:
        return None  # 解析失败，放行

    suggestions = []
    for bad in list(unknown)[:3]:
        close = difflib.get_close_matches(bad.split(".")[-1], list(known), n=3, cutoff=0.6)
        if close:
            suggestions.append(f"  {bad} → 可能是 {' / '.join(close)}")
    return (
        "列名对不上，这些列在表里不存在：" + ", ".join(list(unknown)[:8]) + "\n"
        + ("相近列名：\n" + "\n".join(suggestions) + "\n" if suggestions else "")
        + "真实列名：\n" + "\n".join(lines) + "\n"
        + f"先核列名再写 SQL（schema 缓存：var/schema/{env}/）"
    )


def main() -> int:
    try:
        payload = json.loads(sys.stdin.buffer.read().decode("utf-8", "replace") or "{}")
    except json.JSONDecodeError:
        return 0

    tool_name = str(payload.get("tool_name") or "")
    if not tool_name.endswith("__query"):
        return 0

    tool_input = payload.get("tool_input") or {}
    if not isinstance(tool_input, dict):
        return 0
    sql = tool_input.get("sql") or tool_input.get("query") or ""
    if not isinstance(sql, str) or not sql.strip():
        return 0

    env = env_of(tool_name)
    clean = sanitize(sql)

    reason = static_check(sql, clean)
    if reason:
        return fail(reason)

    reason = reserved_check(clean)
    if reason:
        return fail(reason)

    refs = parse_refs(clean)
    tables = [(s or "dbo").lower() + "." + t.lower() for s, t, _ in refs if t]
    lowered_tables = {t.lower() for t in tables}

    where = where_clause(clean)

    p0_hit = sorted({t.split(".")[-1] for t in lowered_tables} & P0_TABLES)
    if p0_hit:
        if not where.strip():
            return fail(
                f"P0 表禁止直查：{', '.join(p0_hit)}（行数/体积超红线）。\n"
                "必须先向用户要主键/唯一索引的值条件，并取得逐条授权；"
                "没有授权不执行，也不换写法绕过。"
            )
        if re.search(r"(?is)\bselect\s+\*", clean):
            return fail(f"P0 表禁止 SELECT *：{', '.join(p0_hit)}。只取用得上的列。")
        # P0 表上的全量排序/聚合会申请大工作区，溢出写 tempdb（实例级共享，拖垮同实例）
        top_present = re.search(r"(?is)\bselect\s+(?:distinct\s+)?top\b", clean)
        eq_filter = re.search(r"(?<![<>!])=(?!=)", where)
        sorts = re.search(r"(?is)\b(order\s+by|group\s+by|distinct)\b", clean)
        if sorts and not top_present and not eq_filter:
            return fail(
                f"P0 表 {', '.join(p0_hit)} 上有排序/聚合（{sorts.group(0).upper()}），"
                "既没有 TOP 限行，也没有等值过滤：\n"
                "排序/哈希工作区会溢出写 tempdb，tempdb 是实例级共享，"
                "撑满会拖垮同实例所有库（含正式库）。\n"
                "改法：加 `TOP N`、补主键/唯一索引等值条件，或向用户取得逐条授权。"
            )

    infos = {}
    for schema, table, _ in refs:
        if not table:
            continue
        sch = (schema or "dbo").lower()
        info = fetch_table_info(env, sch, table)
        if info and not info.get("missing"):
            infos[f"{sch}.{table}"] = info

    def level(key: str) -> str:
        info = infos.get(key) or {}
        rows = info.get("rows", 0)
        mb = info.get("mb", 0)
        base = key.split(".")[-1]
        if base in P0_TABLES or rows >= 100_000_000 or mb >= 20 * 1024:
            return "P0"
        if rows >= 10_000_000 or mb >= 5 * 1024:
            return "P1"
        if rows >= 1_000_000 or mb >= 1024:
            return "P2"
        return "P3"

    for key, info in infos.items():
        lv = level(key)
        if lv in {"P1", "P2"}:
            if not where.strip():
                return fail(
                    f"{key} 是 {lv} 级大表（{info.get('rows', 0):,} 行 / "
                    f"{info.get('mb', 0):.0f} MB），必须带可走索引的过滤条件。"
                    "先跑 `scripts/query_meta.ps1 -Action schema` 看索引。"
                )
            if LIKE_LEADING.search(sql):
                return fail(
                    f"{key} 是 {lv} 级大表，禁止 `%...%` 前导通配符。"
                    "改成前缀/范围过滤，或走 REVERSE() 计算列 + 索引。"
                )
            if re.search(r"(?is)\bselect\s+\*", clean):
                return fail(
                    f"{key} 是 {lv} 级大表，禁止 SELECT *（LOB 列会放大读取量）。只取用得上的列。"
                )
            if TOP_NO_ORDER.search(sql) and not re.search(r"(?is)\border\s+by\b", sql):
                return fail(
                    f"{key} 是 {lv} 级大表，裸 TOP 没有 ORDER BY：结果随机，"
                    "而且会把 Index Seek 翻成全表扫。\n"
                    "补上 ORDER BY（按业务排序字段），或者去掉 TOP 改用分页。"
                )

    reason = column_check(sql, env, refs)
    if reason:
        return fail(reason)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
