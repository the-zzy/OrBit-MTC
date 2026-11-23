"""计划模式：收集任务 → 提交评审 → 定稿归档。

计划存在 super-agent/plans/{id}.json；定稿时写进 tasks/{库}/{类别}/{功能}/plan.md，
并往 tasks/README.md 的「当前任务」表加一行。
"""

from __future__ import annotations

import json
import re
import secrets
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PLAN_DIR = ROOT / "super-agent" / "plans"
TASKS_DIR = ROOT / "tasks"
TASKS_README = TASKS_DIR / "README.md"

MCP_NAMES = (
    "jiban-mes-prod",
    "jiban-mes-test",
    "zongzhuang-mes-prod",
    "zongzhuang-mes-test",
    "tongxin-mes-prod",
    "guangyuan-mes-prod",
    "guangyuan-wms-prod",
    "shuma-mes-prod",
)
CATEGORIES = ("dev", "flow", "plugin", "ops")

STATUS_COLLECTING = "collecting"
STATUS_REVIEW = "review"
STATUS_ARCHIVED = "archived"
STATUS_LABELS = {
    STATUS_COLLECTING: "收集中",
    STATUS_REVIEW: "待优化",
    STATUS_ARCHIVED: "已归档",
}

PLAN_ID = re.compile(r"^[A-Za-z0-9-]{8,64}$")
FEATURE_NAME = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")

MCP_ALIASES: dict[str, str] = {}
for _name in MCP_NAMES:
    MCP_ALIASES[_name] = _name
    _short = _name.replace("-prod", "").replace("-test", "")
    MCP_ALIASES.setdefault(_short, _name)
    MCP_ALIASES.setdefault(_short.split("-")[0], _name)

AGENT_INSTRUCTIONS = """【计划模式】
这一回合只做收集和方案设计，不要改动任何东西，也不要执行写操作。

先把事实查清楚（读仓库、查库），再给出能落地的实施计划。
最后用一个 ```json 代码块收尾，代码块里不要再夹别的说明。格式：

{
  "title": "任务标题",
  "summary": "这次要做什么、动到哪几套库和表、怎么验收",
  "target": {"mcp": "jiban-mes-prod", "category": "dev", "feature": "english-feature-name"},
  "steps": [
    {"title": "步骤标题", "detail": "这一步查什么、改哪里、产出什么"}
  ]
}

mcp 只能从这些里面选：""" + "、".join(MCP_NAMES) + """。
category 只能是 """ + "、".join(CATEGORIES) + """。feature 用小写英文和连字符。"""


class PlanError(RuntimeError):
    """给页面看的计划错误。"""


def now() -> str:
    return datetime.now().astimezone().isoformat(timespec="seconds")


def plan_path(plan_id: str) -> Path:
    if not PLAN_ID.fullmatch(plan_id):
        raise PlanError("没有这个计划")
    return PLAN_DIR / f"{plan_id}.json"


def read_plan(plan_id: str) -> dict | None:
    try:
        path = plan_path(plan_id)
    except PlanError:
        return None
    if not path.is_file():
        return None
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return None
    return data if isinstance(data, dict) else None


def write_plan(plan: dict) -> dict:
    PLAN_DIR.mkdir(parents=True, exist_ok=True)
    plan["updatedAt"] = now()
    path = plan_path(str(plan.get("id") or ""))
    path.write_text(json.dumps(plan, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
    return plan


def list_plans(conversation_id: str = "") -> list[dict]:
    if not PLAN_DIR.is_dir():
        return []
    items = []
    for path in PLAN_DIR.glob("*.json"):
        if not PLAN_ID.fullmatch(path.stem):
            continue
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            continue
        if not isinstance(data, dict):
            continue
        if conversation_id and str(data.get("conversationId") or "") != conversation_id:
            continue
        items.append(
            {
                "id": data.get("id", path.stem),
                "title": data.get("title", ""),
                "summary": data.get("summary", ""),
                "status": data.get("status", STATUS_COLLECTING),
                "statusLabel": STATUS_LABELS.get(str(data.get("status") or ""), "收集中"),
                "target": data.get("target") or {},
                "steps": data.get("steps") or [],
                "conversationId": data.get("conversationId", ""),
                "archivePath": data.get("archivePath", ""),
                "history": data.get("history") or [],
                "createdAt": data.get("createdAt", ""),
                "updatedAt": data.get("updatedAt", ""),
            }
        )
    items.sort(key=lambda item: str(item.get("updatedAt") or ""), reverse=True)
    return items


def latest_plan(conversation_id: str) -> dict | None:
    if not conversation_id:
        return None
    for item in list_plans(conversation_id):
        return read_plan(item["id"])
    return None


def normalize_target(raw) -> dict:
    source = raw if isinstance(raw, dict) else {}
    mcp = MCP_ALIASES.get(str(source.get("mcp") or source.get("source") or "").strip().lower(), "")
    category = str(source.get("category") or "").strip().lower()
    feature = str(source.get("feature") or "").strip().lower()
    return {
        "mcp": mcp,
        "category": category if category in CATEGORIES else "dev",
        "feature": feature if FEATURE_NAME.fullmatch(feature) else "",
    }


def normalize_steps(raw) -> list[dict]:
    items = raw if isinstance(raw, list) else []
    steps = []
    for index, item in enumerate(items):
        if isinstance(item, str):
            title, detail, identifier, done = item.strip(), "", "", False
        elif isinstance(item, dict):
            title = str(item.get("title") or "").strip()
            detail = str(item.get("detail") or item.get("description") or "").strip()
            identifier = str(item.get("id") or "").strip()[:40]
            done = bool(item.get("done"))
        else:
            continue
        if not title and not detail:
            continue
        steps.append(
            {
                "id": identifier or f"s{index + 1}",
                "title": title[:300],
                "detail": detail[:4000],
                "done": done,
            }
        )
    return steps[:60]


def extract_plan(text: str) -> dict:
    """从 Agent 输出里抠出结构化计划。找不到 JSON 就把整段文字当说明。"""
    blocks = re.findall(r"```json\s*(.*?)```", text or "", re.S)
    for block in reversed(blocks):
        try:
            data = json.loads(block.strip())
        except json.JSONDecodeError:
            continue
        if not isinstance(data, dict):
            continue
        return {
            "title": str(data.get("title") or "").strip()[:300],
            "summary": str(data.get("summary") or "").strip()[:8000],
            "target": normalize_target(data.get("target")),
            "steps": normalize_steps(data.get("steps")),
        }
    return {
        "title": "",
        "summary": (text or "").strip()[:8000],
        "target": normalize_target({}),
        "steps": [],
    }


def new_plan(conversation_id: str = "", title: str = "") -> dict:
    plan = {
        "id": f"plan-{secrets.token_hex(6)}",
        "title": title.strip()[:300],
        "summary": "",
        "status": STATUS_COLLECTING,
        "target": normalize_target({}),
        "steps": [],
        "conversationId": conversation_id,
        "archivePath": "",
        "createdAt": now(),
        "updatedAt": now(),
        "history": [{"at": now(), "to": STATUS_COLLECTING, "note": "开始收集"}],
    }
    return write_plan(plan)


def apply_agent_result(conversation_id: str, extracted: dict) -> dict:
    """Agent 跑完一轮，把计划补上并推进到「待优化」。"""
    plan = latest_plan(conversation_id)
    if plan is None or plan.get("status") == STATUS_ARCHIVED:
        plan = new_plan(conversation_id, extracted.get("title", ""))

    if extracted.get("title"):
        plan["title"] = extracted["title"]
    if extracted.get("summary"):
        plan["summary"] = extracted["summary"]
    if extracted.get("steps"):
        plan["steps"] = extracted["steps"]
    target = normalize_target(extracted.get("target"))
    current = plan.get("target") or {}
    plan["target"] = {
        "mcp": target["mcp"] or current.get("mcp", ""),
        "category": target["category"] or current.get("category", "dev"),
        "feature": target["feature"] or current.get("feature", ""),
    }
    if not plan.get("title"):
        plan["title"] = "未命名任务"
    return set_status(plan, STATUS_REVIEW, "Agent 收集完了，提交给你看")


def apply_edits(plan: dict, payload: dict) -> dict:
    plan["title"] = str(payload.get("title") or plan.get("title") or "").strip()[:300]
    plan["summary"] = str(payload.get("summary", plan.get("summary") or "")).strip()[:8000]
    plan["target"] = normalize_target(payload.get("target", plan.get("target")))
    plan["steps"] = normalize_steps(payload.get("steps", plan.get("steps")))
    return write_plan(plan)


def set_status(plan: dict, status: str, note: str = "") -> dict:
    previous = str(plan.get("status") or "")
    if previous == status:
        return plan
    plan["status"] = status
    history = plan.get("history")
    if not isinstance(history, list):
        history = []
    history.append({"at": now(), "from": previous, "to": status, "note": note})
    plan["history"] = history
    return write_plan(plan)


def plan_markdown(plan: dict) -> str:
    target = plan.get("target") or {}
    lines = [f"# {plan.get('title') or '未命名任务'}", ""]
    lines.append(f"- 库：{target.get('mcp') or '未指定'}")
    lines.append(f"- 类别：{target.get('category') or 'dev'}")
    lines.append(f"- 归档时间：{now()}")
    lines.append("")
    lines.append((plan.get("summary") or "").strip() or "（没有说明）")
    lines.append("")
    lines.append("## 步骤")
    lines.append("")
    steps = plan.get("steps") or []
    if not steps:
        lines.append("- （还没有步骤）")
    for step in steps:
        mark = "x" if step.get("done") else " "
        lines.append(f"- [{mark}] {step.get('title') or '未命名步骤'}")
        detail = str(step.get("detail") or "").strip()
        if detail:
            lines.append(f"  - {detail}")
    lines.append("")
    return "\n".join(lines)


def update_tasks_readme(title: str, folder: str) -> None:
    """往 tasks/README.md 的「当前任务」表加一行。已有就跳过。"""
    if not TASKS_README.is_file():
        return
    lines = TASKS_README.read_text(encoding="utf-8").splitlines()
    if any(folder in line for line in lines):
        return
    header = None
    for index, line in enumerate(lines):
        stripped = line.strip()
        if stripped.startswith("|") and "任务" in stripped and "目录" in stripped:
            header = index
            break
    if header is None:
        return
    end = header + 1
    for index in range(header + 1, len(lines)):
        stripped = lines[index].strip()
        if stripped.startswith("|"):
            end = index + 1
        elif stripped:
            break
    lines.insert(end, f"| {title or '未命名任务'} | `{folder}/` |")
    TASKS_README.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def archive_plan(plan: dict) -> dict:
    target = plan.get("target") or {}
    mcp = str(target.get("mcp") or "").strip()
    category = str(target.get("category") or "").strip()
    feature = str(target.get("feature") or "").strip()
    if mcp not in MCP_NAMES:
        raise PlanError("归档前要选一个库")
    if category not in CATEGORIES:
        raise PlanError("归档前要选一个类别")
    if not FEATURE_NAME.fullmatch(feature):
        raise PlanError("功能名要用小写英文和连字符")

    folder = TASKS_DIR / mcp / category / feature
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "plan.md").write_text(plan_markdown(plan), encoding="utf-8", newline="\n")
    relative = f"tasks/{mcp}/{category}/{feature}"
    update_tasks_readme(plan.get("title", ""), relative)
    plan["archivePath"] = f"{relative}/plan.md"
    return set_status(plan, STATUS_ARCHIVED, "已归档")
