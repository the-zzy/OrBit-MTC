"""Service-owned daily archive for the workbench."""

import json
import logging
import os
import subprocess
from collections import Counter, defaultdict
from datetime import datetime, time, timedelta, timezone
from pathlib import Path
from threading import Event, Lock, Thread

SHANGHAI = timezone(timedelta(hours=8))
RUN_AT = time(18)
log = logging.getLogger(__name__)


def atomic_write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_suffix(".tmp")
    temp.write_text(text, encoding="utf-8")
    os.replace(temp, path)


def daily_report(root: Path, history: Path, date: str) -> str:
    totals = Counter()
    tools = Counter()
    usage = defaultdict(Counter)
    for path in history.glob("*.jsonl"):
        active = False
        with path.open(encoding="utf-8") as stream:
            for line in stream:
                try:
                    record = json.loads(line)
                    stamp = datetime.fromisoformat(record["timestamp"])
                    if stamp.tzinfo is None or stamp.astimezone(SHANGHAI).date().isoformat() != date:
                        continue
                except (ValueError, KeyError, TypeError):
                    continue
                active = True
                totals["回合"] += 1
                totals["错误"] += bool(record.get("isError"))
                totals["额度快照"] += bool(record.get("quota"))
                totals["上下文范围"] += bool((record.get("meta") or {}).get("contextScope"))
                for name, value in (record.get("usage") or {}).items():
                    if name in {"input_tokens", "output_tokens", "cache_read_input_tokens", "cache_creation_input_tokens"} and isinstance(value, int):
                        usage[record.get("model") or "未知模型"][name] += value
                for event in record.get("timeline") or []:
                    if event.get("kind") == "tool":
                        name = event.get("name") or event.get("tool") or "未知工具"
                        tools[name] += 1
                        totals["工具失败"] += bool(event.get("isError"))
        totals["对话"] += active

    ledger = root / "tasks" / "README.md"
    completed = []
    if ledger.is_file():
        for line in ledger.read_text(encoding="utf-8").splitlines():
            fields = [field.strip() for field in line.strip("|").split("|")]
            if line.startswith("|") and date in fields and len(fields) >= 4:
                completed.append(fields[0])
            elif line.startswith("|") and date in line and "已完成" in line:
                completed.append(fields[0])
    status = subprocess.run(
        ["git", "status", "--porcelain=v1", "-z", "--untracked-files=all"],
        cwd=root, capture_output=True, encoding="utf-8", errors="replace", timeout=15, check=True,
    )
    docs = Counter()
    entries = iter(status.stdout.split("\0"))
    for entry in entries:
        flags, name = entry[:2], entry[3:]
        if any(flag in flags for flag in "RC"):
            next(entries, "")
        if name.lower().endswith(".md"):
            docs["新增" if flags in ("??", "A ") else "变更"] += 1

    lines = [f"# OrBitMES 工作台日报 {date}", "", "## 完成任务", ""]
    lines.extend([f"- {name}" for name in dict.fromkeys(completed)] or ["任务台账暂无标明当天完成的记录。"])
    lines.extend(["", "## 对话、工具与额度", ""])
    lines.extend(f"- {name}：{totals[name]}" for name in ("对话", "回合", "错误", "工具失败", "额度快照", "上下文范围"))
    lines.extend(f"- {name}：{count} 次" for name, count in tools.most_common())
    lines.extend(f"- {model}：{', '.join(f'{key} {value:,}' for key, value in sorted(metrics.items()))}" for model, metrics in usage.items())
    lines.extend([
        "", "统计覆盖工作台留档。额度快照计数无法换算为剩余额度。压缩和续接次数需要专门的事件记录。",
        "", "## 文档", "", f"当前 Git 工作树有 {docs['新增']} 份新增 Markdown、{docs['变更']} 份变更 Markdown，包含跨日积累。",
        "", "## 评价与修复计划", "",
        f"- 当日业务闭环以任务台账为依据。收录 {len(set(completed))} 项。",
        f"- 工作台记录 {totals['错误']} 个错误回合与 {totals['工具失败']} 个工具失败。优先在运行记录中按工具和失败类型复核。",
        "- 补充压缩、续接和额度事件字段，并用同一日样本验证可复算。",
        "- 给文档交付关联任务编号和日期证据，验收时应能区分当天交付与历史工作树变更。",
    ])
    return "\n".join(lines) + "\n"


class DailySchedule:
    def __init__(self, root: Path, history: Path):
        self.root = root
        self.history = history
        self.path = root / "var" / "daily-schedule.json"
        self.reports = root / "tasks" / "daily" / "service"
        self.lock = Lock()
        self.stop = Event()
        self.running = False

    def _read(self) -> dict:
        try:
            return json.loads(self.path.read_text(encoding="utf-8"))
        except FileNotFoundError:
            return {}

    def _save(self, state: dict) -> None:
        atomic_write(self.path, json.dumps(state, ensure_ascii=False))

    def state(self, include_report: bool) -> dict:
        with self.lock:
            state = self._read()
            now = datetime.now(SHANGHAI)
            due = datetime.combine(now.date(), RUN_AT, SHANGHAI)
            if now >= due and state.get("scheduledDay") == now.date().isoformat():
                due += timedelta(days=1)
            report = self.reports / f"{state.get('reportDay', '')}.md"
            return {
                "enabled": state.get("enabled", False),
                "running": self.running,
                "lastRun": state.get("lastRun"),
                "nextRun": due.isoformat(),
                "status": "运行中" if self.running else state.get("result", "尚未运行"),
                "report": report.read_text(encoding="utf-8") if include_report and report.is_file() else "",
            }

    def enable(self, enabled: bool) -> None:
        with self.lock:
            state = self._read()
            state["enabled"] = enabled
            self._save(state)

    def start(self, *, manual: bool = False) -> bool:
        with self.lock:
            now = datetime.now(SHANGHAI)
            date = now.date().isoformat()
            state = self._read()
            if self.running:
                return False
            due = now.time() >= RUN_AT
            if not manual and (not state.get("enabled") or not due or state.get("scheduledDay") == date):
                return False
            self.running = True
            try:
                Thread(target=self._run, args=(date, due), daemon=True).start()
            except RuntimeError:
                self.running = False
                raise
            return True

    def _run(self, date: str, due: bool) -> None:
        success = False
        try:
            atomic_write(self.reports / f"{date}.md", daily_report(self.root, self.history, date))
            success = True
        except Exception:
            log.exception("Daily workbench report failed")
        finally:
            with self.lock:
                self.running = False
                state = self._read()
                state.update(lastRun=datetime.now(SHANGHAI).isoformat(), result="已完成" if success else "运行失败")
                if success:
                    state["reportDay"] = date
                if due:
                    state["scheduledDay"] = date
                self._save(state)

    def loop(self) -> None:
        while not self.stop.is_set():
            try:
                self.start()
            except Exception:
                log.exception("Daily schedule check failed")
            self.stop.wait(30)
