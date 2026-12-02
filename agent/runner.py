"""浏览器版 Agent：用无头 Claude Code 跑一个完整回合，逐条事件吐给页面。

不读 secrets 里的密钥内容，只把它交给子进程的环境变量。
"""

from __future__ import annotations

import json
import os
import shutil
import signal
import subprocess
import threading
import time
from collections.abc import Iterator
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ENV_FILE = ROOT / "secrets" / "llm.env"
MCP_FILE = ROOT / ".mcp.json"
VAR = ROOT / "var"
# 服务重启后残留的 CLI 子进程：pid 记一份在磁盘上。
# 下次启动时按这份清单清掉，不然它们没人收输出，白烧额度。
RUN_PIDS_DIR = VAR / "agent-runs"

# 权限档位：只保留三档。
# 普通用户只有计划；开发和管理员开发只有管理员能用。
MODES = {
    "plan": {
        "label": "计划",
        "note": "普通用户用：收集任务、查清事实、出计划，只读",
    },
    "dev": {
        "label": "开发",
        "note": "MES 开发档：只走 ops / dev 两个大模块，可改文件、执行命令、写库",
    },
    "admin": {
        "label": "管理员开发",
        "note": "全部权限：当前项目开发、git、技能优化，都可做",
    },
}
ALLOWED_MODES = ("plan",)
ADMIN_MODES = ("dev", "admin")

# 每档权限对应的 CLI 权限模式。
PERMISSION_MODE = {
    "plan": "default",
    "dev": "bypassPermissions",
    "admin": "bypassPermissions",
}
FULL_MODES = ("dev", "admin")

READ_TOOLS = ["Read", "Grep", "Glob", "TodoWrite", "Skill", "Task"]
FULL_TOOLS = [*READ_TOOLS, "Write", "Edit", "NotebookEdit", "Bash"]
# 凭据永远不读进对话：这一条在任何权限档位下都生效，包括开发和管理员开发。
DENY_ALWAYS = ["Read(./secrets/**)", "Read(**/secrets/**)"]
# 计划档是只读的：写文件、执行命令、联网、跑工作流都不给。
# 放进 disallowedTools 是把它们从模型的工具清单里去掉，模型就不会去试了再吃一次拒绝。
PLAN_DENY = ["Bash", "Write", "Edit", "NotebookEdit", "Workflow", "WebFetch", "WebSearch"]
# 计划档能起子代理，但只给只读的两个。
# 实测：allowedTools 里写 Task(x) 不限制类型（dev-implementer 照样起得来）；
# 只有 disallowedTools 里的 Agent(x) 才拦得住 —— 报 "Agent type 'x' has been denied by permission rule"。
# 所以只读保证靠下面这份禁用名单，不靠 allowedTools。
PLAN_DENY_AGENTS = ["Agent(dev-implementer)", "Agent(ops-surveyor)"]
# 一轮对话的轮次上限。CLI 撞到上限会直接结束，不给模型收尾的机会，
# 所以提前到 WRAPUP_TURNS 就往对话里递一句收尾指令：CLI 的输入是 stream-json，
# 跑着的时候还能再喂消息，模型会当场停下手上的活转去收尾。
MAX_TURNS = 60
WRAPUP_TURNS = 50


def _turn_number(name: str, fallback: int) -> int:
    raw = os.environ.get(name, "").strip()
    try:
        value = int(raw)
    except ValueError:
        return fallback
    return value if value > 0 else fallback


def _max_turns() -> int:
    return _turn_number("ORBIT_MAX_TURNS", MAX_TURNS)


def _wrapup_turns() -> int:
    """到第几轮递收尾指令。始终比上限小，留出收尾本身要用的轮次。"""
    return min(_turn_number("ORBIT_WRAPUP_TURNS", WRAPUP_TURNS), _max_turns() - 1)


# 插进对话里的收尾指令。这条消息是在模型跑着的时候递进去的，
# 会打断当前这一轮，让它转去收尾，而不是等撞上限被硬切。
WRAPUP_PROMPT = (
    "【轮次提醒】这一轮对话的轮次预算快用完了，工具调用马上要停。\n"
    "从现在开始不要再查任何数据、不要开新的排查分支、不要重复已经做过的查询。\n"
    "立刻收尾，按这三条做：\n"
    "1. 用已经拿到的事实给出结论（做了什么、结论是什么、口径是什么）；\n"
    "2. 该写的交付物现在就写完落盘，不要留着半成品；\n"
    "3. 剩下的没查完的，直接列成「待确认 / 未完成」清单交给用户，不要自己去查。\n"
    "然后输出最终回复，说清结论和待确认项。"
)

# 撞到上限之后兜底用的一句。CLI 撞上限不会退出，还能再收一条消息，
# 新一段 query 的轮次预算是重新算的，所以还来得及让它把结论说完。
WRAPUP_FALLBACK = "不要再调用任何工具了。直接用你已经拿到的信息给出结论，并列出待确认项。"
# 同时最多跑几段对话。用信号量而不是一把锁：不同对话可以各跑各的，
# 同一时刻最多 MAX_CONCURRENT_TURNS 段，超出的等前面腾出位置。
MAX_CONCURRENT_TURNS = 3
_run_slots = threading.BoundedSemaphore(MAX_CONCURRENT_TURNS)
# 上一回合刚被用户停掉时，位置要等一会儿才释放。这里等一小段时间再报错，
# 免得用户停完立刻发消息就撞上「同时最多跑 3 段对话」。
LOCK_WAIT_SECONDS = 10
# 正在跑的子进程，按 trace_id 记。停掉一回合靠它杀进程。
_active: dict[str, subprocess.Popen] = {}
_active_guard = threading.Lock()
# 已经叫停、但进程还没起来的回合。进程一注册就被杀掉。
# 存时间戳，好把过期的清掉，不让这个集合一直涨。
_cancelled: dict[str, float] = {}


class AgentError(RuntimeError):
    """给页面看的错误。"""


def _load_config() -> dict[str, str]:
    if not ENV_FILE.is_file():
        return {}
    values: dict[str, str] = {}
    for line in ENV_FILE.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, raw = line.split("=", 1)
        values[key.strip()] = raw.strip().strip("'\"")
    return values


def _cli_path() -> str | None:
    for name in ("claude.cmd", "claude.exe", "claude"):
        found = shutil.which(name)
        if found:
            return found
    fallback = Path("E:/soft/npm-global/claude.cmd")
    return str(fallback) if fallback.is_file() else None


def _mcp_servers() -> list[str]:
    try:
        data = json.loads(MCP_FILE.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return []
    return sorted((data.get("mcpServers") or {}).keys())


def server_names() -> list[str]:
    return _mcp_servers()


def _scoped_mcp_config(sources: list[str] | None) -> Path | None:
    """只把本次要查的库写进临时配置；八套全开时沿用项目 .mcp.json。"""
    if not sources:
        return None
    all_servers = _mcp_servers()
    chosen = [name for name in all_servers if name in set(sources)]
    if not chosen:
        raise AgentError("没有可用的库")
    if len(chosen) == len(all_servers):
        return None
    try:
        data = json.loads(MCP_FILE.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        raise AgentError("读不到 .mcp.json") from error
    servers = data.get("mcpServers") or {}
    scoped = {name: servers[name] for name in chosen if name in servers}
    if not scoped:
        raise AgentError("没有可用的库")
    VAR.mkdir(parents=True, exist_ok=True)
    path = VAR / f"mcp-{'-'.join(scoped)}.json"
    path.write_text(json.dumps({"mcpServers": scoped}, ensure_ascii=False, indent=2), encoding="utf-8")
    return path


def model_names(config: dict[str, str] | None = None) -> list[str]:
    """可选模型。LLM_MODELS 用逗号分开，默认模型始终排在第一个。"""
    config = _load_config() if config is None else config
    names: list[str] = []
    for name in [config.get("LLM_MODEL", ""), *config.get("LLM_MODELS", "").split(",")]:
        cleaned = name.strip()
        if cleaned and cleaned not in names:
            names.append(cleaned)
    return names


def describe(admin: bool = False) -> dict:
    config = _load_config()
    ready = bool(config.get("LLM_BASE_URL") and config.get("LLM_API_KEY") and config.get("LLM_MODEL"))
    names = model_names(config) if ready else []
    allowed = ADMIN_MODES if admin else ALLOWED_MODES
    return {
        "ready": ready and _cli_path() is not None,
        "model": names[0] if names else "",
        "models": names,
        "cli": _cli_path() or "",
        "modes": [{"id": key, **value} for key, value in MODES.items() if key in allowed],
        "servers": _mcp_servers(),
    }


def _allowed_tools(mode: str, sources: list[str] | None = None) -> list[str]:
    full = mode in FULL_MODES
    base = FULL_TOOLS if full else READ_TOOLS
    tools = list(base)
    for server in sources or _mcp_servers():
        tools.append(f"mcp__{server}__query")
        if not full:
            for extra in ("procedure", "list_tables", "describe_table"):
                tools.append(f"mcp__{server}__{extra}")
        else:
            tools.append(f"mcp__{server}__execute")
    return tools


def _build_env(model: str = "") -> dict[str, str]:
    config = _load_config()
    base, key, default_model = config.get("LLM_BASE_URL", ""), config.get("LLM_API_KEY", ""), config.get("LLM_MODEL", "")
    if not base or not key or not default_model:
        raise AgentError("还没接入大模型")
    chosen = model if model in model_names(config) else default_model
    env = dict(os.environ)
    # CLI 只认自家模型名，传 MiniMax 的名字每次都会打 unrecognized_model 警告。
    # 这是提示不是错误：名字按原样透传给第三方端点，功能不受影响；
    # 判断失败原因时 _failure_line() 会跳过这类已知提示。
    env.update(
        {
            "ANTHROPIC_BASE_URL": base,
            "ANTHROPIC_AUTH_TOKEN": key,
            "ANTHROPIC_MODEL": chosen,
            "ANTHROPIC_SMALL_FAST_MODEL": config.get("LLM_SMALL_MODEL", chosen),
            # MiniMax 官方 Claude Code 配置：把 sonnet/opus/haiku 三个别名都指到同一个模型，
            # CLI 才不会因为模型名不认识而回退。
            "ANTHROPIC_DEFAULT_SONNET_MODEL": config.get("LLM_SONNET_MODEL", chosen),
            "ANTHROPIC_DEFAULT_OPUS_MODEL": config.get("LLM_OPUS_MODEL", chosen),
            "ANTHROPIC_DEFAULT_HAIKU_MODEL": config.get("LLM_HAIKU_MODEL", chosen),
            "CLAUDE_CODE_AUTO_COMPACT_WINDOW": config.get("LLM_AUTO_COMPACT_WINDOW", "1000000"),
            "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC": "1",
        }
    )
    return env


def _command(mode: str, session_id: str, sources: list[str] | None = None, model: str = "") -> list[str]:
    cli = _cli_path()
    if not cli:
        raise AgentError("找不到 claude 命令")
    args = [
        cli,
        "-p",
        # 输入用 stream-json：这样 stdin 不用一次写死关掉，
        # 跑到一半还能往里递消息（收尾指令就是这么递进去的）。
        "--input-format",
        "stream-json",
        "--output-format",
        "stream-json",
        "--verbose",
        "--include-partial-messages",
        "--max-turns",
        str(_max_turns()),
        "--permission-mode",
        PERMISSION_MODE.get(mode, "default"),
    ]
    config_path = _scoped_mcp_config(sources)
    if config_path is not None:
        args += ["--mcp-config", str(config_path), "--strict-mcp-config"]
    # 每一档都显式给允许和禁用清单。跳过权限也一样：凭据永远读不到。
    args += ["--allowedTools", ",".join(_allowed_tools(mode, sources))]
    denied = DENY_ALWAYS + ([] if mode in FULL_MODES else PLAN_DENY + PLAN_DENY_AGENTS)
    args += ["--disallowedTools", ",".join(denied)]
    if session_id:
        args += ["--resume", session_id]
    if model:
        args += ["--model", model]
    return args


def _user_message(text: str) -> bytes:
    """stream-json 输入格式的一条用户消息。"""
    payload = {
        "type": "user",
        "message": {"role": "user", "content": [{"type": "text", "text": text}]},
    }
    return (json.dumps(payload, ensure_ascii=False) + "\n").encode("utf-8")


def _send(process: subprocess.Popen, text: str) -> bool:
    """往跑着的 CLI 里递一条消息。进程已经没了就返回 False，不抛。"""
    try:
        assert process.stdin is not None
        process.stdin.write(_user_message(text))
        process.stdin.flush()
        return True
    except (OSError, ValueError):
        return False


def _close_stdin(process: subprocess.Popen) -> None:
    try:
        if process.stdin is not None:
            process.stdin.close()
    except (OSError, ValueError):
        pass


def _interrupt(process: subprocess.Popen, request_id: str) -> bool:
    """掐掉正在跑的这一段 query。

    只递一条用户消息不会当场打断——实测模型会把手上的活干完才看消息。
    要真停手得用 stream-json 的 control_request interrupt，CLI 会回一条
    control_response，并给当前这段 query 收一个 error_during_execution 的 result。
    """
    payload = {
        "type": "control_request",
        "request_id": request_id,
        "request": {"subtype": "interrupt"},
    }
    try:
        assert process.stdin is not None
        process.stdin.write((json.dumps(payload, ensure_ascii=False) + "\n").encode("utf-8"))
        process.stdin.flush()
        return True
    except (OSError, ValueError):
        return False


# CLI 自己也会打这两类提示，和这一轮成不成功无关；判断失败原因时跳过它们。
BENIGN_STDERR = (
    "unrecognized_model",
    "not a recognized model",
    "untrusted",
    "Do you trust the files",
)


def _failure_line(stderr: str) -> str:
    """挑一行最像失败原因的输出。全是已知提示时退回最后一行。"""
    lines = [line.strip() for line in str(stderr or "").splitlines() if line.strip()]
    for line in reversed(lines):
        low = line.lower()
        if not any(mark.lower() in low for mark in BENIGN_STDERR):
            return line[:300]
    return lines[-1][:300] if lines else ""


def _terminate(process: subprocess.Popen) -> None:
    """把子进程连同它底下那一串一起收掉。

    Windows 上 claude.cmd 底下还套着 claude.exe 和 node，
    只 terminate 外面的 cmd 会留下真身在跑，所以用 taskkill /T 按树杀。
    """
    if process.poll() is not None:
        return
    try:
        if os.name == "nt":
            subprocess.run(
                ["taskkill", "/F", "/T", "/PID", str(process.pid)],
                capture_output=True,
                timeout=20,
            )
        else:
            process.terminate()
    except (OSError, subprocess.SubprocessError):
        pass


def _track_pid(trace_id: str, pid: int) -> None:
    """把这个回合的子进程 pid 记到磁盘上。

    服务被重启时父进程就没了，pid 清单留着，下次启动好按它清残留。
    """
    try:
        RUN_PIDS_DIR.mkdir(parents=True, exist_ok=True)
        (RUN_PIDS_DIR / f"{pid}.json").write_text(
            json.dumps({"pid": pid, "traceId": trace_id}), encoding="utf-8"
        )
    except OSError:
        pass


def _untrack_pid(pid: int) -> None:
    try:
        (RUN_PIDS_DIR / f"{pid}.json").unlink()
    except OSError:
        pass


def kill_leftovers() -> int:
    """清掉上一次服务留下的 CLI 子进程。

    父进程没了，没人收它们的输出，也没人把这一轮写进留档，
    留着只是白烧额度。返回清掉的数量。
    """
    if not RUN_PIDS_DIR.is_dir():
        return 0
    killed = 0
    for path in RUN_PIDS_DIR.glob("*.json"):
        pid = 0
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
            pid = int(data.get("pid") or 0)
        except (OSError, ValueError, TypeError, json.JSONDecodeError):
            pid = 0
        if pid > 0:
            try:
                if os.name == "nt":
                    subprocess.run(
                        ["taskkill", "/F", "/T", "/PID", str(pid)],
                        capture_output=True,
                        timeout=20,
                    )
                else:
                    os.kill(pid, signal.SIGTERM)
                killed += 1
            except (OSError, subprocess.SubprocessError, ProcessLookupError):
                pass
        try:
            path.unlink()
        except OSError:
            pass
    return killed


def cancel(trace_id: str) -> bool:
    """停掉正在跑的一轮。

    杀掉子进程后，读 stdout 的线程立刻收到 EOF，这一轮正常收尾，
    锁也就释放了 —— 不然用户点了停止，后面每一句都撞「上一个回合还没结束」。

    进程还没起来也要能停：客户端可能在等锁的时候就断了。
    所以先把 trace_id 记进 _cancelled，进程一注册就被杀掉。
    """
    with _active_guard:
        _cancelled[trace_id] = time.monotonic()
        _prune_cancelled()
        process = _active.pop(trace_id, None)
    if process is None:
        return False
    _terminate(process)
    return True


def _prune_cancelled() -> None:
    """清掉五分钟前的叫停记录。调用方已持有 _active_guard。"""
    deadline = time.monotonic() - 300
    for key in [item for item, stamp in _cancelled.items() if stamp < deadline]:
        _cancelled.pop(key, None)


def _tool_result_text(block: dict) -> str:
    content = block.get("content")
    if isinstance(content, str):
        return content
    parts: list[str] = []
    for item in content or []:
        if not isinstance(item, dict):
            continue
        if item.get("type") == "text":
            parts.append(str(item.get("text", "")))
    return "\n".join(parts)


SESSION_GONE = "No conversation found with session ID"


def _session_gone(event: dict) -> bool:
    """判断是不是会话没了：CLI 的会话有有效期，也会被清掉。"""
    blob = f"{event.get('message', '')} {event.get('stderr', '')}"
    return SESSION_GONE.lower() in blob.lower()


def stream(
    prompt: str,
    mode: str = "plan",
    session_id: str = "",
    sources: list[str] | None = None,
    model: str = "",
    trace_id: str = "",
) -> Iterator[dict]:
    """跑一个回合，逐条产出事件。

    trace_id 串起这一回合的所有事件，回合结束后连同 usage、退出码、stderr 一起交出去，
    页面和 jsonl 都能靠它把一次调用复现出来。

    接着上一轮跑时，如果那段会话已经没了（过期、被清、CLI 换版本），
    自动去掉 --resume 重开一轮，不把死会话写进留档。
    """
    if not prompt.strip():
        raise AgentError("请输入问题")
    if mode not in (*ALLOWED_MODES, *ADMIN_MODES):
        raise AgentError("没有这个权限档位")
    if sources is not None:
        known = set(_mcp_servers())
        unknown = [name for name in sources if name not in known]
        if unknown:
            raise AgentError(f"没有这套库：{unknown[0]}")
        sources = [name for name in _mcp_servers() if name in set(sources)] or None
    # 等一小会儿再报错：用户刚点完停止，上一轮正在收尾，位置马上会松。
    if not _run_slots.acquire(timeout=LOCK_WAIT_SECONDS):
        raise AgentError(f"同时最多跑 {MAX_CONCURRENT_TURNS} 段对话，请等一段跑完")
    try:
        pending: list[dict] = []
        produced = False
        for event in _run_once(prompt, mode, session_id, sources, model, trace_id):
            if produced:
                yield event
                continue
            if event["type"] in ("text", "thinking_start", "tool"):
                produced = True
                for item in pending:
                    yield item
                pending = []
                yield event
                continue
            pending.append(event)
            if event["type"] == "error" and session_id and _session_gone(event):
                yield {
                    "type": "notice",
                    "text": "这段对话的上下文已经过期，已自动新开一轮。历史还留在左边。",
                    "traceId": trace_id,
                }
                yield from _run_once(prompt, mode, "", sources, model, trace_id)
                pending = []
                return
        for item in pending:
            yield item
    finally:
        _run_slots.release()


def _run_once(
    prompt: str,
    mode: str,
    session_id: str,
    sources: list[str] | None,
    model: str,
    trace_id: str,
) -> Iterator[dict]:
    """跑一次，不带重试。"""
    process = None
    try:
        chosen = model if model in model_names() else ""
        command = _command(mode, session_id, sources, chosen)
        env = _build_env(chosen)
        process = subprocess.Popen(
            command,
            cwd=str(ROOT),
            env=env,
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            bufsize=0,
        )
        # 登记到活动表，用户点停止时按 trace_id 找得到这个进程。
        with _active_guard:
            _active[trace_id] = process
            # 客户端在进程起来之前就走了：这一轮不用再跑。
            already_cancelled = trace_id in _cancelled
        # pid 记到磁盘上：服务重启后按它清残留。
        if process.pid:
            _track_pid(trace_id, process.pid)
        if already_cancelled:
            _terminate(process)
            yield {"type": "notice", "text": "这一轮已经停掉了。", "traceId": trace_id}
            return
        assert process.stdin and process.stdout
        if not _send(process, prompt):
            yield {"type": "notice", "text": "助手没接住这一轮，进程已经退出了。", "traceId": trace_id}

        saw_delta = False
        answered = False
        block_types: dict[int, str] = {}
        thinking_start = 0.0
        result_payload: dict = {}
        # 轮次计数：turns_done 是前面几段 query 已经用掉的轮次（result 里给的），
        # segment 是当前这段里已经出现的 assistant 条数。CLI 的 num_turns 和
        # assistant 事件数一致（实测），所以用 assistant 条数做实时估计。
        turns_done = 0
        segment = 0
        wrapup_pending = False
        wrapup_sent = False
        fallback_sent = False
        stdin_open = True
        for raw in process.stdout:
            line = raw.decode("utf-8", errors="replace").strip()
            if not line:
                continue
            try:
                event = json.loads(line)
            except json.JSONDecodeError:
                continue
            kind = event.get("type")

            if kind == "system" and event.get("subtype") == "init":
                yield {
                    "type": "meta",
                    "sessionId": event.get("session_id", ""),
                    "model": event.get("model", ""),
                    "traceId": trace_id,
                }
            elif kind == "stream_event":
                inner = event.get("event") or {}
                inner_type = inner.get("type")
                index = inner.get("index", 0)
                if inner_type == "content_block_start":
                    saw_delta = False
                    block = inner.get("content_block") or {}
                    block_types[index] = block.get("type", "")
                    if block.get("type") == "thinking":
                        thinking_start = time.monotonic()
                        yield {"type": "thinking_start"}
                elif inner_type == "content_block_stop":
                    if block_types.get(index) == "thinking":
                        yield {"type": "thinking_done", "ms": int((time.monotonic() - thinking_start) * 1000)}
                delta = inner.get("delta") or {}
                if delta.get("type") == "thinking_delta" and delta.get("thinking"):
                    yield {"type": "thinking_delta", "text": delta["thinking"]}
                elif delta.get("type") == "text_delta" and delta.get("text"):
                    saw_delta = True
                    answered = True
                    yield {"type": "text", "text": delta["text"]}
            elif kind == "assistant":
                for block in (event.get("message") or {}).get("content") or []:
                    if block.get("type") == "text" and block.get("text") and not saw_delta:
                        answered = True
                        yield {"type": "text", "text": block["text"]}
                    elif block.get("type") == "tool_use":
                        yield {
                            "type": "tool",
                            "id": block.get("id", ""),
                            "name": block.get("name", ""),
                            "input": block.get("input") or {},
                        }
                segment += 1
                if not wrapup_pending and not wrapup_sent and turns_done + segment >= _wrapup_turns():
                    wrapup_pending = _interrupt(process, f"wrapup-{trace_id}")
                    if wrapup_pending:
                        yield {
                            "type": "notice",
                            "text": f"已经跑了 {turns_done + segment} 轮，到收尾线了：先掐掉手上的活，再让助手用现有结果给结论。",
                            "traceId": trace_id,
                        }
            elif kind == "user":
                for block in (event.get("message") or {}).get("content") or []:
                    if block.get("type") == "tool_result":
                        yield {
                            "type": "tool_result",
                            "id": block.get("tool_use_id", ""),
                            "isError": bool(block.get("is_error")),
                            "text": _tool_result_text(block)[:20000],
                        }
            elif kind == "result":
                # 打断之后 CLI 会另起一段 query，每段各给一次 result，
                # 所以轮次、时长、花销都要累加，不能只留最后一段。
                segment_turns = event.get("num_turns") or segment
                turns_done += segment_turns
                segment = 0
                usage = event.get("usage") or {}
                merged_usage = dict(result_payload.get("usage") or {})
                for key, value in usage.items():
                    if isinstance(value, (int, float)) and isinstance(merged_usage.get(key, 0), (int, float)):
                        merged_usage[key] = merged_usage.get(key, 0) + value
                    else:
                        merged_usage[key] = value
                # 我们主动掐断的那一段：result 会标 is_error，但那不是失败，
                # 接下来要用同一个进程继续喂收尾指令，别把它记成出错、也别关 stdin。
                interrupted_by_us = wrapup_pending and not wrapup_sent
                result_payload = {
                    "sessionId": event.get("session_id", "") or session_id,
                    "turns": turns_done,
                    "durationMs": int(result_payload.get("durationMs", 0)) + int(event.get("duration_ms", 0) or 0),
                    "costUsd": float(result_payload.get("costUsd", 0)) + float(event.get("total_cost_usd", 0) or 0),
                    "usage": merged_usage,
                    "isError": bool(event.get("is_error")) and not interrupted_by_us,
                    "subtype": event.get("subtype", ""),
                }
                if not interrupted_by_us and not answered and isinstance(event.get("result"), str) and event["result"].strip():
                    answered = True
                    yield {"type": "text", "text": event["result"].strip()}
                if interrupted_by_us:
                    # 打断已经落地，这时递收尾指令才会被当成新的一段 query 处理。
                    wrapup_sent = _send(process, WRAPUP_PROMPT)
                    answered = False
                    if not wrapup_sent:
                        break
                    yield {
                        "type": "notice",
                        "text": "已让助手停手收尾，用现有结果给结论。",
                        "traceId": trace_id,
                    }
                    continue
                if event.get("subtype") == "error_max_turns" and not fallback_sent:
                    # 撞到硬上限：CLI 进程还活着，新一段 query 的轮次预算是重算的，
                    # 再喂一句让它把结论说完，别把死数字丢给用户。
                    fallback_sent = True
                    if _send(process, WRAPUP_FALLBACK):
                        yield {
                            "type": "notice",
                            "text": f"到 {_max_turns()} 轮上限了，已让助手用现有结果直接给结论。",
                            "traceId": trace_id,
                        }
                        continue
                if stdin_open:
                    _close_stdin(process)
                    stdin_open = False
        # 收尾：stdin 还开着就先关掉（正常路径在拿到 result 时已经关了），
        # 再等进程退出，把退出码和 stderr 留住。失败时才知道是模型报错还是进程没起来。
        if stdin_open:
            _close_stdin(process)
            stdin_open = False
        try:
            process.wait(timeout=30)
        except subprocess.TimeoutExpired:
            process.terminate()
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait(timeout=5)
        err = (process.stderr.read() or b"").decode("utf-8", errors="replace").strip()
        exit_code = process.returncode
        # 用户点停止和 CLI 自己报错都会留下非零退出码，留档里要能分开。
        cancelled = trace_id in _cancelled
        yield {
            "type": "done",
            "traceId": trace_id,
            "sessionId": result_payload.get("sessionId", ""),
            "turns": result_payload.get("turns", 0),
            "durationMs": result_payload.get("durationMs", 0),
            "costUsd": result_payload.get("costUsd", 0),
            "usage": result_payload.get("usage") or {},
            "isError": bool(result_payload.get("isError")) or bool(exit_code),
            "subtype": result_payload.get("subtype", ""),
            "exitCode": exit_code,
            "cancelled": cancelled,
            # 完整 stderr 留档：3000 行以内都留着，排查退出码才有现场。
            "stderr": err[-20000:],
        }
        # 被用户停掉的回合不当成失败，也不弹错误；失败原因另挑一行有用的。
        if exit_code and err and not cancelled:
            yield {
                "type": "error",
                "message": _failure_line(err),
                "traceId": trace_id,
                "exitCode": exit_code,
                "stderr": err[-20000:],
            }
    except FileNotFoundError as exc:
        raise AgentError("找不到 claude 命令") from exc
    finally:
        # 这一轮结束（或被取消），把进程从活动表里摘掉。
        with _active_guard:
            if _active.get(trace_id) is process:
                _active.pop(trace_id, None)
            _cancelled.pop(trace_id, None)
        if process and process.pid:
            _untrack_pid(process.pid)
        if process and process.poll() is None:
            _terminate(process)
