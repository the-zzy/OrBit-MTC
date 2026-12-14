"""Generate the Jiban function catalogue, evidence graph and searchable SQLite file."""

import argparse
from collections import Counter, defaultdict
import hashlib
import json
from pathlib import Path
import re
import sqlite3


HOME_DIR = Path(__file__).resolve().parent
ROOT = HOME_DIR.parents[1]
KINDS = {
    "plugin standard.dll": "标准元对象",
    "plugin query.dll": "查询元对象",
    "pluginmesstatictxn.dll": "静态事务对象",
    "pluginmesmobile.dll": "移动事务对象",
    "plugin workflow.dll": "工作流对象",
}
ROOT_SQL = ("MainView", "TreeView", "SubTreeView", "MainSave", "MainDelete")
CONFIG_SQL = (
    "SQLDoTxn", "SQLDoMethod", "SQLMethod", "ProcedureName", "StoredProcedure",
    "StoredProcedureName", "ValueList", "ValueListName", "DTxnSubmitTxn",
    "LabelFileSP", "ProcName", "PROC_FileName", *ROOT_SQL,
)
IDENTIFIER = r"(?:\[[^\[\]\r\n]+\]|[A-Za-z_#][\w$#]*)"
QUALIFIED = rf"{IDENTIFIER}(?:\s*\.\s*{IDENTIFIER}){{0,3}}"
BARE_NAME = re.compile(rf"^{QUALIFIED}$")
CALL = re.compile(rf"\bEXEC(?:UTE)?\s+(?:@\w+\s*=\s*)?({QUALIFIED})", re.I)
RUNTIME_SQL = re.compile(r"\bsp_executesql\b|\bEXEC(?:UTE)?\s*\(\s*@|\bEXEC(?:UTE)?\s+@[\w]+(?![\w=])", re.I)
SQL_COMMENTS = re.compile(r"/\*[\s\S]*?\*/|(?m:^[ \t]*--[^\n]*)")


def key(value):
    return str(value or "").strip().casefold()


def pick(row, *names):
    return next((str(row[name]).strip() for name in names if row.get(name) not in ("", None)), "")


def read_jsonl(path):
    with path.open(encoding="utf-8-sig") as source:
        for number, line in enumerate(source, 1):
            if line.strip():
                yield number, json.loads(line)


def relative(path):
    return path.relative_to(HOME_DIR).as_posix()


def by_column(rows, column):
    result = defaultdict(list)
    for number, row in rows:
        if value := key(row.get(column)):
            result[value].append((number, row))
    return result


def canonical(identifier):
    return ".".join(key(part.strip().strip("[]")) for part in identifier.split("."))


def historical_commands():
    js = (ROOT / "web/src/function-data/jiban.js").read_text(encoding="utf-8-sig")
    rows = json.JSONDecoder().raw_decode(js.partition("export default ")[2].lstrip())[0]
    return {key(row["c"]): row["c"] for row in rows
            if row.get("s") != "OrDroid" and key(row.get("f")) != "pluginexceluplod.dll"}


class Index:
    def __init__(self, db, snapshot):
        self.db = db
        self.snapshot = snapshot
        self.snapshot_db = ""
        self.tables = {}
        self.module_names = defaultdict(list)
        self.module_ids = {}
        self.indexed_config = {}
        db.executescript("""
            CREATE TABLE functions(
                id TEXT PRIMARY KEY, channel TEXT, command TEXT, name TEXT,
                kind TEXT, plugin_file TEXT, object_count INTEGER, script_count INTEGER,
                source TEXT, issues TEXT);
            CREATE TABLE objects(
                function_id TEXT, node TEXT, name TEXT, description TEXT,
                source TEXT, PRIMARY KEY(function_id, node));
            CREATE TABLE modules(
                object_id INTEGER PRIMARY KEY, qualified TEXT, type TEXT,
                status TEXT, file TEXT, sha256 TEXT, dynamic_sql INTEGER);
            CREATE TABLE configuration(
                node TEXT, source TEXT, detail TEXT, PRIMARY KEY(node,source));
            CREATE TABLE edges(
                origin TEXT, target TEXT, kind TEXT, label TEXT, source TEXT,
                PRIMARY KEY(origin,target,kind,label,source));
            CREATE INDEX reverse_edges ON edges(target);
            CREATE INDEX function_commands ON functions(command COLLATE NOCASE);
            CREATE VIRTUAL TABLE search USING fts5(
                kind UNINDEXED, title, summary, body, source UNINDEXED, tokenize='trigram');
        """)

    def table(self, name):
        if name not in self.tables:
            path = self.snapshot / "tables" / f"{name}.jsonl"
            self.tables[name] = list(read_jsonl(path)) if path.is_file() else []
        return self.tables[name]

    def origin(self, table, number, field=""):
        path = relative(self.snapshot / "tables" / f"{table}.jsonl")
        return f"{path}:{number}" + (f" {field}" if field else "")

    def search(self, kind, title, summary, body, location):
        self.db.execute("INSERT INTO search VALUES (?,?,?,?,?)",
                        (kind, title, summary, body, location))

    def link(self, origin, target, kind, label, source):
        self.db.execute("INSERT OR IGNORE INTO edges VALUES (?,?,?,?,?)",
                        (origin, target, kind, label, source))

    def resolve(self, identifier):
        parts = canonical(identifier).split(".")
        if len(parts) > 3 or (len(parts) == 3 and parts[0] != self.snapshot_db):
            return ()
        return self.module_names.get(".".join(parts[-2:]), ())

    def code_edges(self, node, body, source, kind, starting_line=1):
        # Preserve line numbers while removing standalone SQL comments.
        cleaned = SQL_COMMENTS.sub(lambda m: " " + "\n" * m[0].count("\n"), body)
        line = starting_line
        end = 0
        for match in CALL.finditer(cleaned):
            line += cleaned.count("\n", end, match.start())
            end = match.start()
            name = match[1]
            targets = self.resolve(name)
            if len(targets) == 1:
                self.link(node, targets[0], kind, name, f"{source}:{line}")
            elif name.strip().casefold() not in ("as", "at", "into"):
                self.link(node, f"name:{name}", "unresolved-exec", name, f"{source}:{line}")

    def import_modules(self):
        modules_path = self.snapshot / "modules.jsonl"
        for _, module in read_jsonl(modules_path):
            node = f"sql:{module['object_id']}"
            qualified = f"{module['schema']}.{module['name']}"
            self.module_ids[module["object_id"]] = node
            for name in (qualified, module["name"]):
                self.module_names[key(name)].append(node)
        for number, module in read_jsonl(modules_path):
            qualified = f"{module['schema']}.{module['name']}"
            status = module["definition_status"]
            filename = module.get("file") or ""
            location = f"{relative(modules_path)}:{number}"
            body = ""
            if filename:
                definition_path = self.snapshot / filename
                body = definition_path.read_text(encoding="utf-8-sig")
                location = relative(definition_path)
                if module.get("sha256") and hashlib.sha256(definition_path.read_bytes()).hexdigest() != module["sha256"]:
                    raise ValueError(f"Source checksum mismatch: {location}")
            self.db.execute("INSERT INTO modules VALUES (?,?,?,?,?,?,?)", (
                module["object_id"], qualified, module["type"], status, location,
                module.get("sha256"), bool(RUNTIME_SQL.search(body)),
            ))
            self.search("sql", qualified, f"{module['type']} {status}", body, location)
            if body:
                self.code_edges(self.module_ids[module["object_id"]], body, location, "sql-exec-candidate")

    def import_dependencies(self):
        path = self.snapshot / "dependencies.jsonl"
        for number, row in read_jsonl(path):
            origin = self.module_ids.get(row["referencing_id"])
            if not origin:
                continue
            name = ".".join(str(row[col]) for col in (
                "referenced_server_name", "referenced_database_name",
                "referenced_schema_name", "referenced_entity_name",
            ) if row.get(col))
            object_id = row.get("referenced_id")
            target = self.module_ids.get(object_id)
            if target is None:
                target = f"db-object:{object_id}:{name}" if object_id else f"name:{name}"
            if row.get("is_caller_dependent") or row.get("is_ambiguous"):
                edge_kind = "catalogue-dependent"
            elif target.startswith("sql:") or object_id:
                edge_kind = "catalogue-dependency"
            else:
                edge_kind = "catalogue-name-only"
            self.link(origin, target, edge_kind, name, f"{relative(path)}:{number}")

    def config_rows(self, table, object_ids, object_id):
        yield from object_ids.get(key(object_id), ())
        if table != "SysMetadata":
            return
        for _, group in self.groups.get(key(object_id), ()):
            group_id = key(group.get("MetadataFieldGroupId"))
            for subtable, by_group in self.group_children.items():
                for number, row in by_group.get(group_id, ()):
                    yield subtable, number, row

    def setup_function_data(self):
        meta = self.table("SysMetadata")
        self.meta = by_column(meta, "MetadataId")
        self.children = by_column(meta, "ParentMetadataId")
        self.groups = by_column(self.table("SysMetadataFieldGroup"), "MetadataId")
        self.group_children = {
            name: by_column(self.table(name), "MetadataFieldGroupId")
            for name in ("SysMetadataField", "SysMetadataQuery", "SysMetadataMethod")
        }
        self.txn_ids = {}
        self.txn_names = {}
        self.config = {}
        for table in ("MESTxnObject", "MobileObject"):
            self.txn_ids[table] = by_column(self.table(table), table + "Id")
            self.txn_names[table] = by_column(self.table(table), table + "Name")
            self.config[table] = defaultdict(list)
            for suffix in ("Parameter", "Method", "Specification"):
                subtable = table + suffix
                for number, row in self.table(subtable):
                    self.config[table][key(row.get(table + "Id"))].append((subtable, number, row))
        self.config["SysMetadata"] = defaultdict(list)
        self.mobile_description = by_column(self.table("MobileObject"), "MobileObjectDesc")
        self.sys_objects = by_column(self.table("SysObject"), "ObjectId")
        self.workflow = by_column(self.table("Workflow"), "WorkflowId")
        self.workflow_roots = by_column(self.table("WorkflowRoot"), "WorkflowRootId")
        self.workflow_steps = by_column(self.table("WorkflowStep"), "WorkflowId")
        self.workflow_paths = by_column(self.table("WorkflowPath"), "WorkflowId")
        self.specifications = by_column(self.table("Specification"), "SpecificationId")
        self.parameters = by_column(self.table("SysParameter"), "ParameterName")
        self.ordroid = defaultdict(list)
        for _, row in self.table("OrDroid_MobileObject"):
            for field in ("OrDroidPluginId", "OrDroidPluginCommand", "PluginId", "PluginCommand"):
                if value := key(row.get(field)):
                    self.ordroid[value].append(row)
        self.app_names = {
            key(row.get("ApplicationId")): pick(row, "ApplicationName")
            for _, row in self.table("SysApplication")
        }
        user_groups = {key(row.get("UserGroupId")): key(row.get("ApplicationId"))
                       for _, row in self.table("SysUserGroup")}
        menu_groups = {key(row.get("MenuGroupId")): key(row.get("UserGroupId"))
                       for _, row in self.table("SysMenuGroup")}
        self.app_by_plugin = defaultdict(set)
        for _, row in self.table("SysMenu"):
            group = menu_groups.get(key(row.get("MenuGroupId")))
            app = self.app_names.get(user_groups.get(group))
            if app:
                self.app_by_plugin[key(row.get("PlugInId"))].add(app)

    def metadata_rows(self, root):
        stack = list(self.meta.get(key(root), ()))
        visited = set()
        while stack:
            number, row = stack.pop()
            if number not in visited:
                visited.add(number)
                yield number, row
                stack.extend(reversed(self.children.get(key(row.get("MetadataId")), ())))

    def transaction_rows(self, table, plugin, channel):
        if channel == "OrDroid":
            mappings = []
            for field in ("OrDroidPluginId", "OrDroidPluginCommand"):
                mappings.extend(self.ordroid.get(key(plugin.get(field)), ()))
            for row in mappings:
                name = key(row.get("MobileObjectName"))
                entity = key(row.get("MobileObjectId"))
                if name or entity:
                    matches = self.txn_ids[table].get(entity) or self.txn_names[table].get(name, ())
                    yield name or entity, matches
            return
        parameter = pick(plugin, "PluginParameter")
        names = [pick(row, "ParameterValue") for _, row in self.parameters.get(key(parameter), ())]
        if not names:
            tag = "MESTXN" if table == "MESTxnObject" else "MOBILETXN"
            match = re.search(rf"\[{tag}:([^\]\[]+)", parameter, re.I)
            names = [match[1]] if match else []
        for name in names:
            lookup = key(name)
            matches = self.txn_names[table].get(lookup)
            if not matches and table == "MobileObject":
                matches = self.mobile_description.get(lookup)
            yield name, matches or ()

    def add_config(self, node, table, number, row):
        identity = node, table, number
        if identity in self.indexed_config:
            return self.indexed_config[identity]
        names = {}
        scripts = 0
        for column in CONFIG_SQL:
            value = pick(row, column)
            if not value:
                continue
            source = self.origin(table, number, column)
            label = " ".join(filter(None, (
                pick(row, "MethodName", "MESTxnObjectMethodName", "MobileObjectMethodName",
                     "MethodText", "FieldName", "TxnParameterName", "ParameterName"),
                column, value,
            )))
            targets = self.resolve(value) if BARE_NAME.fullmatch(value) else ()
            if len(targets) == 1:
                self.link(node, targets[0], "configured-sql", label, source)
            elif BARE_NAME.fullmatch(value):
                self.link(node, f"name:{value}", "unresolved-config", label, source)
            else:
                self.code_edges(node, value, source, "config-exec-candidate")
            names[column] = value
        for name, body in row.items():
            if not isinstance(body, str) or not body.strip() or not name.casefold().endswith("script"):
                continue
            script = HOME_DIR / "scripts-export" / table / f"{number}-{name}.cs"
            script.parent.mkdir(parents=True, exist_ok=True)
            script.write_text(body, encoding="utf-8", newline="")
            location = relative(script)
            source = self.origin(table, number, name)
            self.search("script", f"{node} {name}", source, body, location)
            self.link(node, f"script:{location}", "embedded-script", name, source)
            self.code_edges(f"script:{location}", body, location, "script-exec-candidate")
            scripts += 1
        for name, value in row.items():
            if isinstance(value, str) and len(value) <= 500 and re.search(
                r"name|desc|text|prompt|input|parameter|is\w*script|scriptimportdll", name, re.I,
            ):
                names.setdefault(name, value.strip())
        details = {field: value for field, value in names.items() if value}
        if details:
            self.db.execute("INSERT OR IGNORE INTO configuration VALUES (?,?,?)", (
                node, self.origin(table, number), json.dumps(details, ensure_ascii=False),
            ))
        result = " ".join(filter(None, names.values())), scripts
        self.indexed_config[identity] = result
        return result

    def add_function(self, channel, table, number, row):
        prefix = "OrDroid" if channel == "OrDroid" else ""
        command = pick(row, prefix + "PluginCommand")
        if not command:
            return
        plugin_id = pick(row, prefix + "PluginId") or str(number)
        node = f"function:{channel}:{command}:{plugin_id}"
        name = pick(row, prefix + "PluginName")
        filename = pick(row, prefix + "PluginFileName")
        kind = "OrDroid 配置" if prefix else KINDS.get(key(filename), "其他插件")
        source = self.origin(table, number)
        bound = []
        issues = []
        meta = pick(row, "MetadataId")
        if kind in ("静态事务对象", "移动事务对象", "OrDroid 配置"):
            txn_table = "MESTxnObject" if kind == "静态事务对象" else "MobileObject"
            lookups = list(self.transaction_rows(txn_table, row, channel))
            if not lookups:
                issues.append("无事务对象映射")
            for label, matches in lookups:
                if len(matches) != 1:
                    issues.append(f"对象{'缺失' if not matches else '重名'} {label}")
                bound.extend((txn_table, line, item) for line, item in matches)
        elif meta:
            bound = [("SysMetadata", line, item) for line, item in self.metadata_rows(meta)]
            if not bound:
                issues.append(f"元对象未找到 {meta}")
        elif kind != "其他插件":
            issues.append("未配置 MetadataId")
        if kind == "其他插件":
            issues.append("外部插件正文未验证")
        if key(filename) == "pluginexceluplod.dll":
            issues.append("工作台功能页过滤")
        texts = [name, pick(row, prefix + "PluginDescription"), *sorted(self.app_by_plugin[key(plugin_id)])]
        workflow_id = pick(row, "WorkflowId")
        for workflow_line, workflow in self.workflow.get(key(workflow_id), ()):
            workflow_node = f"workflow:{workflow_id}"
            texts.append(pick(workflow, "WorkflowDescription"))
            self.link(node, workflow_node, "configured-workflow", workflow_id,
                      self.origin(table, number, "WorkflowId"))
            for root_line, workflow_root in self.workflow_roots.get(key(workflow.get("WorkflowRootId")), ()):
                root_id = pick(workflow_root, "WorkflowRootId")
                workflow_name = pick(workflow_root, "WorkflowName")
                texts.append(workflow_name)
                self.link(workflow_node, f"workflow-root:{root_id}", "workflow-root", workflow_name,
                          self.origin("WorkflowRoot", root_line))
            for step_line, step in self.workflow_steps.get(key(workflow_id), ()):
                step_id = pick(step, "WorkflowStepId")
                step_name = pick(step, "WorkflowStepName")
                step_node = f"workflow-step:{step_id}"
                self.link(workflow_node, step_node, "workflow-step", step_name,
                          self.origin("WorkflowStep", step_line))
                texts.append(step_name)
                if spec_id := pick(step, "SpecificationId"):
                    self.link(step_node, f"specification:{spec_id}", "workflow-step-specification", spec_id,
                              self.origin("WorkflowStep", step_line, "SpecificationId"))
            for path_line, path in self.workflow_paths.get(key(workflow_id), ()):
                start = pick(path, "WorkflowStepId")
                end = pick(path, "ToWorkflowStepId")
                if start and end:
                    self.link(f"workflow-step:{start}", f"workflow-step:{end}", "workflow-path",
                              pick(path, "WorkflowPathName"), self.origin("WorkflowPath", path_line))
        seen = set()
        scripts = 0
        for object_table, line, obj in bound:
            entity_prefix = "Metadata" if object_table == "SysMetadata" else object_table
            entity_id = pick(obj, entity_prefix + "Id")
            object_name = pick(obj, entity_prefix + "Name")
            description = pick(obj, entity_prefix + "Desc", entity_prefix + "Description", "Description")
            object_node = f"object:{object_table}:{entity_id or line}"
            if object_node in seen:
                continue
            seen.add(object_node)
            evidence = self.origin(object_table, line)
            self.db.execute("INSERT INTO objects VALUES (?,?,?,?,?)",
                            (node, object_node, object_name, description, evidence))
            self.link(node, object_node, "function-object", object_name, evidence)
            if object_table == "SysMetadata":
                for entity_line, entity in self.sys_objects.get(key(obj.get("ObjectId")), ()):
                    entity_name = pick(entity, "ObjectName")
                    texts.append(entity_name)
                    self.link(object_node, f"logical-object:{pick(entity, 'ObjectId')}",
                              "configured-data-object", entity_name, self.origin("SysObject", entity_line))
            parent = pick(obj, "ParentMetadataId")
            if object_table == "SysMetadata" and parent and parent != entity_id:
                self.link(f"object:SysMetadata:{parent}", object_node, "metadata-child", object_name, evidence)
            linked_rows = [(object_table, line, obj),
                           *self.config_rows(object_table, self.config[object_table], entity_id)]
            texts.extend((object_name, description))
            for config_table, config_line, data in linked_rows:
                summary, count = self.add_config(object_node, config_table, config_line, data)
                texts.append(summary)
                scripts += count
                if spec_id := pick(data, "SpecificationId"):
                    for spec_line, spec in self.specifications.get(key(spec_id), ()):
                        spec_name = pick(spec, "SpecificationDescription") or spec_id
                        texts.append(spec_name)
                        self.link(object_node, f"specification:{spec_id}", "transaction-specification",
                                  spec_name, self.origin("Specification", spec_line))
        warning = "；".join(dict.fromkeys(issues))
        self.db.execute("INSERT INTO functions VALUES (?,?,?,?,?,?,?,?,?,?)",
                        (node, channel, command, name, kind, filename, len(seen), scripts, source, warning))
        self.search("function", f"{command} {name}", f"{channel} {kind} {filename} {warning}",
                    "\n".join(filter(None, texts)), source)

    def import_functions(self):
        self.setup_function_data()
        for number, row in self.table("SysPlugIn"):
            if key(row.get("PluginCommand")) != "oplug":
                self.add_function("PC", "SysPlugIn", number, row)
        for number, row in self.table("OrDroidPlugin"):
            self.add_function("OrDroid", "OrDroidPlugin", number, row)
        # Preserve scripts configured on objects without a current plugin binding.
        for table, prefix in (("SysMetadata", "Metadata"), ("MESTxnObject", "MESTxnObject")):
            for number, row in self.table(table):
                if pick(row, "ObjectScript"):
                    object_id = pick(row, prefix + "Id")
                    node = f"object:{table}:{object_id or number}"
                    self.add_config(node, table, number, row)


def make_report(db):
    totals = Counter()
    current = {}
    visible = {}
    order = (*KINDS.values(), "其他插件", "OrDroid 配置")
    sections = {kind: [] for kind in order}
    for channel, command, name, kind, count, scripts, source, issues, filename in db.execute(
        "SELECT channel,command,name,kind,object_count,script_count,source,issues,plugin_file "
        "FROM functions ORDER BY command COLLATE NOCASE, id"
    ):
        totals[channel, kind] += 1
        if channel == "PC":
            current[key(command)] = command
            if key(filename) != "pluginexceluplod.dll":
                visible[key(command)] = command
        values = [command, name, str(count), str(scripts), f"`{source}`", issues]
        sections[kind].append("| " + " | ".join(value.replace("|", r"\|").replace("\n", " ") for value in values) + " |")
    historical = historical_commands()
    changes = [
        "按工作台规则，正式快照新增命令 " + ("、".join(sorted(visible[k] for k in visible.keys() - historical.keys())) or "无"),
        "按工作台规则，旧网页独有命令 " + ("、".join(sorted(historical[k] for k in historical.keys() - visible.keys())) or "无"),
    ]
    counts = [f"- {kind} {sum(n for (_, k), n in totals.items() if k == kind):,}" for kind in order]
    statuses = [
        f"- SQL 模块 {status} {n:,}" for status, n in db.execute(
            "SELECT status, count(*) FROM modules GROUP BY status ORDER BY status")
    ]
    missing = db.execute("SELECT count(*) FROM functions WHERE object_count=0 AND kind!='其他插件'").fetchone()[0]
    summary = [
        "# 基板功能目录", "",
        f"正式快照中 PC 唯一命令 {len(current):,}，工作台可见 {len(visible):,}，仓库网页旧快照 {len(historical):,}。"
        "分类统计为插件记录数。证据列是快照 JSONL 文件及行数。", "",
        *counts, *statuses, f"- 对象未解析的配置型插件 {missing:,}", "",
        *changes, "",
        "快照时间、来源、条数及导出缺口见 [manifest.json](snapshot/manifest.json)。", "",
    ]
    for kind, rows in sections.items():
        summary.extend((f"## {kind}", "", "| 命令 | 名称 | 对象 | 脚本 | 配置证据 | 待核实 |",
                        "| --- | --- | ---: | ---: | --- | --- |", *rows, ""))
    (HOME_DIR / "catalog.md").write_text("\n".join(summary), encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--snapshot", type=Path, default=HOME_DIR / "snapshot")
    args = parser.parse_args()
    snapshot = args.snapshot.resolve()
    manifest = json.loads((snapshot / "manifest.json").read_text(encoding="utf-8-sig"))
    artifact = HOME_DIR / "jiban.sqlite"
    temporary = HOME_DIR / "jiban.building.sqlite"
    temporary.unlink(missing_ok=True)
    with sqlite3.connect(temporary) as db:
        index = Index(db, snapshot)
        index.snapshot_db = key(manifest.get("database") or "OrBitXIZC")
        index.import_modules()
        index.import_dependencies()
        index.import_functions()
        make_report(db)
    db.close()
    temporary.replace(artifact)
    print(artifact)


if __name__ == "__main__":
    main()
