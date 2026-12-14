"""Document the configured workflow graph and the function links visible in the Jiban snapshot."""

from collections import Counter, defaultdict, deque
import csv
import json
from pathlib import Path
import sqlite3
from urllib.parse import quote


BASE = Path(__file__).resolve().parent
SNAPSHOT = BASE / "snapshot"
OUT = BASE / "flow-config"
AUDIT = BASE.parents[1] / "tasks/jiban-mes-prod/ops/business-flow-audit"
ANCHORS = {
    "工单": {"mo", "moitem", "moitemlot"},
    "工艺、站位和在制批次": {"workflow", "workflowroot", "workflowstep", "workflowpath", "specification", "specificationroot", "lot", "datachain", "datachainmove"},
    "来料、仓储与发料": {"vendordelivery", "vendordeliveryres", "ww_rminventory", "pickinglist", "pickinglistitem", "pickinglistitemlot", "stockmove", "stockmoveitem", "putawaylist"},
    "锡膏与辅料": {"accessoryissue", "accessoryissueitem", "accessorystir", "accessorygetuse", "accessoryoutrefrigerator"},
    "质量、维修和检验": {"workflowdefect", "workflowdefectitem", "aoiuploaddata", "iqc", "ipqc", "oqc", "repair"},
    "包装和成品物流": {"lotpackage", "avpredictinstorage", "packingbox", "fginventory", "ww_fginventory", "productbox", "shiporder", "shipment", "outstorage", "fglot", "pallet"},
    "设备和维保": {"assetdetail", "agingcabinetload", "agingcabinetloadmaintlog", "equipment", "tooling"},
}


def field(row, name):
    return str(row.get(name) or "").strip()


def enabled(row, name):
    return str(row.get(name)).strip().lower() in ("true", "1")


def cell(value):
    return str(value or "").replace("|", r"\|").replace("\r", " ").replace("\n", " ")


def read_rows(path):
    with path.open(encoding="utf-8-sig") as stream:
        return [(number, json.loads(line)) for number, line in enumerate(stream, 1)]


def table(name):
    return read_rows(SNAPSHOT / "tables" / (name + ".jsonl"))


def group(rows, field_name):
    result = defaultdict(list)
    for n, row in rows:
        if key := field(row, field_name):
            result[key].append((n, row))
    return result


def ref(name, row, prefix=".."):
    return f"[{name} L{row}]({prefix}/snapshot/tables/{name}.jsonl#L{row})"


def save(path, lines):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def func_link(row, prefix=".."):
    command = row["command"]
    filename = quote(quote(command, safe="-_").replace(".", "%2E"), safe="-_")
    return f"[{row['channel']} {cell(command)} {cell(row['name'])}]({prefix}/logic/{row['channel']}/{filename}.md)"


def coverage(db):
    object_meta = {row["object_id"]: (row["schema"], row["name"])
                   for _, row in read_rows(SNAPSHOT / "objects.jsonl") if row["type"].strip() == "U"}
    patterns = {name: domain for domain, names in ANCHORS.items() for name in names}
    relevant = {node: (name, patterns[name.casefold()]) for node, (schema, name) in object_meta.items()
                if schema == "dbo" and name.casefold() in patterns}
    discovered = defaultdict(set)
    supporting_tables = defaultdict(dict)
    statement = """
        WITH roots AS (
          SELECT o.function_id, e.target AS sql_node, m.qualified
          FROM objects o JOIN edges e ON e.origin=o.node AND e.kind='configured-sql'
          JOIN modules m ON e.target='sql:'||m.object_id
          UNION
          SELECT o.function_id, p.target AS sql_node, m.qualified
          FROM objects o JOIN edges e ON e.origin=o.node AND e.kind='embedded-script'
          JOIN edges p ON p.origin=e.target AND p.kind='script-exec-candidate'
          JOIN modules m ON p.target='sql:'||m.object_id
        )
        SELECT r.function_id, r.qualified, e.target, e.kind, e.source
        FROM roots r JOIN edges e ON r.sql_node=e.origin
        WHERE e.kind IN ('catalogue-dependency','catalogue-dependent') AND e.target LIKE 'db-object:%'
    """
    for function, module, target, kind, source in db.execute(statement):
        object_id = int(target.split(":", 2)[1])
        if not source.startswith("snapshot/dependencies.jsonl:") or object_id not in object_meta:
            continue
        line = source.split(":")[1]
        if object_id in relevant:
            relation = "目录确认" if kind == "catalogue-dependency" else "目录调用依赖"
            name, domain = relevant[object_id]
            discovered[function].add((domain, name, module, relation, line))
        elif kind == "catalogue-dependency":
            schema, name = object_meta[object_id]
            if not name.casefold().startswith("sys"):
                supporting_tables[function][f"{schema}.{name}"] = line
    return discovered, supporting_tables


def shared_bindings(db):
    groups = defaultdict(dict)
    for row in db.execute("SELECT function_id,node,name FROM objects"):
        groups[row["node"]][row["function_id"]] = row["name"]
    sql = """
        SELECT o.function_id,m.qualified
        FROM objects o JOIN edges e ON e.origin=o.node AND e.kind='configured-sql'
        JOIN modules m ON e.target='sql:'||m.object_id
        WHERE e.label LIKE '%SQLDoMethod %' OR e.label LIKE '%SQLDoTxn %'
           OR e.label LIKE '%MainSave %' OR e.label LIKE '%MainDelete %'
    """
    for row in db.execute(sql):
        groups[f"sql:{row['qualified']}"][row["function_id"]] = row["qualified"]
    peers = defaultdict(list)
    for identity, origins in groups.items():
        if len(origins) < 2:
            continue
        route = "共享动作过程" if identity.startswith("sql:") else "共享对象"
        for function, label in origins.items():
            others = sorted(set(origins) - {function})
            peers[function].append((route, label, others))
    return peers


def walk(starts, next_nodes):
    seen = set(starts)
    queue = deque(starts)
    while queue:
        for successor in next_nodes.get(queue.popleft(), ()):
            if successor not in seen:
                seen.add(successor)
                queue.append(successor)
    return seen


def traffic_by_route():
    file = AUDIT / "workflow/route-activity.tsv"
    if not file.is_file():
        return {}
    with file.open(encoding="utf-8-sig", newline="") as stream:
        return {item["workflow_id"]: item for item in csv.DictReader(stream, delimiter="\t")}


def write_usage(functions):
    file = AUDIT / "telemetry/01-event-log-coverage.json"
    if not file.is_file():
        return
    telemetry = json.loads(file.read_text(encoding="utf-8-sig"))
    if telemetry["truncated"]:
        raise ValueError("Function event result is truncated")
    by_command = defaultdict(list)
    for release in functions.values():
        by_command[release["command"]].append(release)
    counts = defaultdict(Counter)
    for item in telemetry["rows"]:
        if item["dimension"] != "candidate_command" or not item["command"]:
            continue
        for window in ("7d", "30d", "90d"):
            counts[item["command"]][window] += item[f"rows_{window}"]
    rows = []
    known = set(by_command) | set(counts)
    for command in sorted(known, key=lambda item: (-counts[item]["30d"], -counts[item]["90d"], item)):
        releases = "、".join(func_link(item) for item in by_command[command])
        n7, n30, n90 = (counts[command][key] for key in ("7d", "30d", "90d"))
        state = "有事件" if n90 else "窗口内无归属事件"
        rows.append(f"| {cell(command)} | {releases} | {n7:,} | {n30:,} | {n90:,} | {state} |")
    save(OUT / "usage-by-command.md", [
        "# 功能命令事件频率", "",
        "按滚动 30 天事件量排序。同命令的不同发布候选合并，计数无法拆成实际使用渠道。"
        "0 表示窗口内没有日志可归属到该命令。有关点击、警告、错误和覆盖限制，见 [日志专题](../function-usage.md)。", "",
        "| 命令 | 已知发布 | 7 天 | 30 天 | 90 天 | 状态 |", "| --- | --- | ---: | ---: | ---: | --- |", *rows,
    ])


def create(db):
    roots = table("WorkflowRoot")
    activity = traffic_by_route()
    versions = group(table("Workflow"), "WorkflowRootId")
    steps = group(table("WorkflowStep"), "WorkflowId")
    paths = group(table("WorkflowPath"), "WorkflowId")
    specs = group(table("Specification"), "SpecificationId")
    spec_names = group(table("SpecificationRoot"), "SpecificationRootId")
    root_names = {field(row, "WorkflowRootId"): field(row, "WorkflowName") for _, row in roots}
    all_steps = {field(row, "WorkflowStepId"): row for group_rows in steps.values() for _, row in group_rows}
    functions = {row["id"]: row for row in db.execute("SELECT * FROM functions")}
    pc_ids = {row["command"]: row["id"] for row in functions.values() if row["channel"] == "PC"}
    by_plugin = defaultdict(list)
    for _, row in table("SysPlugIn"):
        version = field(row, "WorkflowId")
        if version:
            by_plugin[version].append(field(row, "PluginCommand"))
    txn_links = defaultdict(list)
    for function_id, node in db.execute(
        "SELECT function_id,node FROM objects WHERE node LIKE 'object:MESTxnObject:%' "
        "OR node LIKE 'object:MobileObject:%'"
    ):
        _, typ, identifier = node.split(":", 2)
        txn_links[typ, identifier].append(function_id)
    direct_specs = defaultdict(list)
    for table_name, obj_type in (
        ("Specification_MESTxnObject", "MESTxnObject"),
        ("MESTxnObjectSpecification", "MESTxnObject"),
        ("MobileObjectSpecification", "MobileObject"),
    ):
        for line, row in table(table_name):
            sid = field(row, "SpecificationId")
            if sid:
                direct_specs[sid].append((table_name, line, obj_type, field(row, obj_type + "Id"), row))

    matched = defaultdict(set)
    totals = Counter()
    groups = defaultdict(Counter)
    route_lines = []
    for root_line, root in sorted(roots, key=lambda pair: field(pair[1], "WorkflowName").casefold()):
        rid = field(root, "WorkflowRootId")
        name = root_names[rid]
        default = field(root, "DefaultWorkflowId")
        versions_here = versions[rid]
        totals["配置根"] += 1
        default_rows = [row for _, row in versions_here if field(row, "WorkflowId") == default]
        if not default_rows:
            totals["默认版本缺失或不属本根"] += 1
        if any(enabled(row, "IsActivity") for row in default_rows):
            totals["有启用默认版本的根"] += 1
        if any(enabled(row, "IsActivity") for _, row in versions_here):
            totals["有启用版本的根"] += 1
        if enabled(root, "istestflow"):
            totals["根记录测试标志"] += 1
        if len([row for _, row in versions_here if enabled(row, "IsDefaultWorkflow")]) != 1:
            totals["默认版本标记数量异常的根"] += 1
        for version_line, version_row in versions_here:
            vid = field(version_row, "WorkflowId")
            revision = field(version_row, "WorkflowRevision")
            version_type = field(version_row, "WorkflowType") or "未填类别"
            is_meta = enabled(version_row, "IsMetadataflow")
            active = enabled(version_row, "IsActivity")
            is_default = default == vid
            route_steps, route_paths = steps[vid], paths[vid]
            totals["版本"] += 1
            totals["启用版本"] += int(active)
            totals["停用版本"] += int(not active)
            groups[("协同元对象" if is_meta else "常规", version_type)]["版本"] += 1
            groups[("协同元对象" if is_meta else "常规", version_type)]["启用"] += int(active)
            ids = {field(row, "WorkflowStepId") for _, row in route_steps}
            starts = {field(row, "WorkflowStepId") for _, row in route_steps if enabled(row, "IsStartWorkflowStep")}
            next_nodes = defaultdict(set)
            invalid = cross = 0
            for _, route in route_paths:
                left, right = field(route, "WorkflowStepId"), field(route, "ToWorkflowStepId")
                if left not in all_steps or right not in all_steps:
                    invalid += 1
                elif left not in ids or right not in ids:
                    cross += 1
                else:
                    next_nodes[left].add(right)
            if len(starts) != 1:
                totals["无唯一配置起点的版本"] += 1
            unreachable = len(ids - walk(starts, next_nodes)) if starts else None
            if unreachable:
                totals["含起点不可达步骤的版本"] += 1
            totals["缺失端点路径"] += invalid
            totals["跨版本端点路径"] += cross
            route_links = set()
            pg = [
                f"# {cell(name)} · {vid}", "",
                f"版本 {cell(revision)} · 类别 {cell(version_type)} · {'启用' if active else '停用'} · "
                f"{'是' if is_default else '否'}为根默认版本。 {ref('WorkflowRoot', root_line, '../..')} · {ref('Workflow', version_line, '../..')}",
                "",
                f"{len(route_steps)} 步骤，{len(route_paths)} 配置路径，{len(starts)} 个起点。"
                f"仅按本版本静态路径，从已标起点未到达步骤数 {unreachable if unreachable is not None else '无法计算'}。", "",
            ]
            if actual := activity.get(vid):
                pg.extend((
                    f"截至 2026-12-11 00:00，30 天 / 90 天新建工单当前归属分别为 "
                    f"{actual['mo_created_30']} / {actual['mo_created_90']} 张，"
                    f"从正产出日报归到此版本分别为 {actual['daily_positive_rows_30']} / "
                    f"{actual['daily_positive_rows_90']} 行。12 月 10 日按步骤 ID 归属的 SKD 扫描 "
                    f"{actual['skd_scan_rows_2026_12_10']} 行。 [统计口径](../../workflow-activity.md)", "",
                ))
            if options := by_plugin.get(vid):
                pg.extend(("插件配置直接指向此版本 " + "、".join(sorted(options)) + "。", ""))
                for command in options:
                    if func := pc_ids.get(command):
                        matched[func].add(vid)
                        route_links.add(func)
            pg.extend(("## 步骤、规程与入口", "", "| 步骤 | 规程 | 事件／子流 | 关联插件与配置 |",
                       "| --- | --- | --- | --- |"))
            for n, step in route_steps:
                sid = field(step, "SpecificationId")
                spec = specs.get(sid, ())
                names = [ref("Specification", spec_n, "../..") for spec_n, _ in spec]
                titles = [field(spec_root, "SpecificationName") for _, rr in spec
                          for _, spec_root in spec_names.get(field(rr, "SpecificationRootId"), ())]
                events = [field(step, key) for key in ("WorkflowStepEntryEvent", "WorkflowStepEvent", "SubWorkflowId")]
                entries = []
                for tbl, link_line, obj_type, identifier, cfg in direct_specs.get(sid, ()):
                    tag = ("规程派发" if tbl == "Specification_MESTxnObject" else "对象规程关联")
                    if tbl == "Specification_MESTxnObject" and enabled(cfg, "IsMoveInTxn"):
                        tag += "·进站"
                    functions_here = txn_links.get((obj_type, identifier), ())
                    for func in functions_here:
                        matched[func].add(vid)
                        route_links.add(func)
                    targets = "、".join(func_link(functions[func], "../..") for func in functions_here)
                    entries.append(f"{tag} {targets or cell(identifier)} {ref(tbl, link_line, '../..')}")
                display = cell(field(step, "WorkflowStepName"))
                step_id = field(step, "WorkflowStepId")
                if step_id in starts:
                    display += "（起点）"
                spec_display = "、".join(cell(item) for item in titles) + " " + " ".join(names)
                pg.append(f"| {display} {ref('WorkflowStep', n, '../..')} | {spec_display or cell(sid)} | "
                          f"{cell(' / '.join(item for item in events if item))} | {'；'.join(entries)} |")
            pg.extend(("", "## 路径", "", "| 起始步骤 | 目标步骤 | 名称 | 默认 | 条件 |",
                       "| --- | --- | --- | --- | --- |"))
            for n, path in route_paths:
                left, right = field(path, "WorkflowStepId"), field(path, "ToWorkflowStepId")
                source = field(all_steps.get(left, {}), "WorkflowStepName") or left
                destination = field(all_steps.get(right, {}), "WorkflowStepName") or right
                label = cell(field(path, "WorkflowPathName"))
                flag = "是" if enabled(path, "IsDefaultWorkflowPath") else ""
                rule = cell(field(path, "SelectCondition"))
                pg.append(f"| {cell(source)} | {cell(destination)} | {label} | {flag} | {rule} {ref('WorkflowPath', n, '../..')} |")
            save(OUT / "routes" / (vid + ".md"), pg)
            route_lines.append(f"| [{cell(name)}](routes/{vid}.md) | {vid} | {cell(revision)} | {'协同' if is_meta else '常规'} "
                               f"{cell(version_type)} | {'启用' if active else '停用'} | {'是' if is_default else ''} | "
                               f"{len(route_steps)} | {len(route_paths)} | {len(route_links)} |")

    domains, supporting_tables = coverage(db)
    popularity = Counter(name for hits in supporting_tables.values() for name in hits)
    peers = shared_bindings(db)
    coverage_count = Counter()
    command_lines = []
    for item in sorted(functions.values(), key=lambda row: (row["channel"], row["command"].casefold())):
        f_id = item["id"]
        routes = sorted(matched.get(f_id, ()))
        if routes:
            coverage_count["有明确流程或规程关联"] += 1
        bound = sorted(domains.get(f_id, ()))
        if bound:
            coverage_count["有核心业务表目录依赖"] += 1
        if not bound and not routes:
            coverage_count["尚无本页两种业务流证据"] += 1
        neighbors = []
        matches = sorted(peers.get(f_id, ()), key=lambda link: (len(link[2]), link[0], link[1]))
        if matches:
            coverage_count["与其他入口共享对象或动作过程"] += 1
        if not bound and not routes and not matches:
            coverage_count["三种关系均未取得充分证据"] += 1
        for relation, label, ids in matches[:3]:
            nearby = "、".join(func_link(functions[other]) for other in ids[:4])
            suffix = f" 等 {len(ids)} 个" if len(ids) > 4 else ""
            neighbors.append(f"{relation} {cell(label)} {nearby}{suffix}")
        route_links = "、".join(f"[{vid}](routes/{vid}.md)" for vid in routes[:8])
        if len(routes) > 8:
            route_links += f" 等 {len(routes)} 个版本"
        domains_here = "、".join(sorted({relation[0] for relation in bound}))
        table_links = {}
        for _, name, module, relation, line in bound:
            table_links.setdefault(name, f"[{name}](../snapshot/dependencies.jsonl#L{line})")
        supplement = supporting_tables.get(f_id, {})
        if not bound and supplement:
            coverage_count["无核心表命中但有其他表依赖"] += 1
            for name in sorted(supplement, key=lambda name: (popularity[name], name))[:5]:
                table_links[name] = f"[{name}](../snapshot/dependencies.jsonl#L{supplement[name]})"
        if not bound and not routes and not matches and not supplement:
            coverage_count["本次尚未取得跨功能证据"] += 1
        command_lines.append(f"| {func_link(item)} | {route_links} | {domains_here} | "
                             f"{'、'.join(table_links.values())} | {'；'.join(neighbors)} |")
    save(OUT / "functions.md", [
        "# 功能与业务流的源码关系", "",
        "规程关联来自流程步骤、规程和事务对象配置。核心业务表关系取自入口绑定过程的 SQL Server 目录依赖，"
        "也纳入内嵌脚本静态提取的直接调用候选。功能未命中核心表时最多列出五个其他确认表。相邻入口按共享对象或共享动作过程列出。"
        "共享表只能支持业务域定位，同一过程可能按命令或按钮分支。运行情况看实际数据。", "",
        *[f"- {category} {number:,} 个发布入口" for category, number in coverage_count.items()], "",
        "| 入口 | 流程或规程关联版本 | 相关业务域 | 业务表依赖证据 | 相邻功能（最多 3 组） |",
        "| --- | --- | --- | --- | --- |", *command_lines,
    ])
    save(OUT / "README.md", [
        "# 基板工作流配置和功能关系", "",
        "证据来自正式配置快照。这里的启用状态、路径和功能配置用于解释可走的流程。运行数据见 [工作流实绩](../workflow-activity.md)。", "",
        *[f"- {label} {value:,}" for label, value in totals.items()], "",
        "无唯一配置起点包括缺起点或多起点。不可达计算只跟随同版本端点，尚未展开子流程、动态事件和过程迁移。", "",
        "## 版本类别", "", "| 流程种类 | WorkflowType | 版本数 | 启用 |", "| --- | --- | ---: | ---: |",
        *[f"| {family} | {cell(category)} | {counts['版本']} | {counts['启用']} |"
          for (family, category), counts in sorted(groups.items())], "",
        "[全部功能的业务流证据](functions.md)", "",
        "## 工作流版本", "",
        "| 流程名 | 版本 ID | 修订 | 类别 | 状态 | 根默认 | 步骤 | 路径 | 有配置关联的发布入口 |",
        "| --- | --- | --- | --- | --- | --- | ---: | ---: | ---: |",
        *route_lines,
    ])
    write_usage(functions)
    print(json.dumps({"configuration": dict(totals), "coverage": dict(coverage_count)}, ensure_ascii=False))


if __name__ == "__main__":
    database = BASE / "jiban.sqlite"
    with sqlite3.connect(database.as_uri() + "?mode=ro", uri=True) as connection:
        connection.row_factory = sqlite3.Row
        create(connection)
