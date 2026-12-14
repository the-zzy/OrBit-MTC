"""查询元对象（报表）脚手架工具：入参生成幂等 SQL + 现网自检。

为什么有它：查询元对象那套脚手架（5 张表 + SysText 翻译 + 传参开关 + 主键取号）
是固定的，每次手写 SQL 容易漏三样：插件翻译行按 PluginId、查询条件按名传给过程、
IsAcceptMainViewAsParameter=1。这个工具把这些不变的部分固化在代码里，
每次只填「变的部分」：元对象名、插件命令、条件清单、按钮/取数过程、中文标题。

三个动作：
    plan   —— 只读库 + 生成幂等 SQL 文件（不改库），正式库发布走 publish_sql 拿这个文件
    apply  —— 直接执行生成的 SQL（--dry-run 走事务回滚）
    check  —— 只读自检：翻译行、传参开关、MainViewParameter 与过程入参是否对齐

用法（解释器必须是 .venv，裸调 python 在这台机器上是 WindowsApps 桩）：
    .venv/Scripts/python.exe -I -X utf8 scripts/query_metadata_tool.py plan  --source jiban-mes-prod --spec <spec.json> --out var/xxx.sql
    .venv/Scripts/python.exe -I -X utf8 scripts/query_metadata_tool.py check --source jiban-mes-prod --spec <spec.json>
    .venv/Scripts/python.exe -I -X utf8 scripts/query_metadata_tool.py apply --source jiban-mes-prod --spec <spec.json> --dry-run
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

try:
    import pymssql
except ImportError:  # pragma: no cover
    sys.exit("pymssql 没装。用 .venv/Scripts/python.exe 跑，别用系统 python。")

from secret_env import load_env  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "db" / "catalog"

# 表 -> (主键列, 名字列, 主键头兜底)
TABLES = {
    "SysMetadata": ("MetadataId", "MetadataName", "MTD"),
    "SysMetadataFieldGroup": ("MetadataFieldGroupId", "FieldGroupName", "MFG"),
    "SysMetadataQuery": ("MetadataQueryId", "FieldName", "SMQ"),
    "SysMetadataMethod": ("MetadataMethodId", "MethodName", "SMM"),
    "SysPlugIn": ("PluginId", "PluginCommand", "SPI"),
}

DEFAULT_OBJECT_ID = "SOB1000000TO"  # 公共查询对象，新报表统一用它


# --------------------------------------------------------------------------
# 连库
# --------------------------------------------------------------------------
def read_env_file(path: Path) -> dict[str, str]:
    values: dict[str, str] = {}
    if not path.exists():
        return values
    for line in path.read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, raw = line.split("=", 1)
        values[key.strip()] = raw.strip().strip("'\"")
    return values


def connect(source: str):
    catalog = read_env_file(CATALOG / source)
    secrets = load_env(source)
    if not secrets:
        sys.exit(f"没有 {source} 的凭据文件")
    return pymssql.connect(
        server=secrets.get("DB_HOST") or catalog.get("HOST", ""),
        port=int(secrets.get("DB_PORT") or "1433"),
        user=secrets.get("DB_USER", ""),
        password=secrets.get("DB_PASSWORD", ""),
        database=catalog.get("DB", ""),
        login_timeout=10,
        timeout=60,
        as_dict=True,
    )


def qall(cur, sql: str, params=None) -> list[dict]:
    """pymssql 老版本 execute() 不返回游标，统一走 fetchall。"""
    if params is None:
        cur.execute(sql)
    else:
        cur.execute(sql, params)
    return cur.fetchall() or []


def qone(cur, sql: str, params=None):
    rows = qall(cur, sql, params)
    return rows[0] if rows else None


# --------------------------------------------------------------------------
# 主键取号：读现网尾号反解出序号，再让库里函数生成，不硬编码
# --------------------------------------------------------------------------
def table_prefixes(conn) -> dict[str, tuple[str, int]]:
    """返回 {表: (主键头, 尾号宽度)}，宽度 = 12 - len(主键头)。"""
    out: dict[str, tuple[str, int]] = {}
    rows = qall(conn.cursor(),
        "SELECT ObjectName, ObjectPKHeader FROM dbo.SysObject WHERE ObjectName IN (%s)"
        % ",".join("'%s'" % t for t in TABLES)
    )
    headers = {r["ObjectName"]: (r["ObjectPKHeader"] or "").strip() for r in rows}
    for table, (_pk, _name, fallback) in TABLES.items():
        head = headers.get(table) or fallback
        out[table] = (head, 12 - len(head))
    return out


def _decode_tail(tail: str, width: int) -> int | None:
    """尾号 '000APSW' -> 500000（0 填充的 36 进制，与 dbo.Convert10ToXSerial 一致）。

    主键头来自 SysObject.ObjectPKHeader（如 'MTD1'），尾号是 12 位里剩下的
    那一段，宽度 = 12 - len(主键头)。
    """
    if len(tail) != width:
        return None
    if not tail or any(ch not in "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ" for ch in tail):
        return None
    try:
        return int(tail, 36)
    except ValueError:
        return None


def next_seq(conn, table: str, head: str, width: int, try_n: int = 50, reserved: set[int] | None = None) -> int:
    """找一个库里算出来且还没被占用的序号。"""
    pk_col = TABLES[table][0]
    rows = qall(conn.cursor(),
        "SELECT %s AS id FROM dbo.%s" % (pk_col, table)
    )
    seqs = []
    for r in rows:
        rid = (r["id"] or "").strip()
        if not rid.startswith(head):
            continue
        value = _decode_tail(rid[len(head):], width)
        if value is not None:
            seqs.append(value)
    if reserved:
        seqs.extend(reserved)
    start = (max(seqs) + 1) if seqs else 1

    cur = conn.cursor()
    for offset in range(try_n):
        seq = start + offset
        row = qone(cur, "SELECT dbo.Fn_GetObjectPKId(12, %s, %s) AS id" % ("'%s'" % table, seq))
        new_id = (row["id"] or "").strip()
        hit = qone(cur, "SELECT COUNT(1) AS n FROM dbo.%s WHERE %s = %%s" % (table, pk_col), new_id)
        if not hit["n"]:
            return seq
    raise RuntimeError(f"{table} 连续 {try_n} 个序号都撞号，放弃")


def alloc_seqs(conn, table: str, head: str, width: int, count: int) -> list[int]:
    """一次取 count 个互不相同的可用序号（同一张表可能连着插好几行）。"""
    out: list[int] = []
    for _ in range(count):
        seq = next_seq(conn, table, head, width, reserved=set(out))
        out.append(seq)
    return out


# --------------------------------------------------------------------------
# 规格（spec）与 SQL 生成
# --------------------------------------------------------------------------
def load_spec(path: str) -> dict:
    spec = json.loads(Path(path).read_text(encoding="utf-8"))
    for key in ("metadata_name", "plugin_command", "conditions"):
        if key not in spec:
            sys.exit(f"spec 缺字段：{key}")
    if not spec["conditions"]:
        sys.exit("spec 的 conditions 不能为空")
    return spec


def sql_str(value) -> str:
    if value is None:
        return "NULL"
    if isinstance(value, bool):
        return "1" if value else "0"
    if isinstance(value, (int, float)):
        return str(value)
    return "N'" + str(value).replace("'", "''") + "'"


def build_sql(spec: dict, seqs: dict[str, int]) -> str:
    md = spec["metadata_name"]
    cmd = spec["plugin_command"]
    group = spec.get("field_group") or {}
    group_name = group.get("name") or f"{md} Default Group"
    method = spec.get("method") or {}
    do_method = method.get("do_method", "")
    method_name = method.get("name", "Refresh")
    object_id = spec.get("object_id", DEFAULT_OBJECT_ID)
    conditions = spec["conditions"]
    fields = [c["field"] for c in conditions]
    main_view = ",".join(fields)
    query_seqs = seqs["SysMetadataQuery"]
    if isinstance(query_seqs, int):
        query_seqs = [query_seqs + i for i in range(len(conditions))]

    plugin_name = spec.get("plugin_name") or {}
    plugin_zh = plugin_name.get("zh", spec.get("metadata_desc", md))
    plugin_en = plugin_name.get("en", md)
    group_zh = group.get("zh", plugin_zh)
    group_en = group.get("en", plugin_en)

    L: list[str] = []
    add = L.append

    add("-- 由 scripts/query_metadata_tool.py 生成，勿手改")
    add(f"-- 目标库：{spec.get('env', '?')}")
    add(f"-- 元对象：{md}    插件命令：{cmd}")
    add("")
    add("DECLARE @MtdId CHAR(12) = dbo.Fn_GetObjectPKId(12, 'SysMetadata', %d);" % seqs["SysMetadata"])
    add("DECLARE @MfgId CHAR(12) = dbo.Fn_GetObjectPKId(12, 'SysMetadataFieldGroup', %d);" % seqs["SysMetadataFieldGroup"])
    add("DECLARE @SmmId CHAR(12) = dbo.Fn_GetObjectPKId(12, 'SysMetadataMethod', %d);" % seqs["SysMetadataMethod"])
    add("DECLARE @PluginId CHAR(12) = dbo.Fn_GetObjectPKId(12, 'SysPlugIn', %d);" % seqs["SysPlugIn"])
    add("DECLARE @SsqId CHAR(12) = '';")
    add("")
    add("-- 元对象已存在就复用原主键")
    add("IF EXISTS (SELECT 1 FROM dbo.SysMetadata WHERE MetadataName = %s)" % sql_str(md))
    add("    SELECT TOP 1 @MtdId = MetadataId FROM dbo.SysMetadata WHERE MetadataName = %s;" % sql_str(md))
    add("IF EXISTS (SELECT 1 FROM dbo.SysMetadataFieldGroup WHERE MetadataId = @MtdId)")
    add("    SELECT TOP 1 @MfgId = MetadataFieldGroupId FROM dbo.SysMetadataFieldGroup WHERE MetadataId = @MtdId;")
    add("IF EXISTS (SELECT 1 FROM dbo.SysPlugIn WHERE MetadataId = @MtdId)")
    add("    SELECT TOP 1 @PluginId = PluginId FROM dbo.SysPlugIn WHERE MetadataId = @MtdId;")
    add("IF EXISTS (SELECT 1 FROM dbo.SysMetadataMethod WHERE MetadataFieldGroupId = @MfgId AND SQLDoMethod = %s)" % sql_str(do_method))
    add("    SELECT TOP 1 @SmmId = MetadataMethodId FROM dbo.SysMetadataMethod WHERE MetadataFieldGroupId = @MfgId AND SQLDoMethod = %s;" % sql_str(do_method))
    add("")
    add("-- 1. 元对象")
    add("IF NOT EXISTS (SELECT 1 FROM dbo.SysMetadata WHERE MetadataName = %s)" % sql_str(md))
    add("BEGIN")
    add("    INSERT INTO dbo.SysMetadata")
    add("        ( MetadataId, ObjectId, MetadataName, MetadataDescription, MetadataMajorVersion, MetadataMinorVersion,")
    add("          IsActivity, IsFullReadOnly, IsTreeViewStyle, IsMultiPageSupport, TreeView, SubTreeView, MainView,")
    add("          MainSave, MainDelete, FilterField, Sequence, IsEnterKeySupport, IsShowModifyHistory, IsMergeSameCell,")
    add("          TreeViewMargedField, ParentMetadataId, Protected, TreeWidth, TreeColumnCount, TreeViewColorControl,")
    add("          CreateDate, IsHidden, IsRunObjectScript, MainViewKanbanId )")
    add("    VALUES")
    add("        ( @MtdId, %s, %s, %s," % (sql_str(object_id), sql_str(md), sql_str(spec.get("metadata_desc", md))))
    add("          '10', 1, 1, 1,")
    add("          1, 0, N'', N'', N'', N'', N'',")
    add("          NULL, N'', 1, 1, 0,")
    add("          N'', N'            ', 0, 120, 1,")
    add("          N'', GETDATE(), 0, NULL, N'' );")
    add("END")
    add("ELSE")
    add("BEGIN")
    add("    UPDATE dbo.SysMetadata")
    add("    SET MetadataDescription = %s, ObjectId = %s, IsFullReadOnly = 1, IsTreeViewStyle = 1," % (sql_str(spec.get("metadata_desc", md)), sql_str(object_id)))
    add("        TreeWidth = 120, TreeColumnCount = 1, IsActivity = 1")
    add("    WHERE MetadataName = %s;" % sql_str(md))
    add("    SELECT TOP 1 @MtdId = MetadataId FROM dbo.SysMetadata WHERE MetadataName = %s;" % sql_str(md))
    add("END;")
    add("")
    add("-- 2. 字段组（页签）")
    add("IF NOT EXISTS (SELECT 1 FROM dbo.SysMetadataFieldGroup WHERE MetadataId = @MtdId)")
    add("BEGIN")
    add("    INSERT INTO dbo.SysMetadataFieldGroup")
    add("        ( MetadataFieldGroupId, MetadataId, FieldGroupName, FieldGroupSequence, IsActivity, FieldGroupHeight,")
    add("          ColumnCount, FieldWidth, FieldSpace, IsCollapsed, Protected, IsHidden, AccessCode, CreateDate )")
    add("    VALUES")
    add("        ( @MfgId, @MtdId, %s, %s, 1, %d, %d, 200, 20, 0, 0, 0, N'', GETDATE() );" % (
        sql_str(group_name), sql_str(group.get("sequence", "01")),
        int(group.get("height", 320)), int(group.get("columns", 1))))
    add("END")
    add("ELSE")
    add("BEGIN")
    add("    UPDATE dbo.SysMetadataFieldGroup")
    add("    SET FieldGroupName = %s, FieldGroupSequence = %s, FieldGroupHeight = %d, ColumnCount = %d, IsActivity = 1" % (
        sql_str(group_name), sql_str(group.get("sequence", "01")),
        int(group.get("height", 320)), int(group.get("columns", 1))))
    add("    WHERE MetadataId = @MtdId;")
    add("    SELECT TOP 1 @MfgId = MetadataFieldGroupId FROM dbo.SysMetadataFieldGroup WHERE MetadataId = @MtdId;")
    add("END;")
    add("")
    add("-- 3. 查询条件（按 FieldName 幂等）")
    for idx, cond in enumerate(conditions, start=1):
        field = cond["field"]
        seq = cond.get("sequence", "%02d" % idx)
        dtype = cond.get("type", "C")
        vlist = cond.get("value_list", "")
        add("IF NOT EXISTS (SELECT 1 FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = @MfgId AND FieldName = %s)" % sql_str(field))
        add("BEGIN")
        add("    INSERT INTO dbo.SysMetadataQuery")
        add("        ( MetadataQueryId, MetadataFieldGroupId, FieldName, DataType, FieldSequence, LinkToValueListField,")
        add("          IsValueListUsage, ControlLine, ValueList, IsReadOnly, IsHidden )")
        add("    VALUES")
        add("        ( dbo.Fn_GetObjectPKId(12, 'SysMetadataQuery', %d), @MfgId, %s, %s, %s, N'', %d, NULL, %s, 0, 0 );" % (
            query_seqs[idx - 1], sql_str(field), sql_str(dtype), sql_str(seq),
            1 if vlist else 0, sql_str(vlist)))
        add("END")
        add("ELSE")
        add("BEGIN")
        add("    UPDATE dbo.SysMetadataQuery")
        add("    SET DataType = %s, FieldSequence = %s, IsValueListUsage = %d, ValueList = %s, IsHidden = 0" % (
            sql_str(dtype), sql_str(seq), 1 if vlist else 0, sql_str(vlist)))
        add("    WHERE MetadataFieldGroupId = @MfgId AND FieldName = %s;" % sql_str(field))
        add("END;")
    add("")
    add("-- 4. 按钮（查询条件按 MainViewParameter 传给取数过程）")
    add("IF NOT EXISTS (SELECT 1 FROM dbo.SysMetadataMethod WHERE MetadataFieldGroupId = @MfgId AND SQLDoMethod = %s)" % sql_str(do_method))
    add("BEGIN")
    add("    INSERT INTO dbo.SysMetadataMethod")
    add("        ( MetadataMethodId, MetadataFieldGroupId, MethodSequence, MethodName, SQLDoMethod, IsBeforeRunningConfirm,")
    add("          PromptMessage, IsAcceptMainViewAsParameter, IsRefreshTreeView, DefaultChart, MainViewParameter, AccessCode,")
    add("          DialogParameter, Protected, IsAutoRunQuery, QueryMargedField, QuerySummaryField, QueryColorControl,")
    add("          IsShowRowIndex, IsRunSubQuery, SubQuerySQLMethod, SubQueryParameter, SubQueryColorControl, IsPrintMethod,")
    add("          IsPreview, LabelLeftMargin, LabelTopMargin, LabelFileSP, LabelFileName, IsWriteToPort, IsShowDataSetWindow,")
    add("          PortNumber, CreateDate, IsRunWithSub, UDialogParameter )")
    add("    VALUES")
    add("        ( @SmmId, @MfgId, %s, %s, %s, 0, N'', 1, 0, N'', %s, N'', N'', 0," % (
        sql_str(method.get("sequence", "01")), sql_str(method_name), sql_str(do_method), sql_str(main_view)))
    add("          %d, N'', N'', N'', %d, 0, N'', N'', N'', 0, %d, 0, 0, N'', N'', 0, 0, N'LPT1:', GETDATE(), 0, N'' );" % (
        1 if method.get("auto_run", True) else 0, 1 if method.get("show_row_index", True) else 0,
        1 if method.get("preview", True) else 0))
    add("END")
    add("ELSE")
    add("BEGIN")
    add("    UPDATE dbo.SysMetadataMethod")
    add("    SET MainViewParameter = %s, IsAcceptMainViewAsParameter = 1, IsAutoRunQuery = %d, IsPreview = %d," % (
        sql_str(main_view), 1 if method.get("auto_run", True) else 0, 1 if method.get("preview", True) else 0))
    add("        MethodName = %s, MethodSequence = %s" % (sql_str(method_name), sql_str(method.get("sequence", "01"))))
    add("    WHERE MetadataFieldGroupId = @MfgId AND SQLDoMethod = %s;" % sql_str(do_method))
    add("    SELECT TOP 1 @SmmId = MetadataMethodId FROM dbo.SysMetadataMethod WHERE MetadataFieldGroupId = @MfgId AND SQLDoMethod = %s;" % sql_str(do_method))
    add("END;")
    add("")
    add("-- 5. 插件")
    add("IF NOT EXISTS (SELECT 1 FROM dbo.SysPlugIn WHERE PluginCommand = %s)" % sql_str(cmd))
    add("BEGIN")
    add("    INSERT INTO dbo.SysPlugIn")
    add("        ( PluginId, PluginCommand, PluginName, PluginDescription, PluginType, PluginFileName, PluginImageURL,")
    add("          SOPId, PluginParameter, MetadataId, IsActivity, Protected, IsHidden, WorkflowId, IsUseWorkflow, CreateDate, IsFullScreen )")
    add("    VALUES")
    add("        ( @PluginId, %s, %s, %s, '1', 'Plugin Query.dll', N'', NULL, N'', @MtdId, 1, 0, 0, NULL, 0, GETDATE(), 0 );" % (
        sql_str(cmd), sql_str(plugin_zh), sql_str(spec.get("plugin_desc", md))))
    add("END")
    add("ELSE")
    add("BEGIN")
    add("    UPDATE dbo.SysPlugIn")
    add("    SET PluginName = %s, PluginDescription = %s, MetadataId = @MtdId, PluginType = '1'," % (
        sql_str(plugin_zh), sql_str(spec.get("plugin_desc", md))))
    add("        PluginFileName = 'Plugin Query.dll', IsActivity = 1")
    add("    WHERE PluginCommand = %s;" % sql_str(cmd))
    add("    SELECT TOP 1 @PluginId = PluginId FROM dbo.SysPlugIn WHERE PluginCommand = %s;" % sql_str(cmd))
    add("END;")
    add("")
    add("-- 6. 翻译行 SysText：插件按 PluginId，字段组按组名，条件按 FieldName")
    add("--    插件那一行是客户端「插件多语言翻译」区唯一认的行，漏了整片空白")
    add("IF NOT EXISTS (SELECT 1 FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = @PluginId)")
    add("    INSERT INTO dbo.SysText ( SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, CreateDate )")
    add("    VALUES ( SUBSTRING(CONVERT(CHAR(36), NEWID(), 0), 1, 12), N'[Public Text]', @PluginId, N'', %s, %s, %s, GETDATE() );" % (
        sql_str(plugin_en), sql_str(plugin_zh), sql_str(plugin_zh)))
    add("ELSE")
    add("    UPDATE dbo.SysText SET Text1 = %s, Text2 = %s, Text3 = %s WHERE TextOwner = N'[Public Text]' AND TextModule = @PluginId;" % (
        sql_str(plugin_en), sql_str(plugin_zh), sql_str(plugin_zh)))
    add("")
    add("IF NOT EXISTS (SELECT 1 FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = %s)" % sql_str(group_name))
    add("    INSERT INTO dbo.SysText ( SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, CreateDate )")
    add("    VALUES ( SUBSTRING(CONVERT(CHAR(36), NEWID(), 0), 1, 12), N'[Public Text]', %s, N'', %s, %s, %s, GETDATE() );" % (
        sql_str(group_name), sql_str(group_en), sql_str(group_zh), sql_str(group_zh)))
    add("ELSE")
    add("    UPDATE dbo.SysText SET Text1 = %s, Text2 = %s, Text3 = %s WHERE TextOwner = N'[Public Text]' AND TextModule = %s;" % (
        sql_str(group_en), sql_str(group_zh), sql_str(group_zh), sql_str(group_name)))
    add("")
    for cond in conditions:
        field = cond["field"]
        zh = cond.get("zh", field)
        en = cond.get("en", field)
        add("IF NOT EXISTS (SELECT 1 FROM dbo.SysText WHERE TextOwner = N'[Public Text]' AND TextModule = %s)" % sql_str(field))
        add("    INSERT INTO dbo.SysText ( SysTextId, TextOwner, TextModule, TextControl, Text1, Text2, Text3, CreateDate )")
        add("    VALUES ( SUBSTRING(CONVERT(CHAR(36), NEWID(), 0), 1, 12), N'[Public Text]', %s, N'', %s, %s, %s, GETDATE() );" % (
            sql_str(field), sql_str(en), sql_str(zh), sql_str(zh)))
        add("ELSE")
        add("    UPDATE dbo.SysText SET Text1 = %s, Text2 = %s, Text3 = %s WHERE TextOwner = N'[Public Text]' AND TextModule = %s;" % (
            sql_str(en), sql_str(zh), sql_str(zh), sql_str(field)))
    add("")
    add("PRINT N'查询元对象已就绪：元对象=' + @MtdId + N' 字段组=' + @MfgId + N' 插件=' + @PluginId;")
    return "\n".join(L) + "\n"


# --------------------------------------------------------------------------
# 现网自检
# --------------------------------------------------------------------------
def cmd_check(args) -> int:
    spec = load_spec(args.spec)
    md = spec["metadata_name"]
    cmd = spec["plugin_command"]
    do_method = (spec.get("method") or {}).get("do_method", "")
    fields = [c["field"] for c in spec["conditions"]]
    problems: list[str] = []
    notes: list[str] = []

    with connect(args.source) as conn:
        cur = conn.cursor()
        meta = qone(cur,
            "SELECT TOP 1 MetadataId, ObjectId, IsFullReadOnly, IsTreeViewStyle FROM dbo.SysMetadata WHERE MetadataName = %s",
            md,
        )
        if not meta:
            print(f"[缺失] 元对象 {md} 不存在")
            return 1
        mtd = meta["MetadataId"]
        plugin = qone(cur,
            "SELECT TOP 1 PluginId, PluginName, PluginType, PluginFileName FROM dbo.SysPlugIn WHERE MetadataId = %s",
            mtd,
        )
        group = qone(cur,
            "SELECT TOP 1 MetadataFieldGroupId, FieldGroupName FROM dbo.SysMetadataFieldGroup WHERE MetadataId = %s",
            mtd,
        )
        if not group:
            print(f"[缺失] 字段组不存在（MetadataId={mtd}）")
            return 1
        mfg = group["MetadataFieldGroupId"]
        conds = qall(cur,
            "SELECT FieldName, DataType, ValueList FROM dbo.SysMetadataQuery WHERE MetadataFieldGroupId = %s",
            mfg,
        )
        method = qone(cur,
            "SELECT TOP 1 MainViewParameter, IsAcceptMainViewAsParameter, IsAutoRunQuery, IsPreview FROM dbo.SysMetadataMethod WHERE MetadataFieldGroupId = %s",
            mfg,
        )
        params = qall(cur,
            "SELECT name FROM sys.parameters WHERE object_id = OBJECT_ID(%s) ORDER BY parameter_id",
            "dbo." + do_method,
        )
        proc_params = {p["name"].lstrip("@") for p in params}
        texts = qall(cur,
            "SELECT TextModule, Text2 FROM dbo.SysText WHERE TextOwner = N'[Public Text]'"
        )
        text_map = {t["TextModule"]: t["Text2"] for t in texts}

    if not plugin:
        problems.append("插件行不存在（MetadataId 没挂上）")
    else:
        if not text_map.get(plugin["PluginId"]):
            problems.append(f"插件没有翻译行：SysText.TextModule = PluginId（{plugin['PluginId']}）")
        if plugin["PluginType"] != "1":
            problems.append(f"PluginType = {plugin['PluginType']}，应为 '1'")
        if plugin["PluginFileName"] != "Plugin Query.dll":
            problems.append(f"PluginFileName = {plugin['PluginFileName']}，应为 'Plugin Query.dll'")

    if not text_map.get(group["FieldGroupName"]):
        problems.append(f"字段组没有翻译行：SysText.TextModule = {group['FieldGroupName']}")

    cond_names = {c["FieldName"] for c in conds}
    for f in fields:
        if f not in cond_names:
            problems.append(f"缺查询条件：{f}")
        if not text_map.get(f):
            problems.append(f"查询条件没有翻译行：{f}")

    if not method:
        problems.append("按钮行不存在")
    else:
        if not method["IsAcceptMainViewAsParameter"]:
            problems.append("IsAcceptMainViewAsParameter = 0，查询条件不会传给取数过程")
        mvp = (method["MainViewParameter"] or "").strip()
        if [p.strip() for p in mvp.split(",") if p.strip()] != fields:
            problems.append(f"MainViewParameter = '{mvp}'，与条件清单 {fields} 不一致")
        if proc_params:
            missing = [f for f in fields if f not in proc_params]
            if missing:
                problems.append(f"取数过程 {do_method} 缺入参：{missing}")
            if not proc_params:
                problems.append(f"取数过程 {do_method} 在库里找不到")

    if meta["IsFullReadOnly"] in (0, False):
        notes.append("IsFullReadOnly = 0（参照对象是 1）")

    print(f"环境：{args.source}    元对象：{md}（{mtd}）")
    if problems:
        print("发现问题：")
        for p in problems:
            print(f"  - {p}")
    else:
        print("未发现问题")
    for n in notes:
        print(f"  · {n}")
    return 1 if problems else 0


# --------------------------------------------------------------------------
# 命令
# --------------------------------------------------------------------------
def allocate(conn, spec: dict) -> dict:
    prefixes = table_prefixes(conn)
    seqs: dict[str, object] = {}
    for table, (head, width) in prefixes.items():
        count = len(spec["conditions"]) if table == "SysMetadataQuery" else 1
        allocated = alloc_seqs(conn, table, head, width, count)
        seqs[table] = allocated if count > 1 else allocated[0]
    return seqs


def cmd_plan(args) -> int:
    spec = load_spec(args.spec)
    spec.setdefault("env", args.source)
    with connect(args.source) as conn:
        seqs = allocate(conn, spec)
    sql = build_sql(spec, seqs)
    out = Path(args.out) if args.out else ROOT / "var" / "query_metadata_tool.sql"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(sql, encoding="utf-8")
    print(f"已生成 {out}（{len(sql)} 字符）")
    for table, seq in seqs.items():
        if isinstance(seq, int):
            print(f"  {table}: 序号 {seq}")
        else:
            print(f"  {table}: 序号 {seq[0]}~{seq[-1]}（{len(seq)} 个）")
    return 0


def cmd_apply(args) -> int:
    spec = load_spec(args.spec)
    spec.setdefault("env", args.source)
    with connect(args.source) as conn:
        seqs = allocate(conn, spec)
    sql = build_sql(spec, seqs)
    if args.out:
        Path(args.out).parent.mkdir(parents=True, exist_ok=True)
        Path(args.out).write_text(sql, encoding="utf-8")
    with connect(args.source) as conn:
        cur = conn.cursor()
        if args.dry_run:
            cur.execute("BEGIN TRAN")
        try:
            for statement in [s for s in sql.split("GO") if s.strip()]:
                cur.execute(statement)
            if args.dry_run:
                conn.rollback()
                print("dry-run：已回滚，未改库")
            else:
                conn.commit()
                print(f"已写入 {args.source}")
        except Exception:
            conn.rollback()
            raise
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="查询元对象脚手架工具")
    sub = parser.add_subparsers(dest="cmd", required=True)

    plan = sub.add_parser("plan", help="只读库，生成幂等 SQL 文件")
    plan.add_argument("--source", required=True)
    plan.add_argument("--spec", required=True)
    plan.add_argument("--out", default="")
    plan.set_defaults(func=cmd_plan)

    apply_cmd = sub.add_parser("apply", help="执行生成的 SQL")
    apply_cmd.add_argument("--source", required=True)
    apply_cmd.add_argument("--spec", required=True)
    apply_cmd.add_argument("--out", default="")
    apply_cmd.add_argument("--dry-run", action="store_true")
    apply_cmd.set_defaults(func=cmd_apply)

    check = sub.add_parser("check", help="现网自检")
    check.add_argument("--source", required=True)
    check.add_argument("--spec", required=True)
    check.set_defaults(func=cmd_check)

    args = parser.parse_args()
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
