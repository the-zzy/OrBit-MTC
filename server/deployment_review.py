"""Archive SQL snapshots and publish them to a configured database."""

import hashlib
import json
import logging
import re
import subprocess
import tempfile
import uuid
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from pathlib import Path
from threading import Lock

from fastapi import APIRouter, Header, HTTPException, Request
from pydantic import BaseModel, Field

from agent import runner
from db.procedure_rules import check_procedures, definitions

ROOT = Path(__file__).resolve().parents[1]
ARCHIVE = ROOT / "var" / "deployments"
AGENT_SUBMIT = "/api/deployment/agent-submit"
LOG = logging.getLogger(__name__)
# 单个文件上限 1 MB，整包上限 8 MB。存储过程脚本动辄上百万字，
# 96 KB 会把正常的过程发布卡死。
MAX_FILE_BYTES = 1_048_576
MAX_PACKAGE_BYTES = 8_388_608

# 发布包按内容归类，只用于记录展示。
CATEGORY_LABELS = {
    "table-create": "表-新增",
    "table-change": "表-修改",
    "proc-create": "存储过程-新增",
    "proc-change": "存储过程-修改",
}
# 从高到低匹配，一个文件命中多类时取最高风险的一类。
CATEGORY_RULES = (
    ("proc-change", re.compile(r"\bALTER\s+(?:PROCEDURE|PROC|FUNCTION|VIEW|TRIGGER)\b", re.I)),
    ("proc-create", re.compile(r"\bCREATE\s+(?:OR\s+ALTER\s+)?(?:PROCEDURE|PROC|FUNCTION|VIEW|TRIGGER)\b", re.I)),
    ("table-change", re.compile(r"\b(?:ALTER\s+TABLE|DROP\s+TABLE|TRUNCATE\s+TABLE|UPDATE|DELETE|MERGE)\b", re.I)),
    ("table-create", re.compile(r"\b(?:CREATE\s+TABLE|INSERT)\b", re.I)),
)


def strip_sql_comments(text: str) -> str:
    text = re.sub(r"/\*.*?\*/", " ", text, flags=re.S)
    return re.sub(r"--[^\n]*", " ", text)


def classify_sql(text: str) -> str:
    body = strip_sql_comments(text)
    for category, pattern in CATEGORY_RULES:
        if pattern.search(body):
            return category
    return "table-create"


class DeployRequest(BaseModel):
    source: str = Field(pattern=r"^[a-z0-9-]+-(?:prod|test)$", max_length=80)
    paths: list[str] = Field(min_length=1, max_length=20)
    expected_result: str = Field(min_length=1, max_length=4000)
    procedures: list[str] = Field(max_length=50)
    evidence: list[str] = Field(default_factory=list, max_length=20)


def read_file(path: str, extensions: set[str]) -> tuple[str, bytes]:
    file = (ROOT / path).resolve()
    if not file.is_relative_to(ROOT / "tasks") or file.suffix.lower() not in extensions or not file.is_file():
        raise HTTPException(400, f"文件 {path} 必须存在于 tasks 目录下，且扩展名为 {', '.join(sorted(extensions))}")
    with file.open("rb") as stream:
        data = stream.read(MAX_FILE_BYTES + 1)
    if not data or len(data) > MAX_FILE_BYTES:
        raise HTTPException(400, f"文件 {path} 必须非空且不超过 {MAX_FILE_BYTES // 1024} KB")
    try:
        data.decode("utf-8-sig")
    except UnicodeDecodeError:
        raise HTTPException(400, "发布文件需使用 UTF-8 编码") from None
    return file.relative_to(ROOT).as_posix(), data


def check_package(files: list[dict], snapshots: dict[str, bytes]) -> None:
    recovery = set()
    changes = []
    for item in files:
        text = snapshots[item["snapshot"]].decode("utf-8-sig")
        if item["role"] == "sql":
            changes.extend((item["path"], proc) for proc in check_procedures(text, item["path"])
                           if proc.verb != "create")
        elif Path(item["path"]).suffix.lower() == ".sql":
            recovery.update(proc.name for proc in definitions(text) if proc.verb != "create")
    missing = [f"{path}:{proc.line} {proc.name} 缺少恢复原定义的回滚 SQL。请将同名过程的 ALTER 脚本放入 evidence。"
               for path, proc in changes if proc.name not in recovery]
    if missing:
        raise ValueError("\n".join(missing))


def save(folder: Path, record: dict, status: str, **changes) -> None:
    updated = {**record, **changes, "status": status}
    event = {"status": status, "time": datetime.now(timezone.utc).isoformat(timespec="milliseconds")}
    updated["events"] = [*record.get("events", []), event]
    temp = folder / "record.tmp"
    temp.write_text(json.dumps(updated, ensure_ascii=False, indent=2), encoding="utf-8")
    temp.replace(folder / "record.json")
    record.update(updated)


def process_submission(folder: Path, record: dict) -> None:
    save(folder, record, "publishing")
    # Copy, verify and execute the same bytes. Never reopen the working files.
    try:
        with tempfile.TemporaryDirectory() as work:
            paths = []
            snapshots = {}
            for item in record["files"]:
                data = (folder / item["snapshot"]).read_bytes()
                if hashlib.sha256(data).hexdigest() != item["sha256"]:
                    save(folder, record, "blocked", error="归档快照哈希不匹配")
                    return
                snapshots[item["snapshot"]] = data
                if item["role"] == "sql":
                    snapshot = Path(work) / item["snapshot"]
                    snapshot.write_bytes(data)
                    paths.append(str(snapshot))
            try:
                check_package(record["files"], snapshots)
            except ValueError as error:
                save(folder, record, "blocked", error=str(error))
                return
            with (folder / "execution.log").open("wb") as log:
                subprocess.run(
                    [str(runner.SHELL_PYTHON), "-I", "-X", "utf8",
                     str(ROOT / "scripts" / "sql_put.py"), record["source"], *paths, "--reviewed-release"],
                    stdout=log, stderr=subprocess.STDOUT, timeout=300, check=True,
                )
    except (OSError, subprocess.SubprocessError):
        save(folder, record, "unconfirmed", error="执行未确认，请核对目标库和归档日志后再决定下一步")
        return
    save(folder, record, "released")


def load_record(folder: Path) -> dict:
    return json.loads((folder / "record.json").read_text(encoding="utf-8"))


class DeploymentQueue:
    def __init__(self):
        self.worker = ThreadPoolExecutor(max_workers=1, thread_name_prefix="sql-deployment")
        self.capabilities: dict[str, tuple[str, str]] = {}
        self.lock = Lock()

    def grant(self, user: str, conversation: str) -> str:
        token = uuid.uuid4().hex + uuid.uuid4().hex
        with self.lock:
            self.capabilities[token] = (user, conversation)
        return token

    def revoke(self, token: str) -> None:
        with self.lock:
            self.capabilities.pop(token, None)

    def agent_identity(self, token: str) -> tuple[str, str]:
        with self.lock:
            identity = self.capabilities.get(token)
        if identity is None:
            raise HTTPException(403, "提交授权已失效")
        return identity

    def enqueue(self, payload: DeployRequest, user: str, conversation: str = "") -> dict:
        if not (ROOT / "db" / "catalog" / payload.source).is_file():
            raise HTTPException(400, "请选择已配置的正式或测试环境")
        expected = payload.expected_result.strip()
        procedures = [name.strip() for name in payload.procedures]
        if not expected or any(not name or len(name) > 260 for name in procedures):
            raise HTTPException(400, "请填写预期结果及有效的存储过程名称")
        files, snapshots, categories = [], {}, []
        seen = set()
        for role, paths, extensions in (
            ("sql", payload.paths, {".sql"}),
            ("evidence", payload.evidence, {".sql", ".md", ".txt", ".json"}),
        ):
            for path in paths:
                original, data = read_file(path, extensions)
                if original.casefold() in seen:
                    raise HTTPException(400, "发布包包含重复文件")
                seen.add(original.casefold())
                snapshot = f"{len(files) + 1:02d}{Path(original).suffix.lower()}"
                files.append({"path": original, "snapshot": snapshot, "role": role,
                              "sha256": hashlib.sha256(data).hexdigest()})
                snapshots[snapshot] = data
                if role == "sql":
                    category = classify_sql(data.decode("utf-8-sig"))
                    categories.append({"path": original, "category": category,
                                       "label": CATEGORY_LABELS[category]})
        if sum(map(len, snapshots.values())) > MAX_PACKAGE_BYTES:
            raise HTTPException(400, f"发布包总大小不得超过 {MAX_PACKAGE_BYTES // 1024 // 1024} MB")
        try:
            check_package(files, snapshots)
        except ValueError as error:
            raise HTTPException(400, str(error)) from None
        sql_hashes = [item["sha256"] for item in files if item["role"] == "sql"]
        with self.lock:
            for file in ARCHIVE.glob("*/record.json"):
                previous = load_record(file.parent)
                if (previous.get("flow") != "publish" or previous["user"] != user
                        or previous["conversation"] != conversation or previous["source"] != payload.source):
                    continue
                prior_hashes = [item["sha256"] for item in previous["files"] if item["role"] == "sql"]
                if previous["status"] in ("queued", "publishing", "unconfirmed") and prior_hashes == sql_hashes:
                    return previous
                if (previous["status"] == "released" and previous["intent"] == expected
                        and previous.get("procedures") == procedures and previous["files"] == files):
                    return previous
            job = uuid.uuid4().hex
            folder = ARCHIVE / job
            folder.mkdir(parents=True)
            for name, data in snapshots.items():
                (folder / name).write_bytes(data)
            record = {"id": job, "user": user, "conversation": conversation, "source": payload.source,
                      "intent": expected, "procedures": procedures, "flow": "publish",
                      "categories": categories, "files": files}
            save(folder, record, "queued")
            self.worker.submit(process_submission, folder, dict(record))
        return record

    def resume(self) -> None:
        records = [(file.parent, load_record(file.parent)) for file in ARCHIVE.glob("*/record.json")]
        for folder, record in sorted(records, key=lambda item: item[1]["events"][0]["time"]):
            if record.get("flow") == "publish" and record["status"] == "queued":
                self.worker.submit(process_submission, folder, record)
            elif record["status"] in ("publishing", "releasing"):
                save(folder, record, "unconfirmed", error="部署期间服务重启，请先核对目标库")


queue = DeploymentQueue()


def make_router(is_admin, acting_user) -> APIRouter:
    router = APIRouter(prefix="/api/deployment")

    def require_admin() -> str:
        if not is_admin():
            raise HTTPException(403, "需要工作台管理员权限")
        return acting_user()

    def require_agent(request: Request, token: str) -> tuple[str, str]:
        if not request.client or request.client.host not in ("127.0.0.1", "::1"):
            raise HTTPException(403, "仅接受工作台本机 Agent 提交")
        return queue.agent_identity(token)

    @router.post("/agent-submit", status_code=202)
    def agent_submit(payload: DeployRequest, request: Request, x_deployment_token: str = Header(default="")) -> dict:
        user, conversation = require_agent(request, x_deployment_token)
        return queue.enqueue(payload, user, conversation)

    @router.get("/agent-submit")
    def agent_result(job_id: str, request: Request, x_deployment_token: str = Header(default="")) -> dict:
        user, conversation = require_agent(request, x_deployment_token)
        if not re.fullmatch(r"[a-f0-9]{32}", job_id):
            raise HTTPException(404, "找不到此提交")
        try:
            record = load_record(ARCHIVE / job_id)
        except FileNotFoundError:
            raise HTTPException(404, "找不到此提交") from None
        if (record["user"], record["conversation"]) != (user, conversation):
            raise HTTPException(404, "找不到此提交")
        return {key: record[key] for key in
                ("id", "source", "status", "categories", "error") if key in record}

    @router.get("/submissions")
    def submissions(conversation: str = "") -> list[dict]:
        user = require_admin()
        results = []
        for file in ARCHIVE.glob("*/record.json"):
            record = load_record(file.parent)
            if record["user"] == user and (not conversation or record["conversation"] == conversation):
                results.append(record)
        return sorted(results, key=lambda record: record["events"][0]["time"], reverse=True)[:30]

    return router
