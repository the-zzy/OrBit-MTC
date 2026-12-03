"""本地标准元对象字段关联图。只读接口不允许前端修改节点或关系。"""

from __future__ import annotations

import json
from pathlib import Path

from fastapi import APIRouter, HTTPException

FIXTURE = Path(__file__).resolve().parent / "fixtures" / "standard-metadata-graph.json"
CHAINS = FIXTURE.with_name("jiban-function-chains.json")
router = APIRouter(prefix="/api/memory", tags=["memory-graph"])

DOMAIN_LABELS = {
    "equipment": "设备与治具", "production": "生产与计划", "warehouse": "仓储与物流",
    "system": "系统与平台", "quality": "质量与检验", "material": "物料与产品",
}


def reviewed_chains() -> dict:
    return json.loads(CHAINS.read_text(encoding="utf-8-sig"))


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
    return {command: list(dict.fromkeys(
                [*entry["keywords"], *(step for chain in entry["chains"] for step in chain)]))
            for command, entry in catalog["functions"].items()}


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
