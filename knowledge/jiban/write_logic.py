"""Write per-command logic documents from the indexed bindings and parsed source."""

import csv
from collections import Counter, defaultdict
from dataclasses import dataclass
from itertools import groupby
import json
import os
from pathlib import Path
import re
import sqlite3
from urllib.parse import quote


BASE = Path(__file__).resolve().parent
OUT = BASE / "logic"
LABELS = {
    "parameter": "过程参数", "condition": "条件", "loop": "循环条件", "case": "分支",
    "insert": "新增", "update": "更新", "delete": "删除", "merge": "合并写入",
    "select": "查询或组装结果", "where": "查询筛选", "select-assign": "读取并赋值",
    "select-into": "查询并写入目标表", "call": "执行 SQL",
    "return": "返回", "error": "抛出异常", "message": "设置消息或结果变量",
    "transaction": "事务", "schema": "表结构操作", "method": "客户端方法",
    "script-assignment": "客户端委托或累加", "script-call": "客户端调用",
    "script-sql": "客户端 SQL 字符串", "parse-error": "语法诊断",
}
WRITE = {"insert", "update", "delete", "merge", "select-into"}
CONFIG_FIELDS = (
    "TxnParameter", "MainViewParameter", "DTxnSubmitParameter", "SQLDoTxn",
    "IsAcceptMainViewAsParameter", "IsBeforeRunningConfirm", "PromptMessage",
    "IsAutoRunWhenTabActive", "IsResetWhenDone", "RefreshGridParameter", "IsHidden",
    "IsRunObjectScript", "ScriptImportDll", "IsValueListUsage", "ValueList", "LabelFileSP",
)
REVIEWED = {
    **dict.fromkeys(("DSSS", "CKPCB", "AOIQ"), "smt-aoi.md"),
    **dict.fromkeys(("ALFL", "ASOS", "APIGA", "CKDF"), "material.md"),
    **dict.fromkeys(("AGUA", "AGUE", "AYCD", "ASTH", "ACLWB"), "accessories-equipment.md"),
    **dict.fromkeys(("WKF", "MWKF", "WKFA", "WKFDI", "WKFT"), "../workflows.md"),
}
WRITE_GUARD = re.compile(r"(?:IF|ELSE) L(\d+)")
SELECTOR = re.compile(r"@\w+\s*=\s*N?'([A-Za-z_]\w*)'", re.I)


@dataclass(frozen=True)
class Event:
    line: int
    end: int
    kind: str
    scope: str
    text: str


def code(text):
    text = str(text).replace("\r", " ").replace("\n", " ")
    fence = "`" * (1 + max((len(run) for run in re.findall(r"`+", text)), default=0))
    pad = " " if text.startswith("`") or text.endswith("`") else ""
    return fence + pad + text.replace("|", r"\|") + pad + fence


def link(document, target, title, line=None):
    relative = os.path.relpath(target, document.parent).replace(os.sep, "/")
    anchor = f"#L{line}" if line else ""
    return f"[{title}]({quote(relative, safe='/._-')}{anchor})"


def evidence(document, source, title="源码", line=None):
    path, separator, suffix = source.partition(":")
    if separator and line is None:
        match = re.match(r"[0-9]+", suffix)
        if match:
            line = int(match[0])
    return link(document, BASE / path, title + (f" L{line}" if line else ""), line)


def module_path(module):
    return OUT / "modules" / f"{module['object_id']}.md"


def script_path(source):
    path = Path(source)
    return OUT / "scripts" / path.parent.name / (path.stem + ".md")


def write(path, lines):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def event_row(document, source, item):
    return (
        f"| {item.line} | {LABELS[item.kind]} | {code(item.scope) if item.scope else '—'} "
        f"| {code(item.text)} | {evidence(document, source, line=item.line)} |"
    )


def digest(events):
    """Keep bounded examples in action pages. The companion source page has all parsed steps."""
    groups = (
        ("判断", {"condition", "loop", "case"}, 3),
        ("读数和筛选", {"select", "select-assign", "where"}, 2),
        ("写入", WRITE, 3),
        ("调用", {"call", "script-sql", "script-call"}, 2),
        ("返回与异常", {"message", "return", "error"}, 3),
    )
    selected = {}
    guards = {int(line) for event in events if event.kind in WRITE
              for line in WRITE_GUARD.findall(event.scope)}
    for label, kinds, limit in groups:
        candidates = [event for event in events if event.kind in kinds]
        if label == "判断":
            ordered = candidates[:limit] + [event for event in candidates if event.line in guards][:4]
            selected[label] = list(dict.fromkeys(ordered))
            continue
        if label == "读数和筛选":
            real_reads = [event for event in candidates
                          if event.kind != "select-assign" or re.search(r"\bFROM\b", event.text, re.I)]
            candidates = real_reads or candidates
        selected[label] = candidates[:limit]
    return selected


def render_digest(document, source, groups, *selectors):
    rows = []
    match = next((groups.get(f"focus:{name.casefold()}") for name in selectors
                  if name and f"focus:{name.casefold()}" in groups), None)
    selected = match or groups
    for label, examples in selected.items():
        if label.startswith("focus:"):
            continue
        for event in examples:
            sample = event.text if len(event.text) <= 325 else event.text[:325] + " …"
            scope = f"在 {code(event.scope)} 分支内，" if event.scope else ""
            rows.append(f"- {label} · {scope}{code(sample)}。 {evidence(document, source, line=event.line)}")
    return rows


def load_raw():
    rows = {}
    for file in (BASE / "snapshot/tables").glob("*.jsonl"):
        if file.stem not in {
            "SysMetadata", "SysMetadataField", "SysMetadataQuery", "SysMetadataMethod",
            "MESTxnObject", "MESTxnObjectMethod", "MESTxnObjectParameter",
            "MobileObject", "MobileObjectMethod", "MobileObjectParameter", "Workflow",
        }:
            continue
        prefix = file.relative_to(BASE).as_posix()
        with file.open(encoding="utf-8-sig") as stream:
            for n, line in enumerate(stream, 1):
                rows[f"{prefix}:{n}"] = json.loads(line)
    return rows


def sql_edges(db):
    result = defaultdict(dict)
    statement = """
        SELECT e.origin,m.object_id,m.qualified,e.kind
        FROM edges e JOIN modules m ON e.target='sql:'||m.object_id
        WHERE e.origin LIKE 'sql:%' AND e.kind IN ('catalogue-dependency','sql-exec-candidate')
        ORDER BY m.qualified
    """
    for origin, target, name, kind in db.execute(statement):
        result[origin].setdefault((target, name), set()).add(kind)
    return result


def write_source_page(document, source, title, items, linked=()):
    rows = [f"# {title}", "", f"{evidence(document, source, '打开完整源码')}", ""]
    if linked:
        rows.extend(("## 下游 SQL", ""))
        for (object_id, name), kinds in linked.items():
            display = "SQL 目录依赖" if "catalogue-dependency" in kinds else "正文 EXEC 候选"
            rows.append(f"- {display} · {link(document, OUT / 'modules' / f'{object_id}.md', name)}")
        rows.append("")
    if any(event.kind == "parse-error" for event in items):
        rows.extend(("源文件有语法诊断，以下只列出解析器成功识别的语句。", ""))
    if items:
        rows.extend(("## 代码步骤", "", "| 行 | 操作 | 所在分支 | 原语句摘录 | 证据 |",
                     "| ---: | --- | --- | --- | --- |"))
        rows.extend(event_row(document, source, event) for event in items)
    else:
        rows.append("未提取到受支持的语句，见完整源码。")
    write(document, rows)


def source_pages(db, modules):
    modules_by_file = {row["file"]: row for row in modules.values() if row["status"] == "readable"}
    down = sql_edges(db)
    bindings = {row[0] for row in db.execute(
        "SELECT DISTINCT target FROM edges WHERE kind IN ('configured-sql','script-exec-candidate')"
    )}
    results = {}
    diagnostics = set()
    count = Counter()
    with (BASE / "logic-events.tsv").open(encoding="utf-8", newline="") as stream:
        for source, records in groupby(csv.DictReader(stream, delimiter="\t", quoting=csv.QUOTE_NONE),
                                       key=lambda row: row["file"]):
            items = [
                Event(int(row["line"]), int(row["end"]), row["kind"], row["scope"], row["text"])
                for row in records if row["kind"] in LABELS
            ]
            items.sort(key=lambda item: item.line)
            if any(event.kind == "parse-error" for event in items):
                diagnostics.add(source)
            if module := modules_by_file.get(source):
                node = f"sql:{module['object_id']}"
                count["SQL"] += 1
                write_source_page(module_path(module), source, module["qualified"], items, down.get(node))
                if node not in bindings:
                    continue
                summary = digest(items)
                for event in items:
                    if event.kind != "condition":
                        continue
                    matches = SELECTOR.findall(event.text)
                    if matches:
                        branch = [child for child in items if f"IF L{event.line}" in child.scope.split(" / ")]
                        if not branch:
                            continue
                        focused = digest(branch)
                        focused["判断"] = [event, *focused["判断"]]
                        for match in matches:
                            summary.setdefault(f"focus:{match.casefold()}", focused)
                results[node] = summary
            elif source.startswith("scripts-export/"):
                count["C#"] += 1
                write_source_page(script_path(source), source, Path(source).stem, items)
                enriched = digest(items)
                enriched["调用"] = [event for event in items if event.kind == "script-sql"][:4] or enriched["调用"]
                results[f"script:{source}"] = enriched
    for module in modules.values():
        path = module_path(module)
        if module["status"] != "readable":
            write(path, [f"# {module['qualified']}", "",
                         f"正式快照的正文状态为 {code(module['status'])}。",
                         evidence(path, module["file"], "SQL 模块目录记录")])
    return results, diagnostics, count


def configured_fields(document, source, raw):
    identity = source.split(" ", 1)[0]
    row = raw.get(identity, {})
    values = [f"{field} {code(row[field])}" for field in CONFIG_FIELDS if row.get(field) not in (None, "")]
    return (" · ".join(values) + "。" if values else "") + " " + evidence(document, identity, "配置")


def action_page(document, row, objects, edges, modules, summaries, diagnostics, raw):
    title = row["command"] + " " + row["name"]
    lines = [
        f"# {title}", "",
        f"{row['channel']} · {row['kind']} · {code(row['plugin_file'])}。 "
        f"{evidence(document, row['source'], '正式发布配置')}", "",
    ]
    if row["issues"]:
        lines.extend((f"当前证据缺口。{row['issues']}。", ""))
    if row["channel"] == "PC" and (review := REVIEWED.get(row["command"])):
        lines.extend((link(document, (BASE / "logic-reviewed" / review).resolve(), "阅读人工业务说明"), ""))
    if not objects:
        lines.append("当前快照只找到该发布入口，无法据此写出内部操作和业务分支。")
        return lines
    lines.extend(("下列步骤按正式配置的入口及源码语句整理。条件和动作示例均可打开行号。共享过程页保留完整提取步骤。", ""))
    for obj in objects:
        node = obj["node"]
        lines.extend((f"## {obj['name']}", "", evidence(document, obj["source"], "对象定义"), ""))
        object_edges = edges.get(node, ())
        actions = [edge for edge in object_edges if edge["kind"] in {
            "configured-sql", "embedded-script", "unresolved-config",
        }]
        if not actions:
            lines.extend(("没有找到可定位的过程或对象脚本。", ""))
        own_modules = set()
        for edge in actions:
            target = edge["target"]
            label = edge["label"]
            lines.extend((f"### {label}", "", configured_fields(document, edge["source"], raw), ""))
            if target.startswith("name:"):
                lines.extend(("当前快照里没有唯一匹配的 SQL 正文。", ""))
                continue
            if target.startswith("script:"):
                source = target.split(":", 1)[1]
                detail = script_path(source)
                lines.extend((f"{link(document, detail, '客户端事件、判断和调用')} · "
                              f"{evidence(document, source, 'C# 原文')}", ""))
                lines.extend(render_digest(document, source, summaries.get(target, {})))
                script_calls = [item for item in edges.get(target, ()) if item["target"] in modules]
                for call in script_calls:
                    module = modules[call["target"]]
                    lines.append(f"- 脚本调用 {link(document, module_path(module), module['qualified'])}。 "
                                 f"{evidence(document, call['source'])}")
                    if call["target"] not in own_modules:
                        lines.extend(render_digest(document, module["file"], summaries.get(call["target"], {}),
                                                   row["command"]))
                        own_modules.add(call["target"])
                lines.append("")
                continue
            module = modules[target]
            lines.extend((f"{link(document, module_path(module), '过程参数、分支、写入和返回')} · "
                          f"{evidence(document, module['file'], 'SQL 原文')}", ""))
            if module["file"] in diagnostics:
                lines.extend(("源码有语法诊断，以下为已识别部分。", ""))
            action_name = label.split(maxsplit=1)[0]
            groups = summaries.get(target, {})
            if target not in own_modules or f"focus:{action_name.casefold()}" in groups:
                lines.extend(render_digest(document, module["file"], groups, action_name, row["command"]))
                lines.append("")
                own_modules.add(target)
    return lines


def main():
    database = BASE / "jiban.sqlite"
    with sqlite3.connect(database.as_uri() + "?mode=ro", uri=True) as db:
        db.row_factory = sqlite3.Row
        modules = {f"sql:{row['object_id']}": row for row in db.execute("SELECT * FROM modules")}
        summaries, diagnostics, counts = source_pages(db, modules)
        raw = load_raw()
        objects = defaultdict(list)
        for row in db.execute("SELECT * FROM objects ORDER BY source"):
            objects[row["function_id"]].append(row)
        edges = defaultdict(list)
        for edge in db.execute("SELECT * FROM edges WHERE origin LIKE 'object:%' OR origin LIKE 'script:%' ORDER BY source"):
            edges[edge["origin"]].append(edge)
        index = OUT / "README.md"
        headings = defaultdict(list)
        for row in db.execute("SELECT * FROM functions ORDER BY channel,command COLLATE NOCASE"):
            filename = quote(row["command"], safe="-_").replace(".", "%2E") + ".md"
            document = OUT / row["channel"] / filename
            write(document, action_page(document, row, objects[row["id"]], edges, modules, summaries, diagnostics, raw))
            reference = link(index, document, row["command"] + " " + row["name"])
            state = " · " + row["issues"] if row["issues"] else ""
            headings[row["kind"]].append(f"- {reference}{state}")
        lines = [
            "# 基板功能内部逻辑", "",
            "每个命令一页。先看对象和按钮调用，再看条件、查询、写入、异常、状态和返回语句。"
            "共享过程和客户端脚本各有代码步骤页，避免同一套规则在多个功能页反复维护。", "",
            "这些条目从正式快照的 SQL 和 C# 语法结构提取。业务含义、动态 SQL、分支实参的运行时取值可结合源码核对。", "",
            f"逐动作人工说明、专题入口和核验范围见 {link(index, BASE / 'README.md', '知识库主页')}。", "",
            f"共解析 {counts['SQL']:,} 份 SQL 正文和 {counts['C#']:,} 份客户端脚本。", "",
        ]
        for kind, items in headings.items():
            lines.extend((f"## {kind}（{len(items)}）", "", *items, ""))
        write(index, lines)
        print(f"{sum(map(len, headings.values()))} function pages; {dict(counts)}; {len(diagnostics)} files with parser diagnostics")


if __name__ == "__main__":
    main()
