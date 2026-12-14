"""本地标准元对象字段关联图。只读接口不允许前端修改节点或关系。"""

from __future__ import annotations

import json
from functools import lru_cache
from pathlib import Path

from fastapi import APIRouter, HTTPException

from .jiban_function_index import function_index

FIXTURE = Path(__file__).resolve().parent / "fixtures" / "standard-metadata-graph.json"
CHAINS = FIXTURE.with_name("jiban-function-chains.json")
PUBLISHED = FIXTURE.with_name("jiban-function-catalog.json")
router = APIRouter(prefix="/api/memory", tags=["memory-graph"])

DOMAIN_LABELS = {
    "equipment": "设备与治具", "production": "生产与计划", "warehouse": "仓储与物流",
    "system": "系统与平台", "quality": "质量与检验", "material": "物料与产品",
}


def reviewed_chains() -> dict:
    return json.loads(CHAINS.read_text(encoding="utf-8-sig"))


def indexed_functions():
    stamp = PUBLISHED.stat()
    return function_index(), read_publications(stamp.st_mtime_ns, stamp.st_size)


@lru_cache(maxsize=1)
def read_publications(_mtime_ns, _size):
    publications = {}
    for entry in json.loads(PUBLISHED.read_text(encoding="utf-8")):
        publications.setdefault(entry["command"], []).append(entry)
    return publications


def add_local_bindings(document: dict, catalog: dict) -> None:
    functions, publications = indexed_functions()
    by_command = {}
    for node in document["nodes"]:
        if node.get("kind") == "function":
            for command in {node["code"], *node.get("commands", [])}:
                by_command.setdefault(command, []).append(node)
    for command in sorted(functions.keys() | publications.keys()):
        published = publications.get(command, [])
        entry = functions.get(command)
        first = published[0] if published else {}
        targets = by_command.get(command)
        if not targets:
            targets = [{
                "id": f"jiban:library:{command}", "code": command,
                "label": entry["label"] if entry else first["name"],
                "english": entry["object"] if entry else "", "commands": [command], "domain": "unclassified",
                "domainLabel": "待归类", "role": "core", "kind": "function",
            }]
            document["nodes"].extend(targets)
        for node in targets:
            if entry:
                node.setdefault("bindings", []).append({"command": command, **entry})
            node.setdefault("publications", []).extend(published)
            node["reviewedLogic"] = any(item in catalog["functions"] for item in node["commands"])
    nodes = document["nodes"]
    document["meta"].update(
        nodeCount=len(nodes), functionCount=sum(n["kind"] == "function" for n in nodes),
        commandCount=len(set(by_command) | set(functions) | set(publications)),
        localCommandCount=len(functions), publicationCount=sum(map(len, publications.values())),
    )


def add_reviewed_chains(document: dict, catalog: dict) -> None:
    nodes = document["nodes"]
    links = document["links"]
    roots = {node["code"]: node for node in nodes if node.get("kind") == "function"}
    for command, entry in catalog["functions"].items():
        domain = entry["domain"]
        domain_label = DOMAIN_LABELS[domain]
        root = roots.get(command)
        if root is None:
            root = {
                "id": f'{catalog["plant"]}:chain:{command}', "code": command,
                "label": entry["label"], "english": entry["object"],
                "commands": [command], "domain": domain, "domainLabel": domain_label,
                "role": "core", "kind": "function",
            }
            nodes.append(root)
        root["description"] = entry["summary"]
        root["training"] = entry["training"]
        root["keywords"] = entry["keywords"]
        steps = {}
        edge_ids = set()
        for chain in entry["chains"]:
            previous = root["id"]
            for label in chain:
                if label not in steps:
                    step_id = f'{root["id"]}:reviewed:{len(steps) + 1}'
                    steps[label] = step_id
                    nodes.append({
                        "id": step_id, "code": label, "label": label, "english": "",
                        "domain": root["domain"], "domainLabel": root["domainLabel"],
                        "role": "technical", "kind": "plugin", "commands": [command],
                        "description": entry["summary"],
                    })
                target = steps[label]
                edge_id = f"{previous}>{target}"
                if edge_id not in edge_ids:
                    edge_ids.add(edge_id)
                    links.append({
                        "id": edge_id, "source": previous, "target": target,
                        "type": "technical", "relation": "入口" if previous == root["id"] else "关联",
                        "certainty": f'{catalog["source"]} 配置与本地定义梳理',
                    })
                previous = target
    meta = document["meta"]
    meta.update(nodeCount=len(nodes), linkCount=len(links), reviewedChainCount=len(catalog["functions"]))
    meta["functionCount"] = sum(node["kind"] == "function" for node in nodes)
    meta["commandCount"] = len({command for node in nodes if node["kind"] == "function"
                                for command in node.get("commands", [])})
    meta["caution"] += " 已梳理的基板功能可展开配置和过程链条。"


def load_graph() -> dict:
    try:
        document = json.loads(FIXTURE.read_text(encoding="utf-8"))
        catalog = reviewed_chains()
    except (OSError, json.JSONDecodeError) as exc:
        raise HTTPException(status_code=500, detail="功能逻辑测试数据读取失败") from exc

    nodes = document.get("nodes")
    links = document.get("links")
    if not isinstance(nodes, list) or not isinstance(links, list):
        raise HTTPException(status_code=500, detail="功能逻辑测试数据格式不正确")
    add_reviewed_chains(document, catalog)
    add_local_bindings(document, catalog)

    node_ids = {node.get("id") for node in nodes}
    if len(node_ids) != len(nodes) or None in node_ids:
        raise HTTPException(status_code=500, detail="功能逻辑节点标识无效")
    if any(link.get("source") not in node_ids or link.get("target") not in node_ids for link in links):
        raise HTTPException(status_code=500, detail="功能逻辑关系引用了不存在的节点")
    return document


@router.get("/keywords/{plant}")
def function_keywords(plant: str) -> dict:
    if plant != "jiban":
        return {}
    catalog = reviewed_chains()
    keywords = {
        command: [step for chain in entry["chains"] for step in chain] + entry["keywords"]
        for command, entry in catalog["functions"].items()
    }
    functions, publications = indexed_functions()
    for command, entry in functions.items():
        keywords.setdefault(command, []).extend(
            [entry["object"], *entry["keywords"], *(p["name"] for p in entry["procedures"])]
        )
    for command, entries in publications.items():
        for entry in entries:
            keywords.setdefault(command, []).extend(
                [entry["name"], *entry["objects"], *(label for label, _ in entry["bindings"])]
            )
    return {command: list(dict.fromkeys(words)) for command, words in keywords.items()}


@router.get("/graph")
def memory_graph() -> dict:
    """返回本地测试图的节点和关系，后续可由 Neo4j 只读查询替换数据源。"""
    return load_graph()


@router.get("/nodes/{node_id}")
def memory_node(node_id: str) -> dict:
    document = load_graph()
    node = next((item for item in document["nodes"] if item["id"] == node_id), None)
    if node is None:
        raise HTTPException(status_code=404, detail="功能逻辑节点不存在")
    links = [
        link
        for link in document["links"]
        if link["source"] == node_id or link["target"] == node_id
    ]
    return {"node": node, "links": links, "readOnly": True}
