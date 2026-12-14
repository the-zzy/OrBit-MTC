"""Build and search the Jiban troubleshooting index. All commands run offline."""

import argparse
from collections import Counter, defaultdict, deque
import csv
from functools import lru_cache
import json
from pathlib import Path
import re
import sqlite3
import unicodedata
from urllib.parse import quote


BASE = Path(__file__).resolve().parent
OUT = BASE / "triage"
LOG = BASE.parents[1] / "tasks/jiban-mes-prod/ops/business-flow-audit/telemetry/01-event-log-coverage.json"
PRIORITIES = {
    "P1": "生产中断或关键数据错误时优先",
    "P2": "常规业务排查",
    "P3": "查询、展示或局部配置",
    "U": "待确认影响",
}
CORE_TABLES = {
    "生产与过站": {
        "MO", "MOItem", "MOItemLot", "Lot", "DataChainStart", "DataChainMove", "WorkflowStack",
        "WorkflowStep", "WorkflowPath", "Workflow", "Specification", "LotOnSMT", "PCBOnSMT",
        "MOLotOnRecord", "SMTOnLineVerify", "DCBotMinScan",
    },
    "库存与发运": {
        "PickingListItemLot", "MaterialIssuanceItemLot", "MaterialIssuanceItem", "WW_RMInventory",
        "WW_FGInventory", "DataChainInStorage", "DeliveryRelease", "DeliveryOrder", "DeliveryOrderItem",
        "ShipBox", "ShipPallet", "DIPFGLotLog",
    },
    "质量拦截与追溯": {
        "WorkflowDefect", "WorkflowDefectItem", "DCRepairRecord", "IQCCheckinLot", "OQAOrder",
        "OQCOrderTV", "DIPFGLotQCConfirm",
    },
    "公共配置与权限": {
        "SysPlugIn", "OrDroidPlugin", "SysMenu", "SysMenuGroup", "SysMetadata", "SysUserGroup",
        "SysUser", "SysUser_Group", "SysParameter",
    },
}
OTHER_DOMAINS = {
    "来料与采购": {"PO", "POItem", "VendorDelivery", "VendorDeliveryRes", "VendorDeliveryItemLot"},
    "物料与辅料": {"AccessoryStir", "AccessoryGetUse", "AccessoryIssue", "AccessoryOutRefrigerator", "CKDPackingBox"},
    "设备与点检": {"AssetDetail", "AgingCabinetLoadMaintLog", "AgingCabinetLoad", "Equipment", "Resource"},
    "质量报表": {"AOIUploadData", "DCStoveStationScan", "DailyReportDetail"},
}
TABLE_DOMAINS = {table.casefold(): domain for domain, tables in {**CORE_TABLES, **OTHER_DOMAINS}.items()
                 for table in tables}
CRITICAL = {table.casefold() for tables in CORE_TABLES.values() for table in tables}
AUDIT_TABLES = {
    "syseventlog", "sqlprocedureissuelog", "procexeclog", "sqlerrorlog",
    "sysmodifyhistory", "interfaceexeclog", "dataimportprojectexelog",
}
KEY_FIELDS = (
    "MOId", "MOName", "WorkcenterId", "WorkflowId", "WorkflowStepId", "NextWorkflowStepId",
    "SpecificationId", "LotId", "LotSN", "BoxSN", "PalletSN", "DIPFGLotSN", "PickingListId",
    "DeliveryOrderId", "POItemId", "ProductId", "StorageStatus", "LotStatus", "IsCancel",
    "PluginId", "MetadataId", "UserGroupId", "IsActivity", "AssetNum", "LoadCode",
    "AssetDetailId", "AccessoryBarcodeScan", "WorkOrderB", "CartNo", "PCBBarcode",
    "CKDBoxSN", "KDPalletInfoId", "BrazilMatIssueId", "PalletRFID",
    "ConfirmResult", "ConfirmStatus", "IsConfirmed", "IsStorage",
)
# These names and actions have manual business evidence in the repository.
REVIEWED = {
    "生产与过站": {
        "DSSS", "SMTP", "SMTPU", "SMTU", "SMTM", "SMTPC", "CKPCB", "MOSTD", "MO", "MSTD",
        "DIPU", "DIPTE", "SPEC", "WKF", "MWKF", "WKFA", "WKFDI", "WKFT",
    },
    "质量拦截与追溯": {"WIPR", "DCSR", "DCSS", "DCAV", "DCCJA", "DCFTC", "OQAO", "OQAC", "IQCDO", "FGQAC"},
    "库存与发运": {
        "VEDD", "VEDO", "MTIS", "MSAXX", "MLTSA", "POLA", "DCPA", "DCPF", "DCPP", "FGIS",
        "FIRG", "APIGA", "FGDS", "FGDSA", "DIPDL", "PCBIS", "CKDF", "ALFL", "ASOS",
    },
    "公共配置与权限": {"PLUG", "META"},
}
BOOKS = {
    "生产与过站": ("production.md", "生产、过站和质量专项"),
    "质量拦截与追溯": ("production.md", "生产、过站和质量专项"),
    "库存与发运": ("logistics.md", "仓储、出入库和接口专项"),
    "来料与采购": ("logistics.md", "仓储、出入库和接口专项"),
    "公共配置与权限": ("platform.md", "平台、权限和工作流专项"),
}
CURATED = {command: domain for domain, commands in REVIEWED.items() for command in commands}
WRITES = {
    "insert-target": "新增", "update-target": "修改", "delete-target": "删除",
    "merge-target": "合并写入", "select-into-target": "创建并写入",
}


def read_jsonl(path):
    with path.open(encoding="utf-8-sig") as source:
        yield from map(json.loads, source)


def canonical(name, database):
    parts = [part.strip().strip("[]\"").casefold() for part in name.split(".")]
    if len(parts) == 3 and parts[0] == database:
        parts = parts[1:]
    if not parts or len(parts) > 2 or not all(parts) or parts[-1].startswith(("#", "@")):
        return ""
    return ".".join(parts)


def references(rows, name_field, id_field):
    lookup = defaultdict(set)
    for row in rows:
        name = row[name_field]
        if "schema" in row:
            lookup[f"{row['schema']}.{name}".casefold()].add(row[id_field])
        elif "." in name:
            lookup[name.casefold()].add(row[id_field])
        lookup[name.rsplit(".", 1)[-1].casefold()].add(row[id_field])
    return lookup


def single(lookup, name):
    candidates = lookup.get(name, ())
    return next(iter(candidates)) if len(candidates) == 1 else None


def action_rank(label):
    ranks = (
        ("SQLDoTxn", "SQLDoMethod", "DTxnSubmitTxn"), ("MainSave", "MainDelete"),
        ("ObjectScript",), ("MainView", "TreeView", "SubTreeView"),
    )
    return next((index for index, keywords in enumerate(ranks)
                 if any(word in label.split() for word in keywords)), len(ranks))


def effect_order(action):
    nested = action.get("script_sql", ())
    writes = [effect for part in (action, *nested) for effect in part.get("writes", ()) if not effect["audit"]]
    return (bool(action.get("stops_at")), not any(effect["critical"] for effect in writes),
            not writes, action_rank(action["action"]), action["object"], action["action"])


class Evidence:
    def __init__(self, db):
        self.modules = {row["object_id"]: dict(row) for row in db.execute("SELECT * FROM modules")}
        self.nodes = {f"sql:{obj_id}": obj_id for obj_id in self.modules}
        self.by_path = {row["file"]: obj_id for obj_id, row in self.modules.items()}
        objects = read_jsonl(BASE / "snapshot/objects.jsonl")
        self.tables = {row["object_id"]: row for row in objects if row["type"].strip() == "U"}
        self.keys = defaultdict(list)
        for row in read_jsonl(BASE / "snapshot/columns.jsonl"):
            if row["object_id"] in self.tables and row["name"] in KEY_FIELDS:
                self.keys[row["object_id"]].append(row["name"])
        self.table_names = references(self.tables.values(), "name", "object_id")
        self.module_names = references(self.modules.values(), "qualified", "object_id")
        self.object_actions = defaultdict(list)
        self.reads = defaultdict(set)
        self.writes = defaultdict(dict)
        self.unknown_writes = defaultdict(set)
        self.calls = defaultdict(dict)
        self.messages = defaultdict(list)
        self.unconditional_return = {}
        self.script_hints = defaultdict(list)
        self.script_calls = defaultdict(list)
        self.scripts_with_errors = set()
        self.release_state = {}
        for table in ("SysPlugIn", "OrDroidPlugin"):
            path = BASE / "snapshot/tables" / (table + ".jsonl")
            for index, plugin in enumerate(read_jsonl(path), 1):
                flags = {key: plugin[key] for key in ("IsActivity", "IsHidden") if plugin.get(key) is not None}
                self.release_state[f"snapshot/tables/{table}.jsonl:{index}"] = flags
        self.activity = Counter()
        if LOG.is_file():
            for row in json.loads(LOG.read_text(encoding="utf-8-sig"))["rows"]:
                if row["dimension"] == "candidate_command" and row["command"]:
                    self.activity[row["command"]] += row["rows_30d"]
        self.read_index(db)
        self.read_source()

    def read_index(self, db):
        for origin, target, kind, label, source in db.execute(
            "SELECT origin,target,kind,label,source FROM edges ORDER BY origin, label, source"
        ):
            if kind in ("configured-sql", "embedded-script", "unresolved-config"):
                self.object_actions[origin].append((target, kind, label, source))
            elif kind == "script-exec-candidate" and target in self.nodes:
                self.script_calls[origin.removeprefix("script:")].append((self.nodes[target], label, source))
            elif kind == "catalogue-dependency" and target.startswith("db-object:") and origin in self.nodes:
                object_id = int(target.split(":", 2)[1])
                if object_id in self.tables:
                    self.reads[self.nodes[origin]].add(object_id)

    def read_source(self):
        database = json.loads((BASE / "snapshot/manifest.json").read_text(encoding="utf-8-sig"))["database"].casefold()
        literal = re.compile(r"N?'((?:[^']|'')*)'")
        with (BASE / "logic-events.tsv").open(encoding="utf-8", newline="") as stream:
            for row in csv.DictReader(stream, delimiter="\t", quoting=csv.QUOTE_NONE):
                file, kind, text = (row[key] for key in ("file", "kind", "text"))
                line = int(row["line"])
                obj = self.by_path.get(file)
                if obj is not None:
                    if kind in WRITES:
                        name = canonical(text, database)
                        resolved = single(self.table_names, name)
                        if resolved is not None:
                            self.writes[obj].setdefault((resolved, WRITES[kind]), line)
                        elif name or (text and not text.strip().lstrip("[\"").startswith(("#", "@"))):
                            self.unknown_writes[obj].add(text)
                    elif kind == "call-target":
                        target = single(self.module_names, canonical(text, database))
                        if target is not None and target != obj:
                            self.calls[obj].setdefault(target, line)
                    elif kind == "return" and not row["scope"] and self.modules[obj]["type"].strip() == "P":
                        self.unconditional_return[obj] = min(self.unconditional_return.get(obj, line), line)
                    elif kind in {"error", "message"} and len(self.messages[obj]) < 14:
                        for match in literal.findall(text):
                            message = match.replace("''", "'").strip()
                            if len(message) > 5 and any("\u4e00" <= ch <= "\u9fff" for ch in message):
                                self.messages[obj].append((message[:140], line))
                elif file.startswith("scripts-export/"):
                    if kind == "parse-error":
                        self.scripts_with_errors.add(file)
                    elif kind in {"script-call", "script-assignment"} and len(self.script_hints[file]) < 8:
                        if re.search(r"SerialPort|TCP|File\.|Directory\.|ReadLine|Print|WebService|ServerMessage|MessageBox", text, re.I):
                            self.script_hints[file].append((text[:150], line))
        self.skip_unreachable_effects()

    def skip_unreachable_effects(self):
        for obj, stop in self.unconditional_return.copy().items():
            has_later_effect = any(
                line > stop for line in (*self.calls.get(obj, {}).values(), *self.writes.get(obj, {}).values())
            )
            if not has_later_effect:
                del self.unconditional_return[obj]
                continue
            text = (BASE / self.modules[obj]["file"]).read_text(encoding="utf-8-sig")
            if re.search(r"\bGOTO\b", text, re.I):
                del self.unconditional_return[obj]
                continue
            self.calls[obj] = {target: line for target, line in self.calls.get(obj, {}).items() if line <= stop}
            self.writes[obj] = {target: line for target, line in self.writes.get(obj, {}).items() if line <= stop}
            self.messages[obj] = [(msg, line) for msg, line in self.messages.get(obj, ()) if line <= stop]

    def target_detail(self, table):
        item = self.tables[table]
        name = f"{item['schema']}.{item['name']}"
        return {"table": name, "keys": self.keys[table][:8],
                "domain": TABLE_DOMAINS.get(item["name"].casefold(), ""),
                "critical": item["name"].casefold() in CRITICAL,
                "audit": item["name"].casefold() in AUDIT_TABLES}

    def module_effects(self, entry):
        seen = {entry}
        queue = deque([(entry, ())])
        effects = {}
        while queue:
            obj, via = queue.popleft()
            module = self.modules[obj]
            for (table, operation), line in self.writes.get(obj, {}).items():
                effect = self.target_detail(table)
                if effect["table"].casefold() == "dbo.sysobject" and module["qualified"].casefold() == "dbo.sysgetobjectpkid":
                    effect["audit"] = True
                effect.update(operation=operation, module=module["qualified"], source=f"{module['file']}:{line}",
                              via=list(via))
                effects.setdefault((effect["table"], operation), effect)
            if len(via) == 2:
                continue
            for sub in self.calls.get(obj, {}):
                if sub not in seen:
                    seen.add(sub)
                    queue.append((sub, (*via, module["qualified"])))
        return sorted(effects.values(), key=lambda effect: (
            effect["audit"], not effect["critical"], len(effect["via"]), effect["table"], effect["operation"],
        ))

    def profile(self, row, objects):
        result = dict(row)
        result["release_state"] = self.release_state.get(row["source"], {})
        result["actions"] = []
        results = result["actions"]
        if LOG.is_file():
            result["events_30d"] = self.activity[row["command"]]
        for obj in objects:
            for target, kind, label, source in self.object_actions.get(obj["node"], ()):
                action = {"object": obj["name"], "action": label, "config": source, "kind": kind}
                if target in self.nodes:
                    module_id = self.nodes[target]
                    module = self.modules[module_id]
                    action.update(self.module_action(module_id))
                    if module["status"] != "readable":
                        action["gap"] = "SQL 正文不可见"
                elif kind == "embedded-script":
                    script = target.removeprefix("script:")
                    direct = self.script_calls.get(script, ())
                    action.update(source=script, script_hints=self.script_hints.get(script, ()),
                                  script_sql=[
                                      {**self.module_action(module_id), "call_site": call_site}
                                      for module_id, _, call_site in dict.fromkeys(direct)
                                  ])
                    if script in self.scripts_with_errors:
                        action["gap"] = "客户端脚本有语法诊断"
                    elif not direct:
                        action["gap"] = "脚本未识别直接 EXEC，需按客户端事件确认"
                elif kind == "unresolved-config":
                    action["gap"] = "配置指向的 SQL 无法唯一匹配"
                results.append(action)
        results.sort(key=effect_order)
        classify(result)
        return result

    def module_action(self, module_id):
        module = self.modules[module_id]
        refs = [self.target_detail(table) for table in self.reads.get(module_id, ())]
        refs.sort(key=lambda item: (item["audit"], not item["critical"], item["table"]))
        return {
            "module": module["qualified"], "module_id": module_id, "source": module["file"],
            "dynamic": bool(module["dynamic_sql"]), "writes": self.module_effects(module_id),
            "tables": refs, "messages": self.messages.get(module_id, ()),
            "unknown_writes": sorted(self.unknown_writes.get(module_id, ())),
            "stops_at": self.unconditional_return.get(module_id),
        }


def all_actions(profile):
    for action in profile["actions"]:
        yield action
        yield from action.get("script_sql", ())


def classify(profile):
    activities = tuple(all_actions(profile))
    evidence = [item for action in activities for item in action.get("writes", ()) if not item["audit"]]
    central = [item for item in evidence if item["critical"]]
    direct_critical = [item for item in central if not item["via"]]
    real_actions = [action for action in activities if action.get("module") or
                    action.get("kind") == "embedded-script"]
    reviewed = profile["channel"] == "PC" or profile["command"] == "CKDF"
    confirmed = profile["command"] in CURATED and reviewed
    domain = CURATED[profile["command"]] if confirmed else None
    related_domains = Counter(item["domain"] for action in activities
                              for item in (*action.get("writes", ()), *action.get("tables", ()))
                              if item["domain"])
    if domain is None and central:
        domain = central[0]["domain"]
    if domain is None and related_domains:
        domain = related_domains.most_common(1)[0][0]
    profile["domain"] = domain or "按功能对象定位"
    profile["reviewed_mainline"] = confirmed
    if confirmed:
        priority, reason = "P1", "已核对主链、质量拦截或全局配置入口"
    elif direct_critical:
        priority, reason = "P1", "入口过程含关键数据写入 " + "、".join(dict.fromkeys(item["table"] for item in direct_critical[:4]))
    elif not real_actions or all(action.get("gap") and not action.get("module") for action in real_actions):
        priority, reason = "U", "可读源码不足以判定业务后果"
    elif central:
        priority, reason = "P2", "下游调用可写关键数据，需确认是否执行该分支 " + "、".join(
            dict.fromkeys(item["table"] for item in central[:4]))
    elif evidence:
        priority, reason = "P2", "源码存在业务表写入 " + "、".join(dict.fromkeys(item["table"] for item in evidence[:4]))
    elif profile.get("events_30d", 0) >= 30:
        priority, reason = "P2", "历史日志事件较多，影响范围值得优先核对"
    elif any(action.get("dynamic") or action.get("gap") or action.get("unknown_writes") for action in activities):
        priority, reason = "U", "含动态路径或正文缺口，写入边界待核"
    else:
        priority, reason = "P3", "本次可见入口以查询或展示为主"
    profile.update(priority=priority, reason=reason)


def markdown(text):
    return str(text or "").replace("|", r"\|").replace("\r", " ").replace("\n", " ")


def source_link(source):
    path, _, suffix = source.partition(":")
    line = re.match(r"\d+", suffix)
    return "[源码" + (f" L{line[0]}" if line else "") + f"](../../{quote(path, safe='/._-')}" + (
        f"#L{line[0]})" if line else ")"
    )


def doc_name(command):
    return quote(command, safe="-_").replace(".", "%2E")


def logic_link(row):
    return f"[逐动作逻辑](../../logic/{row['channel']}/{quote(doc_name(row['command']), safe='-_')}.md)"


def action_first(action, focus=None):
    if stop := action.get("stops_at"):
        return f"核对第 {stop} 行无条件返回；后续写入分支在该定义下不可达"
    writes = [item for item in action.get("writes", ()) if not item["audit"]]
    if not writes:
        writes = [item for sub in action.get("script_sql", ()) for item in sub["writes"] if not item["audit"]]
    table = focus or next(iter(writes or action.get("tables", ())), None)
    if table:
        keys = "、".join(table["keys"])
        return f"按实际输入关联 `{table['table']}`" + (f"，优先核对 `{keys}`" if keys else "")
    if action.get("kind") == "embedded-script":
        return "确认触发事件、脚本启用开关与现场输入，再对照客户端调用"
    if action.get("module"):
        return "确认动作实参，按过程分支核对返回消息和筛选条件"
    return "确认发布渠道、对象绑定和过程定义可见性"


def write_profile(row):
    path = OUT / row["channel"] / (doc_name(row["command"]) + ".md")
    path.parent.mkdir(parents=True, exist_ok=True)
    lines = [
        f"# {row['command']} {markdown(row['name'])}", "",
        f"{row['channel']} · {row['kind']} · {row['priority']} {PRIORITIES[row['priority']]} · {row['domain']}。", "",
        f"分级依据：{row['reason']}。", "",
        f"{logic_link(row)} · {source_link(row['source'])}", "",
    ]
    if state := row["release_state"]:
        flags = [f"{name}=`{value}`" for name, value in state.items()]
        lines.extend(("快照发布标记：" + "、".join(flags) + "。", ""))
    if "events_30d" in row:
        lines.extend((f"近 30 天已归属事件 {row['events_30d']:,} 行。同命令跨渠道共用统计。", ""))
    if row["issues"]:
        lines.extend((f"当前配置或源码缺口：{markdown(row['issues'])}。", ""))
    if book := BOOKS.get(row["domain"]):
        if (BASE / "triage-reviewed" / book[0]).exists():
            lines.extend((f"[{book[1]}](../../triage-reviewed/{book[0]})", ""))
    if not row["actions"]:
        lines.append("首查发布渠道与对象配置。若入口由外部制品提供，继续核对部署版本和运行日志。")
    for action in row["actions"]:
        heading = markdown(f"{action['object']} · {action['action']}")
        lines.extend((f"## {heading}", "", f"首查：{action_first(action)}。 {source_link(action['config'])}", ""))
        if action.get("gap"):
            lines.extend((action["gap"] + "。", ""))
        if action.get("source"):
            src = action["source"]
            _, separator, suffix = src.partition(":")
            first = src.partition(":")[0]
            anchor = f"#L{re.match(r'[0-9]+', suffix)[0]}" if separator and re.match(r"[0-9]+", suffix) else ""
            lines.extend((f"[打开入口源码](../../{quote(first, safe='/._-')}{anchor})", ""))
        logical_actions = [action] + list(action.get("script_sql", ()))
        for part in logical_actions:
            if part.get("module"):
                lines.extend((f"过程 `{part['module']}`。 [参数与分支](../../logic/modules/{part['module_id']}.md)", ""))
            if stop := part.get("stops_at"):
                lines.append(f"- 该过程在 L{stop} 无条件返回，后续代码中的读写未纳入排查分级。")
            for item in part.get("writes", ()):
                tag = " → ".join(item["via"]) + " → " if item["via"] else ""
                effect_path, _, suffix = item["source"].partition(":")
                lines.append(f"- 可能{item['operation']} `{item['table']}`。 {tag}{item['module']}。 "
                             f"[L{suffix}](../../{quote(effect_path, safe='/._-')}#L{suffix})")
            if part.get("messages"):
                lines.append("- 可搜索的消息：" + "、".join(markdown(message) for message, _ in part["messages"][:6]) + "。")
            if part.get("dynamic"):
                lines.append("- 有动态 SQL 迹象，需按实参核对具体调用目标。")
            if part.get("unknown_writes"):
                lines.append("- 需展开别名、CTE 或外部对象确认写入目标：" +
                             "、".join(markdown(name) for name in part["unknown_writes"][:8]) + "。")
        for hint, line in action.get("script_hints", ()):
            lines.append(f"- 客户端线索 `{markdown(hint)}`。 [L{line}](../../{action['source']}#L{line})")
        lines.append("")
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def build():
    OUT.mkdir(exist_ok=True)
    db_path = BASE / "jiban.sqlite"
    with sqlite3.connect(db_path.as_uri() + "?mode=ro", uri=True) as db:
        db.row_factory = sqlite3.Row
        evidence = Evidence(db)
        bound = defaultdict(list)
        for obj in db.execute("SELECT * FROM objects ORDER BY name"):
            bound[obj["function_id"]].append(obj)
        profiles = [evidence.profile(row, bound[row["id"]]) for row in db.execute(
            "SELECT * FROM functions ORDER BY command COLLATE NOCASE,channel"
        )]
    profiles.sort(key=lambda row: (row["priority"], not row["reviewed_mainline"],
                                   -row.get("events_30d", 0), row["command"], row["channel"]))
    counts = Counter(row["priority"] for row in profiles)
    with (OUT / "index.jsonl").open("w", encoding="utf-8") as stream:
        for row in profiles:
            write_profile(row)
            stream.write(json.dumps(row, ensure_ascii=False, separators=(",", ":")) + "\n")
    lines = [
        "# 基板全功能排查索引", "",
        "分级用于确定默认排查顺序。实际故障按影响范围、是否停线、是否错账、是否仍在持续来判断。"
        "日志是 2026-12-11 采集的近 30 天可归属事件，同一命令跨渠道合计。", "",
        "[排查手册与分级规则](../troubleshooting.md)", "",
        "每个优先级内先列入已核对的主链入口，再按已归属事件数排序。", "",
    ]
    for priority, label in PRIORITIES.items():
        lines.extend((f"## {priority} {label}（{counts[priority]}）", "",
                      "| 命令与功能 | 渠道 | 涉及业务 | 30 天事件 | 分级依据 |",
                      "| --- | --- | --- | ---: | --- |"))
        for row in profiles:
            if row["priority"] != priority:
                continue
            page = quote(doc_name(row["command"]), safe="-_")
            name = f"{row['command']} {markdown(row['name'])}"
            events = f"{row['events_30d']:,}" if "events_30d" in row else "—"
            lines.append(f"| [{name}]({row['channel']}/{page}.md) | {row['channel']} | "
                         f"{row['domain']} | {events} | {markdown(row['reason'])} |")
        lines.append("")
    (OUT / "README.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"{len(profiles)} function profiles", dict(counts))


@lru_cache(maxsize=8192)
def normalize(value):
    value = unicodedata.normalize("NFKC", value).strip().casefold()
    return "".join(value.split()).removeprefix("servermessage:")


def same_identifier(needle, value):
    name = normalize(value).replace("[", "").replace("]", "")
    candidate = needle.replace("[", "").replace("]", "")
    return bool(candidate and (candidate == name or candidate == name.rsplit(".", 1)[-1]))


def matched_part(needle, part, writes_only):
    """Return the strongest evidence in one SQL or script action."""
    evidence = []
    for effect in part.get("writes", ()):
        name = effect["table"]
        if same_identifier(needle, name):
            via = f"（经 {' → '.join(effect['via'])}）" if effect["via"] else ""
            evidence.append((2 + bool(via), f"{effect['operation']} {name}{via}", effect["source"], effect))
    if writes_only:
        return min(evidence, key=lambda hit: hit[:3], default=None)
    module = part.get("module", "")
    module_exact = same_identifier(needle, module)
    if module and (module_exact or needle in normalize(module)):
        score = 1 if module_exact else 5
        evidence.append((score, module, part["source"], None))
    for message, line in part.get("messages", ()):
        normalized = normalize(message)
        if needle == normalized:
            score = 1
        elif needle in normalized:
            score = 4
        elif len(normalized) >= 6 and normalized in needle:
            score = 5
        else:
            continue
        evidence.append((score, message, f"{part['source']}:{line}", None))
    for ref in part.get("tables", ()):
        if same_identifier(needle, ref["table"]):
            evidence.append((6, f"关联 {ref['table']}", part["source"], ref))
    for hint, line in part.get("script_hints", ()):
        if needle in normalize(hint):
            evidence.append((7, hint[:100], f"{part['source']}:{line}", None))
    return min(evidence, key=lambda hit: hit[:3], default=None)


def action_filter(needle, action, exact=False):
    label = action["action"]
    fields = [label, *label.split(maxsplit=1)[:1], action["object"], action.get("module", "")]
    fields.extend(child["module"] for child in action.get("script_sql", ()))
    if exact:
        return any(same_identifier(needle, field) for field in fields)
    return any(needle in normalize(field) for field in fields)


def row_matches(needle, row, action_name="", writes_only=False):
    actions = row["actions"]
    if action_name:
        actions = ([action for action in actions if action_filter(action_name, action, exact=True)]
                   or [action for action in actions if action_filter(action_name, action)])
    if action_name and not actions:
        return []
    if not writes_only and needle in (normalize(row["command"]), normalize(row["name"])):
        return [(0, action, action, "", action.get("config", row["source"]), None)
                for action in (actions if action_name else actions[:1]) or [{}]]
    matches = []
    for action in actions:
        candidates = []
        parts = [action, *action.get("script_sql", ())]
        for part in parts:
            if hit := matched_part(needle, part, writes_only):
                score, label, source, focus = hit
                candidates.append((score, action, part, label, source, focus))
        if not writes_only and action_filter(needle, action):
            candidates.append((7, action, action, "命中动作或对象", action["config"], None))
        if candidates:
            matches.append(min(candidates, key=lambda hit: hit[0]))
    if matches:
        return matches if action_name else [min(matches, key=lambda hit: hit[0])]
    if writes_only:
        return []
    action = next(iter(actions), {})
    if needle in normalize(row["command"]) or needle in normalize(row["name"]):
        return [(8, action, action, "命中命令或名称", row["source"], None)]
    if not action_name and needle in normalize(row["domain"]):
        return [(9, action, action, "命中业务域", row["source"], None)]
    return []


def show_match(row, match):
    _, action, part, found, source, focus = match
    page = OUT / row["channel"] / (doc_name(row["command"]) + ".md")
    print(f"{row['priority']} {row['channel']} {row['command']} {row['name']}")
    if action:
        print(f"  动作：{action['object']} · {action['action']}")
        print(f"  首查：{action_first(part, focus)}")
    elif row["issues"]:
        print(f"  缺口：{row['issues']}")
    if found:
        print(f"  命中：{found} [{source}]")
    elif action:
        print(f"  证据：{source}")
    print(f"  {page}")


def search(args):
    needle = normalize(args.text)
    action_name = normalize(args.action) if args.action else ""
    index = OUT / "index.jsonl"
    if not index.is_file():
        raise SystemExit("排查索引未生成，请先运行 triage.py build。")
    matches = []
    shared = defaultdict(set)
    for row in read_jsonl(index):
        if (args.channel and row["channel"] != args.channel) or (args.priority and row["priority"] != args.priority):
            continue
        for match in row_matches(needle, row, action_name, args.writes):
            order = (match[0], row["priority"], -row.get("events_30d", 0), row["command"], row["channel"])
            matches.append((order, row, match))
            if match[3] and match[0] < 7:
                shared[match[4]].add((row["channel"], row["command"]))
    if not matches:
        print("未匹配到证据。可缩短报错片段、核对 PC/OrDroid 渠道，或从 troubleshooting.md 按症状定位。")
        return
    if action_name and len(matches) > 1:
        print(f"命中 {len(matches)} 个动作绑定。核对实际页签或过程。")
    shown_shared = set()
    for _, row, match in sorted(matches, key=lambda entry: entry[0])[:args.limit]:
        show_match(row, match)
        source = match[4]
        if source in shown_shared or len(shared[source]) <= 1:
            continue
        shown_shared.add(source)
        options = sorted(shared[source] - {(row["channel"], row["command"])})
        alternatives = "、".join(f"{channel} {command}" for channel, command in options[:5])
        suffix = f" 等 {len(options)} 个" if len(options) > 5 else ""
        print(f"  同一证据还匹配：{alternatives}{suffix}")


def route(text, limit):
    symptoms = json.loads((BASE / "triage-cases.json").read_text(encoding="utf-8"))
    needle = normalize(text)
    matches = []
    for item in symptoms:
        phrases = [phrase for phrase in item["match"] if normalize(phrase) in needle]
        if phrases:
            matches.append((max(map(len, phrases)), len(phrases), item))
    if not matches:
        print("现有症状卡未命中。请用 find 搜索实际命令、较短的报错片段或过程名。")
        return
    for _, _, item in sorted(matches, key=lambda result: result[:2], reverse=True)[:limit]:
        print(item["title"])
        print("  入口：" + item["entry"])
        print("  首查：" + item["check"])
        print("  判读：" + item["interpret"])
        for source in item["evidence"]:
            print("  证据：" + source)


def review_queue(limit):
    index = OUT / "index.jsonl"
    if not index.is_file():
        raise SystemExit("排查索引未生成，请先运行 triage.py build。")
    candidates = [row for row in read_jsonl(index) if row["priority"] == "U"]
    candidates.sort(key=lambda row: (-row.get("events_30d", 0), row["command"], row["channel"]))
    for row in candidates[:limit]:
        gaps = []
        if row["issues"]:
            gaps.append(row["issues"])
        for action in all_actions(row):
            if action.get("gap"):
                gaps.append(action["gap"])
            if action.get("dynamic"):
                gaps.append("确认动态 SQL 实参")
            if action.get("unknown_writes"):
                gaps.append("确认实际写入对象")
        path = OUT / row["channel"] / (doc_name(row["command"]) + ".md")
        frequency = row.get("events_30d", "无统计")
        print(f"{row['channel']} {row['command']} {row['name']} · 30 天事件 {frequency}")
        print(f"  待补：{'；'.join(dict.fromkeys(gaps)) or row['reason']}")
        print(f"  {path}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="operation", required=True)
    sub.add_parser("build")
    find = sub.add_parser("find", help="按命令、名称、错误文字、过程或表名搜索")
    find.add_argument("text")
    find.add_argument("--channel", choices=("PC", "OrDroid"))
    find.add_argument("--priority", choices=tuple(PRIORITIES))
    find.add_argument("--action", help="限定按钮、对象或过程")
    find.add_argument("--writes", action="store_true", help="按表名只找已识别的 SQL 写入")
    find.add_argument("--limit", type=int, default=6)
    choose = sub.add_parser("route", help="从现场症状打开简短排查卡")
    choose.add_argument("text")
    choose.add_argument("--limit", type=int, default=2)
    pending = sub.add_parser("queue", help="按历史事件优先查看待补证据的入口")
    pending.add_argument("--limit", type=int, default=8)
    args = parser.parse_args()
    if args.operation == "build":
        build()
    elif args.limit < 1 or (args.operation != "queue" and not normalize(args.text)):
        parser.error("请输入关键词，且 --limit 应大于 0")
    elif args.operation == "route":
        route(args.text, args.limit)
    elif args.operation == "queue":
        review_queue(args.limit)
    else:
        search(args)


if __name__ == "__main__":
    main()
