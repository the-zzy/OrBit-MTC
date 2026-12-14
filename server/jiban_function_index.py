"""Searchable bindings from the local Jiban function library."""

import json
import re
from functools import lru_cache
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "library" / "jiban"
IDENTIFIER = re.compile(r"(?:\[?dbo\]?\.)?\[?([a-zA-Z_][a-zA-Z_0-9]*)\]?", re.I)
PROCEDURE_KEYS = {"sql", "SQLDoTxn", "valueListName", "ValueList", "LabelFileSP"}


def bindings(value):
    if isinstance(value, list):
        for item in value:
            yield from bindings(item)
    elif isinstance(value, dict):
        for key, item in value.items():
            if key == "procedures" and isinstance(item, list):
                for procedure in item:
                    if isinstance(procedure, dict):
                        yield "procedure", procedure.get("name")
            elif key in PROCEDURE_KEYS:
                yield "procedure", item
            elif key in {"MESTxnObjectMethodName", "MESTxnObjectName", "TxnParameterName"}:
                yield "keyword", item
            elif key == "methods" and isinstance(item, list):
                for method in item:
                    if isinstance(method, dict):
                        yield "keyword", method.get("name")
                        yield "keyword", method.get("text")
            yield from bindings(item)


def function_index():
    objects = sorted(ROOT.glob("*/object.json"))
    definitions = tuple(sorted(p.stem.casefold() for p in (ROOT / "_procedures").glob("*.sql")))
    return read_index(tuple((p, p.stat().st_mtime_ns, p.stat().st_size) for p in objects), definitions)


@lru_cache(maxsize=1)
def read_index(objects, definitions):
    available = set(definitions)
    result = {}
    for path, _, _ in objects:
        data = json.loads(path.read_text(encoding="utf-8-sig"))
        procedures = {}
        keywords = set()
        for kind, value in bindings(data):
            if not isinstance(value, str) or not value.strip():
                continue
            if kind == "keyword":
                keywords.add(value.strip())
            elif match := IDENTIFIER.fullmatch(value.strip()):
                procedures.setdefault(match[1].casefold(), match[1])
        for obj in data.get("objects", []):
            for word in (obj.get("name"), obj.get("text"), (obj.get("table") or {}).get("name")):
                if word:
                    keywords.add(word)
        result[data["command"]] = {
            "label": data["name"], "object": data.get("metadata", ""),
            "kind": data.get("kind", ""), "channel": data.get("channel", ""),
            "keywords": sorted(keywords),
            "procedures": [
                {"name": name, "available": key in available}
                for key, name in sorted(procedures.items())
            ],
        }
    return result
