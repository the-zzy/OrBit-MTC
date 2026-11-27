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

CARD_JSON = """{
  "title": "一句话总结",
  "functions": "涉及的功能，写插件命令或界面名",
  "procedures": "涉及的存储过程名，没有就写无",
  "userWords": "用户描述的原话，尽量照录",
  "coreRequest": "用户核心诉求",
  "reasonable": "是 或 否 或 未确认",
  "defaultSolution": "默认解决方案",
  "impactScope": "默认解决方案影响的范围",
  "accepted": "是 或 否 或 未确认",
  "handoff": false,
  "target": {"mcp": "jiban-mes-prod", "category": "ops", "feature": "english-feature-name"}
}"""

AGENT_INSTRUCTIONS = """【计划模式】
这一回合只做收集和写任务卡，不要改动任何东西，也不要执行写操作。

先把事实查清楚（读仓库、查库），再写成一张任务卡。
最后用一个 ```json 代码块收尾，代码块里不要再夹别的说明。格式：

""" + CARD_JSON + """

mcp 只能从这些里面选：""" + "、".join(MCP_NAMES) + """。
category 只能是 """ + "、".join(CATEGORIES) + """。feature 用小写英文和连字符。
还有没问清的点就继续问，handoff 必须是 false。问清了、要交给管理员处理时，handoff 写 true。"""

# 普通用户计划模式只能提交需求，库就这四套正式环境。
USER_PLAN_LIBRARIES = (
    {"id": "jiban-mes-prod", "label": "基板"},
    {"id": "zongzhuang-mes-prod", "label": "总装"},
    {"id": "guangyuan-wms-prod", "label": "光元WMS"},
    {"id": "guangyuan-mes-prod", "label": "光元MES"},
)


def user_requirement_instructions(source: str, label: str) -> str:
    """普通用户提交需求：问清需求和难点，再写成任务卡交给管理员。"""
    return f"""【提交需求】
对方是现场用户，在提交需求，不是来做开发。只判断现有功能能不能做。
不新建表、元对象、看板、API、标签，不给改过程、写库或执行的步骤。

库已经选定，只能查这一套正式库：{label}（{source}）。不要换库，不要碰测试库，也不要查另外三套。

查库、读文件只在后台做，用来把需求问完整、把难点讲清楚。不要把排查过程写给对方。

回复正文只写给对方看的话，用现场能懂的说法。正文里不要出现这些：
你正在查什么、读了哪个文件、文件路径、表名、过程名、插件内部名、SQL、代码、任务卡字段名。
也不要问对方数据库、表或过程叫什么，这些你自己查。

要问的是需求本身，用来把任务卡补全：是哪个界面、要做到哪一步、和现在的做法差在哪、会影响谁、现有做法对方能不能接受。
难点用对方听得懂的话讲：现有这个界面做不到的事、做下去会碰到谁、需要对方拍板的点。不要把难点写成技术方案。

按这个顺序做，步骤本身不要写进回复：
1. 没有功能名或界面名，先问是哪个界面。不要猜。
2. 对照现有功能，看这个需求现在能不能做到。
3. 需求还没说清，或者做下去会卡住：正文只写问题。每个问题说明卡在哪里、需要对方定什么。一次把还缺的问完。
4. 还有难点就不要给方案，也不要说已经交给管理员。任务卡先填已经知道的项，reasonable、accepted 写未确认，defaultSolution 留空，handoff 必须是 false。
5. 没有难点了，才在正文里讲一个默认做法、会影响谁，并问接不接受。
6. 对方接受，accepted 写 是，handoff 写 false。
7. 对方不接受，或现有功能做不到、必须管理员处理，handoff 写 true。正文用口语重述核心诉求、难点和默认做法。

全文最后单独放一个 ```json 代码块。页面不会展示这段，只用来写任务卡。代码块前后不要再解释。格式：

{{
  "title": "一句话总结",
  "functions": "涉及的功能",
  "procedures": "涉及的存储过程，没有就写无",
  "userWords": "用户描述的原话",
  "coreRequest": "用户核心诉求",
  "reasonable": "是 或 否 或 未确认",
  "defaultSolution": "默认解决方案",
  "impactScope": "默认解决方案影响的范围",
  "accepted": "是 或 否 或 未确认",
  "handoff": false,
  "target": {{"mcp": "{source}", "category": "ops", "feature": "english-feature-name"}}
}}

feature 用小写英文和连字符。还有难点，或对方还没表态时，handoff 必须是 false。"""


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
        card = card_from(data)
        card["handoff"] = bool(data.get("handoff"))
        items.append(
            {
                "id": data.get("id", path.stem),
                "title": data.get("title", ""),
                "status": data.get("status", STATUS_COLLECTING),
                "statusLabel": STATUS_LABELS.get(str(data.get("status") or ""), "收集中"),
                "target": data.get("target") or {},
                "conversationId": data.get("conversationId", ""),
                "account": data.get("account", ""),
                "archivePath": data.get("archivePath", ""),
                "history": data.get("history") or [],
                "createdAt": data.get("createdAt", ""),
                "updatedAt": data.get("updatedAt", ""),
                **card,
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


def blank_card() -> dict:
    return {
        "functions": "",
        "procedures": "",
        "userWords": "",
        "coreRequest": "",
        "reasonable": "",
        "defaultSolution": "",
        "impactScope": "",
        "accepted": "",
        "handoff": False,
    }


def normalize_choice(value: str) -> str:
    text = str(value or "").strip()
    lowered = text.lower()
    if text in ("是", "合理", "接受") or lowered in ("yes", "true"):
        return "是"
    if text in ("否", "不合理", "不接受") or lowered in ("no", "false"):
        return "否"
    if text in ("未确认", "未知", "还没问"):
        return "未确认"
    return ""


def normalize_handoff(value) -> bool:
    if isinstance(value, bool):
        return value
    return normalize_choice(value) == "是"


def card_from(data: dict) -> dict:
    card = blank_card()
    card["functions"] = str(data.get("functions") or "").strip()[:4000]
    card["procedures"] = str(data.get("procedures") or "").strip()[:4000]
    card["userWords"] = str(data.get("userWords") or data.get("user_words") or "").strip()[:8000]
    card["coreRequest"] = str(data.get("coreRequest") or data.get("core_request") or "").strip()[:4000]
    card["reasonable"] = normalize_choice(data.get("reasonable"))
    card["defaultSolution"] = str(data.get("defaultSolution") or data.get("default_solution") or "").strip()[:8000]
    card["impactScope"] = str(data.get("impactScope") or data.get("impact_scope") or "").strip()[:4000]
    card["accepted"] = normalize_choice(data.get("accepted"))
    if "handoff" in data or "ready" in data:
        card["handoff"] = normalize_handoff(data.get("handoff", data.get("ready")))
    return card


def extract_plan(text: str) -> dict:
    """从 Agent 输出里抠出任务卡。找不到 JSON 就把整段文字当用户原话。"""
    blocks = re.findall(r"```json\s*(.*?)```", text or "", re.S)
    for block in reversed(blocks):
        try:
            data = json.loads(block.strip())
        except json.JSONDecodeError:
            continue
        if not isinstance(data, dict):
            continue
        parsed = {
            "title": str(data.get("title") or "").strip()[:300],
            "target": normalize_target(data.get("target")),
            **card_from(data),
        }
        if "handoff" in data or "ready" in data:
            parsed["handoffSet"] = True
        return parsed
    return {
        "title": "",
        "target": normalize_target({}),
        **blank_card(),
        "userWords": (text or "").strip()[:8000],
    }


def new_plan(conversation_id: str = "", title: str = "") -> dict:
    plan = {
        "id": f"plan-{secrets.token_hex(6)}",
        "title": title.strip()[:300],
        "status": STATUS_COLLECTING,
        "target": normalize_target({}),
        "conversationId": conversation_id,
        "archivePath": "",
        "createdAt": now(),
        "updatedAt": now(),
        "history": [{"at": now(), "to": STATUS_COLLECTING, "note": "开始收集"}],
        **blank_card(),
    }
    return write_plan(plan)


def fill_card(plan: dict, extracted: dict) -> None:
    for key, value in card_from(extracted).items():
        if key == "handoff":
            if extracted.get("handoffSet"):
                plan["handoff"] = value
            continue
        if value:
            plan[key] = value


def apply_agent_result(conversation_id: str, extracted: dict) -> dict:
    """Agent 跑完一轮，把任务卡补上。handoff 为真才转接管理员。"""
    plan = latest_plan(conversation_id)
    if plan is None or plan.get("status") == STATUS_ARCHIVED:
        plan = new_plan(conversation_id, extracted.get("title", ""))

    if extracted.get("title"):
        plan["title"] = extracted["title"]
    fill_card(plan, extracted)
    raw_target = extracted.get("target") if isinstance(extracted.get("target"), dict) else {}
    target = normalize_target(raw_target)
    current = plan.get("target") or {}
    explicit_category = str(raw_target.get("category") or "").strip().lower()
    plan["target"] = {
        "mcp": target["mcp"] or current.get("mcp", ""),
        "category": explicit_category if explicit_category in CATEGORIES else (current.get("category") or "dev"),
        "feature": target["feature"] or current.get("feature", ""),
    }
    if not plan.get("title"):
        plan["title"] = "未命名任务"
    if plan.get("handoff"):
        return set_status(plan, STATUS_REVIEW, "转接管理员")
    return set_status(plan, STATUS_COLLECTING, "还在确认，不转接")


def apply_edits(plan: dict, payload: dict) -> dict:
    plan["title"] = str(payload.get("title") or plan.get("title") or "").strip()[:300]
    card = card_from(payload)
    card["handoff"] = normalize_handoff(payload.get("handoff"))
    plan.update(card)
    if "target" in payload:
        plan["target"] = normalize_target(payload.get("target"))
    if plan.get("handoff") and plan.get("status") == STATUS_COLLECTING:
        return set_status(plan, STATUS_REVIEW, "转接管理员")
    return write_plan(plan)


def set_status(plan: dict, status: str, note: str = "") -> dict:
    previous = str(plan.get("status") or "")
    if previous != status:
        plan["status"] = status
        history = plan.get("history")
        if not isinstance(history, list):
            history = []
        history.append({"at": now(), "from": previous, "to": status, "note": note})
        plan["history"] = history
    return write_plan(plan)


def plan_markdown(plan: dict) -> str:
    target = plan.get("target") or {}
    fields = (
        ("标题（总结）", plan.get("title") or "未命名任务"),
        ("涉及的功能", plan.get("functions")),
        ("涉及存储过程", plan.get("procedures")),
        ("用户描述的原话记录", plan.get("userWords")),
        ("用户核心诉求", plan.get("coreRequest")),
        ("诉求是否合理", plan.get("reasonable") or "未确认"),
        ("默认解决方案", plan.get("defaultSolution")),
        ("默认解决方案影响的范围", plan.get("impactScope")),
        ("用户是否接受默认解决方案", plan.get("accepted") or "未确认"),
        ("是否转接管理员", "是" if plan.get("handoff") else "否"),
    )
    lines = [f"# {plan.get('title') or '未命名任务'}", ""]
    lines.append(f"- 库：{target.get('mcp') or '未指定'}")
    lines.append(f"- 类别：{target.get('category') or 'dev'}")
    lines.append(f"- 归档时间：{now()}")
    lines.append("")
    for label, value in fields:
        lines.append(f"## {label}")
        lines.append("")
        lines.append(str(value or "").strip() or "（空）")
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


def discard_plan(plan: dict) -> dict:
    """作废：留着记录，不写进 tasks/。"""
    plan["archivePath"] = ""
    return set_status(plan, STATUS_ARCHIVED, "已作废，未归档到 tasks")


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
