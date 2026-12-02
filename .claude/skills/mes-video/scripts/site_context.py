# -*- coding: utf-8 -*-
"""取 MES 现场数据 → site-context.json。

录像时要知道「现在录的是哪个功能、什么类型、有哪些控件」，这些都在 MES 架构表里。
本脚本只读：复用仓库现成的 `scripts/query_meta.ps1`（它自己读 db/catalog + secrets，
不输出凭据），再查一次 SysText 拿控件中文名。

查什么
    SysPlugIn        插件命令 → 功能名、PluginFileName（判功能类型）
    MobileObject / MESTxnObject / SysMetadata*    按类型取字段与按钮
    SysText          参数名 → 中文名（TextModule = 参数名，Text2 = 中文）

产出 site-context.json（录像目录里）：
    {
      "env": "jiban-mes-prod",
      "pluginCommand": "CKDYN",
      "pluginName": "CKD装箱扫描(越南)",
      "kind": "mobile", "kindLabel": "移动事务",
      "cropMode": "mobile",
      "objects": [{"name": "CKD Packing YN", "desc": "CKD 装箱（越南）"}],
      "fields":  [{"name": "ScanQty", "caption": "已扫数量"}],
      "methods": [{"name": "btn_OK", "caption": "确认"}],
      "intro": "正在演示：CKD装箱扫描(越南)（移动事务）"
    }

用法
    .venv/Scripts/python.exe -I .claude/skills/mes-video/scripts/site_context.py \
        --env jiban-mes-prod --plugin CKDYN --out var/video/xxx/site-context.json

没有 --env / --plugin 就只打印用法；查不到功能也不报错，出一份带原因的空上下文。
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import skill_config as SC  # noqa: E402

MAX_FIELDS = 40
CAPTION_BATCH = 60  # SysText IN 列表一批多少个参数名


# ---------------------------------------------------------------- 调 query_meta.ps1
def repo_root() -> Path:
    """仓库根：优先工作区，找不到 scripts/query_meta.ps1 就退回技能目录上两级。"""
    ws = SC.workspace()
    if (ws / "scripts" / "query_meta.ps1").is_file():
        return ws
    return SC.SKILL_DIR.parents[2]


def query_meta(env: str, action: str, key: str = "", sql: str = "") -> dict:
    """调 scripts/query_meta.ps1 拿 JSON 结果。失败返回 {"error": ...}。"""
    script = repo_root() / "scripts" / "query_meta.ps1"
    if not script.is_file():
        return {"error": f"找不到 {script}"}
    cmd = ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass",
           "-File", str(script), "-Env", str(env), "-Action", str(action)]
    if key:
        cmd += ["-Key", str(key)]
    if sql:
        cmd += ["-Sql", str(sql)]
    try:
        proc = subprocess.run(cmd, cwd=str(repo_root()), capture_output=True, timeout=180)
    except Exception as err:  # noqa: BLE001
        return {"error": f"调 query_meta.ps1 失败：{err}"}
    raw = proc.stdout or b""
    text = raw.decode("utf-8-sig", errors="replace").strip()
    if not text:
        err = (proc.stderr or b"").decode("utf-8", errors="replace").strip()
        return {"error": f"query_meta.ps1 没输出（rc={proc.returncode}）：{err[:400]}"}
    try:
        return json.loads(text)
    except Exception as err:  # noqa: BLE001
        return {"error": f"query_meta.ps1 输出不是 JSON：{err}；原文前 200 字：{text[:200]}"}


def _cell(row: dict, *names) -> str:
    """取一行里的第一个非空字段（大小写/空格不敏感）。"""
    if not isinstance(row, dict):
        return ""
    lowered = {str(k).strip().lower(): v for k, v in row.items()}
    for name in names:
        value = lowered.get(str(name).strip().lower())
        if value not in (None, ""):
            return str(value).strip()
    return ""


# ---------------------------------------------------------------- 各类型的字段/按钮
def _collect_mobile_or_txn(data: dict) -> tuple:
    """-Action mobile / txn 的结果 → (对象列表, 字段名列表, 按钮名列表)。"""
    objects = []
    fields: list = []
    methods: list = []
    for bundle in data.get("objects") or []:
        if not isinstance(bundle, dict):
            continue
        obj = bundle.get("object") or {}
        name = _cell(obj, "MobileObjectName", "MESTxnObjectName")
        desc = _cell(obj, "MobileObjectDesc", "MESTxnObjectDesc")
        if name:
            objects.append({"name": name, "desc": desc})
        for row in bundle.get("parameters") or []:
            label = _cell(row, "MobileObjectParameterName", "MESTxnObjectParameterName")
            if label and label not in fields:
                fields.append(label)
        for row in bundle.get("methods") or []:
            label = _cell(row, "MobileObjectMethodName", "MESTxnObjectMethodName")
            if label and label not in methods:
                methods.append(label)
    return objects, fields, methods


def _collect_query(data: dict) -> tuple:
    """-Action query 的结果 → (对象列表, 字段名列表, 按钮名列表)。"""
    objects = []
    fields: list = []
    methods: list = []
    meta = data.get("metadata") or {}
    name = _cell(meta, "MetadataName")
    desc = _cell(meta, "MetadataDescription")
    if name:
        objects.append({"name": name, "desc": desc})
    for bundle in data.get("groups") or []:
        if not isinstance(bundle, dict):
            continue
        group = bundle.get("group") or {}
        gname = _cell(group, "FieldGroupName")
        if gname:
            objects.append({"name": gname, "desc": ""})
        for row in bundle.get("fields") or []:
            label = _cell(row, "FieldName")
            if label and label not in fields:
                fields.append(label)
        for row in bundle.get("methods") or []:
            label = _cell(row, "MethodName")
            if label and label not in methods:
                methods.append(label)
    return objects, fields, methods


# ---------------------------------------------------------------- 控件中文名
def caption_map(env: str, names: list, owner: str = "") -> dict:
    """参数名 → 中文名（SysText：TextModule = 参数名，Text2 = 中文）。

    owner 非空时再加 TextOwner 过滤（界面中文用 [Public Text]）。
    """
    out: dict = {}
    names = [n for n in dict.fromkeys(names) if n]
    for i in range(0, len(names), CAPTION_BATCH):
        batch = names[i: i + CAPTION_BATCH]
        in_list = ", ".join("N'" + str(n).replace("'", "''") + "'" for n in batch)
        owner_sql = ""
        if owner:
            owner_sql = " AND TextOwner = N'" + str(owner).replace("'", "''") + "'"
        sql = ("SELECT TextModule, MAX(Text2) AS Caption FROM dbo.SysText WITH (NOLOCK) "
               f"WHERE TextModule IN ({in_list}){owner_sql} GROUP BY TextModule")
        data = query_meta(env, "sql", key="caption", sql=sql)
        for row in data.get("rows") or []:
            module = _cell(row, "TextModule")
            caption = _cell(row, "Caption", "Text2")
            if module and caption:
                out[module] = caption
    return out


def standard_fields(env: str, metadata_id: str) -> list:
    """标准元对象的字段名（SysMetadataField，跳过隐藏）。查不到返回空。"""
    mid = str(metadata_id or "").strip()
    if not mid:
        return []
    safe = mid.replace("'", "''")
    sql = ("SELECT RTRIM(f.FieldName) AS FieldName "
           "FROM dbo.SysMetadataFieldGroup AS g WITH (NOLOCK) "
           "INNER JOIN dbo.SysMetadataField AS f WITH (NOLOCK) "
           "ON f.MetadataFieldGroupId = g.MetadataFieldGroupId "
           f"WHERE RTRIM(g.MetadataId) = '{safe}' AND ISNULL(f.IsHidden, 0) = 0 "
           "ORDER BY g.FieldGroupSequence, f.MetadataFieldId")
    data = query_meta(env, "sql", key="stdfields", sql=sql)
    out: list = []
    for row in data.get("rows") or []:
        name = _cell(row, "FieldName")
        if name and name not in out:
            out.append(name)
    return out


def child_pages(env: str, metadata_id: str, depth: int = 0) -> list:
    """元对象的直接子页面（ParentMetadataId 指回本页）：[{id, name, caption, children}]。"""
    mid = str(metadata_id or "").strip()
    if not mid or depth > 3:
        return []
    safe = mid.replace("'", "''")
    sql = ("SELECT RTRIM(MetadataId) AS MetadataId, RTRIM(MetadataName) AS MetadataName "
           "FROM dbo.SysMetadata WITH (NOLOCK) "
           f"WHERE RTRIM(ParentMetadataId) = '{safe}' "
           "ORDER BY Sequence, MetadataId")
    data = query_meta(env, "sql", key="children", sql=sql)
    rows = data.get("rows") or []
    if not rows:
        return []
    caps = caption_map(env, [_cell(r, "MetadataName") for r in rows], owner="[Public Text]")
    out: list = []
    for row in rows:
        name = _cell(row, "MetadataName")
        if not name:
            continue
        out.append({"id": _cell(row, "MetadataId"), "name": name,
                    "caption": caps.get(name) or name,
                    "children": child_pages(env, _cell(row, "MetadataId"), depth + 1)})
    return out


# ---------------------------------------------------------------- 打开路径
def metadata_chain(env: str, metadata_id: str) -> list:
    """元对象的父级链（根 → 本页）：[{id, name}]。查不到返回空。"""
    chain: list = []
    seen: set = set()
    cur = str(metadata_id or "").strip()
    while cur and cur not in seen:
        seen.add(cur)
        safe = cur.replace("'", "''")
        sql = ("SELECT RTRIM(MetadataId) AS MetadataId, RTRIM(MetadataName) AS MetadataName, "
               "RTRIM(ParentMetadataId) AS ParentMetadataId FROM dbo.SysMetadata WITH (NOLOCK) "
               f"WHERE RTRIM(MetadataId) = '{safe}'")
        data = query_meta(env, "sql", key="chain", sql=sql)
        rows = data.get("rows") or []
        if not rows:
            break
        row = rows[0]
        chain.append({"id": _cell(row, "MetadataId"), "name": _cell(row, "MetadataName")})
        cur = _cell(row, "ParentMetadataId")
    chain.reverse()
    return chain


def menu_paths(env: str, command: str) -> list:
    """插件挂的菜单位置：应用 › 用户组 › 菜单组。查不到返回空。"""
    if not command:
        return []
    data = query_meta(env, "menu", key=command)
    out: list = []
    for row in data.get("rows") or []:
        seg = [_cell(row, "ApplicationName"), _cell(row, "UserGroupName"),
               _cell(row, "MenuGroupName")]
        seg = [s for s in seg if s]
        if seg:
            text = " › ".join(seg)
            if text not in out:
                out.append(text)
    return out


def build_open_path(ctx: dict, env: str) -> tuple:
    """完整打开路径 → (路径文字, 路径分段, 备注)。

    路径 = 菜单位置 › 插件 › 页面（父级链 / 对象名）。
    一个插件可能挂在多个菜单下（不同用户组），这些是并列的备选，用 ｜ 分开。
    任何一段都查不到就返回「无」，不猜。
    """
    name = str(ctx.get("pluginName") or "").strip()
    cmd = str(ctx.get("pluginCommand") or "").strip()
    if name and cmd:
        plugin_seg = f"{name}({cmd})"
    else:
        plugin_seg = name or cmd

    pages: list = []
    if ctx.get("kind") in ("meta", "query"):
        chain = metadata_chain(env, ctx.get("metadataId"))
        caps = caption_map(env, [c["name"] for c in chain], owner="[Public Text]")
        for item in chain:
            pages.append(caps.get(item["name"]) or item["name"])
    else:
        for obj in ctx.get("objects") or []:
            if obj.get("name"):
                pages.append(str(obj["name"]))

    menus = menu_paths(env, ctx.get("pluginCommand"))
    alternatives: list = []
    for menu in (menus or [""]):
        segs = [s for s in ([menu] if menu else []) + ([plugin_seg] if plugin_seg else []) + pages
                if s]
        # 去掉相邻重复（插件名和页面名常常是同一个）
        dedup: list = []
        for seg in segs:
            if not dedup or dedup[-1] != seg:
                dedup.append(seg)
        text = " › ".join(dedup)
        if text and text not in alternatives:
            alternatives.append(text)

    if not alternatives:
        return "无", [], "库里查不到菜单、父级链和对象名"
    note = "" if menus else "没有菜单记录（可能只按插件命令打开）"
    return " ｜ ".join(alternatives), alternatives, note


# ---------------------------------------------------------------- 主流程
def build_context(env: str, command: str) -> dict:
    """查出一个功能的现场数据。查不到也返回结构完整的 dict（带 error）。"""
    ctx = {
        "env": env,
        "pluginCommand": command,
        "pluginName": "",
        "pluginFile": "",
        "kind": "unknown",
        "kindLabel": SC.PLUGIN_KIND_LABELS.get("unknown", "未识别类型"),
        "cropMode": "top",
        "objects": [],
        "fields": [],
        "methods": [],
        "intro": "",
        "openPath": "无",
        "openPathParts": [],
        "openPathNote": "",
        "subPages": [],
        "errors": [],
    }

    data = query_meta(env, "plugin", key=command)
    if data.get("error"):
        ctx["errors"].append(str(data["error"]))
        ctx["openPathNote"] = f"查插件失败：{data['error']}"
        return ctx
    rows = data.get("rows") or []
    if not rows:
        ctx["errors"].append(f"库里没有插件命令 {command!r}")
        ctx["openPathNote"] = f"库里没有插件命令 {command!r}"
        return ctx
    row = rows[0]
    ctx["pluginName"] = _cell(row, "PluginName")
    ctx["pluginFile"] = _cell(row, "PluginFileName")
    ctx["metadataId"] = _cell(row, "MetadataId")
    ctx["metadataName"] = _cell(row, "MetadataName")
    kind = SC.classify_plugin_type(ctx["pluginFile"])
    ctx["kind"] = kind
    ctx["kindLabel"] = SC.PLUGIN_KIND_LABELS.get(kind, kind)
    ctx["cropMode"] = SC.crop_mode_for_kind(kind)

    objects: list = []
    fields: list = []
    methods: list = []
    if kind == "mobile":
        detail = query_meta(env, "mobile", key=command)
        objects, fields, methods = _collect_mobile_or_txn(detail)
    elif kind == "static":
        detail = query_meta(env, "txn", key=command)
        objects, fields, methods = _collect_mobile_or_txn(detail)
    elif kind in ("meta", "query"):
        detail = query_meta(env, "query", key=command)
        objects, fields, methods = _collect_query(detail)
        if kind == "meta":
            # 标准元的字段在 SysMetadataField，不在 SysMetadataQuery
            for name in standard_fields(env, ctx.get("metadataId")):
                if name not in fields:
                    fields.append(name)
    else:
        detail = query_meta(env, "query", key=command)
        objects, fields, methods = _collect_query(detail)

    ctx["objects"] = objects[:10]
    ctx["fields"] = [{"name": n} for n in fields[:MAX_FIELDS]]
    ctx["methods"] = [{"name": n} for n in methods[:MAX_FIELDS]]

    caps = caption_map(env, fields + methods)
    for group in ("fields", "methods"):
        for item in ctx[group]:
            item["caption"] = caps.get(item["name"], "")

    # 完整打开路径：元对象必须给出从哪一级菜单进、点到哪一页
    try:
        path, path_parts, note = build_open_path(ctx, env)
    except Exception as err:  # noqa: BLE001
        path, path_parts, note = "无", [], f"查路径失败：{err}"
    ctx["openPath"] = path
    ctx["openPathParts"] = path_parts
    ctx["openPathNote"] = note

    # 子页面：元对象进去以后还能进的页（父页面挂插件，子页面靠 ParentMetadataId）
    if kind in ("meta", "query"):
        ctx["subPages"] = child_pages(env, ctx.get("metadataId"))

    name = ctx["pluginName"] or ctx["metadataName"] or command
    ctx["intro"] = f"正在演示：{name}（{ctx['kindLabel']}）"
    return ctx


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="查 MES 现场数据 → site-context.json")
    ap.add_argument("--env", default="", help="库环境（db/catalog 里的名字，如 jiban-mes-prod）")
    ap.add_argument("--plugin", default="", help="插件命令（如 CKDYN）")
    ap.add_argument("--out", default="", help="输出路径（默认打印到 stdout）")
    ap.add_argument("--json", action="store_true", help="只打 JSON")
    args = ap.parse_args(argv)

    try:
        sys.stdout.reconfigure(encoding="utf-8")
        sys.stderr.reconfigure(encoding="utf-8")
    except Exception:  # noqa: BLE001
        pass

    if not args.env or not args.plugin:
        print("用法：site_context.py --env <库环境> --plugin <插件命令> [--out <文件>]",
              file=sys.stderr, flush=True)
        return 2

    ctx = build_context(args.env, args.plugin)
    ctx["generatedAt"] = time.strftime("%Y-%m-%dT%H:%M:%S%z", time.localtime())

    if args.out:
        out = Path(args.out).expanduser()
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(json.dumps(ctx, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    if args.json:
        print(json.dumps(ctx, ensure_ascii=False))
    else:
        print(f"[site] {ctx['pluginName'] or args.plugin} "
              f"kind={ctx['kind']} crop={ctx['cropMode']} "
              f"字段={len(ctx['fields'])} 按钮={len(ctx['methods'])}")
        print(f"  打开路径 {ctx['openPath']}")
        if ctx.get("openPathNote"):
            print(f"  ! {ctx['openPathNote']}")
        for item in ctx["fields"][:12]:
            print(f"  · {item.get('caption') or item['name']}")
        for err in ctx.get("errors") or []:
            print(f"  ! {err}")
    return 0 if not ctx.get("errors") else 1


if __name__ == "__main__":
    raise SystemExit(main())
