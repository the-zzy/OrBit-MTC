"""浏览器版 Agent：运行无头 CLI，将回合事件交给工作台。

不读 secrets 里的密钥内容，只把它交给子进程的环境变量。
"""

from __future__ import annotations

import json
import locale
import os
import shutil
import signal
import subprocess
import tempfile
import threading
import time
from collections.abc import Callable, Iterator
from pathlib import Path

from agent import codex_rpc

ROOT = Path(__file__).resolve().parents[1]
ENV_FILE = ROOT / "secrets" / "llm.env"
MCP_FILE = ROOT / ".mcp.json"
VAR = ROOT / "var"
# 服务重启后残留的 CLI 子进程：pid 记一份在磁盘上。
# 下次启动时按这份清单清掉，不然它们没人收输出，白烧额度。
RUN_PIDS_DIR = VAR / "agent-runs"
CODEX_MODELS = {
    "GPT-6.2 Sol": "gpt-6.2-sol",
    "GPT-6.1 Terra": "gpt-6.1-terra",
    "GPT-6.1 Sol": "gpt-6.1-sol",
    "GPT-6 Sol": "gpt-6-sol",
    "GPT-6 Luna": "gpt-6-luna",
    "GPT-5.6 Luna": "gpt-5.6-luna",
}
RETIRED_MODEL = "minimax-m4"
MINIMAX_EFFORT_MODELS = {"MiniMax-M3.1-Flash"}


def reasoning_efforts(model: str) -> tuple[str, ...]:
    if model in MINIMAX_EFFORT_MODELS:
        return ("low", "medium", "high", "xhigh", "max")
    if model in CODEX_MODELS:
        return ("low", "medium", "high")
    return ()

# 权限档位：只保留三档。
# 普通用户只有计划；开发和管理员开发只有管理员能用。
MODES = {
    "plan": {
        "label": "自动 · 计划",
        "note": "自动处理可用的只读操作，查清事实并生成计划。",
    },
    "dev": {
        "label": "完全权限",
        "note": "自动批准开发工具。按项目规则修改文件、验证交付物和执行数据库操作。",
    },
    "admin": {
        "label": "自动",
        "note": "自动处理允许的操作，数据库工具只读。",
    },
}
ALLOWED_MODES = ("plan",)
ADMIN_MODES = ("admin", "dev")

# 每档权限对应的 CLI 权限模式。
PERMISSION_MODE = {
    "plan": "plan",
    "dev": "bypassPermissions",
    "admin": "auto",
}

READ_TOOLS = ["Read", "Grep", "Glob", "TodoWrite", "Skill", "Task"]
FULL_TOOLS = [*READ_TOOLS, "Write", "Edit", "NotebookEdit"]
ADMIN_FILE_TOOLS = ["Read", "Grep", "Glob", "Write", "Edit", "NotebookEdit"]
SHELL_TOOLS = [
    f"mcp__orbit-shell__{tool}" for tool in ("bash", "powershell", "python", "git", "python_syntax")
]
SHELL_PYTHON = ROOT / ".venv/Scripts/python.exe"
SHELL_SERVER = ROOT / "agent/shell_mcp.py"
DB_SERVER = ROOT / "db/mcp_server.py"
# 凭据永远不读进对话：这一条在任何权限档位下都生效，包括开发和管理员开发。
DENY_ALWAYS = ["Read(./secrets/**)", "Read(**/secrets/**)", "Bash", "PowerShell"]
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


def _codex_path() -> str | None:
    cli = shutil.which("codex")
    if cli or os.name != "nt":
        return cli
    local_data = os.environ.get("LOCALAPPDATA")
    if not local_data:
        return None
    installed = Path(local_data) / "OpenAI" / "Codex" / "bin"
    candidates = installed.glob("*/codex.exe")
    latest = max(candidates, key=lambda path: path.stat().st_mtime, default=None)
    return str(latest) if latest else None


def _mcp_servers() -> list[str]:
    try:
        data = json.loads(MCP_FILE.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return []
    return sorted((data.get("mcpServers") or {}).keys())


def server_names() -> list[str]:
    return _mcp_servers()


def _database_mcp_servers(sources: list[str] | None, *, read_only: bool) -> dict:
    return {
        name: {
            "command": str(SHELL_PYTHON),
            "args": ["-I", "-X", "utf8", str(DB_SERVER), "--source", name]
            + (["--read-only"] if read_only or name.endswith("-prod") else []),
        }
        for name in _mcp_servers() if sources is None or name in sources
    }


def _query_mcp_servers(sources: list[str] | None) -> dict:
    return _database_mcp_servers(sources, read_only=True)


def _scoped_mcp_config(sources: list[str] | None, *, read_only: bool = False) -> Path:
    """只加载选定的数据源和工作台命令工具。"""
    scoped = _database_mcp_servers(sources, read_only=read_only)
    if not scoped:
        raise AgentError("没有可用的库")
    VAR.mkdir(parents=True, exist_ok=True)
    suffix = "-read-only" if read_only else ""
    path = VAR / f"mcp-{'-'.join(scoped)}{suffix}.json"
    scoped["orbit-shell"] = {
        "type": "stdio",
        "command": str(SHELL_PYTHON),
        "args": ["-I", "-X", "utf8", str(SHELL_SERVER)],
    }
    payload = json.dumps({"mcpServers": scoped}, ensure_ascii=False, indent=2)
    with tempfile.NamedTemporaryFile(mode="w", dir=VAR, encoding="utf-8", delete=False) as temp:
        temp.write(payload)
    Path(temp.name).replace(path)
    return path


def model_names(config: dict[str, str] | None = None) -> list[str]:
    """可选模型。LLM_MODELS 用逗号分开，默认模型始终排在第一个。"""
    config = _load_config() if config is None else config
    names: list[str] = []
    for name in [config.get("LLM_MODEL", ""), *config.get("LLM_MODELS", "").split(",")]:
        cleaned = name.strip()
        if cleaned.casefold() == RETIRED_MODEL:
            continue
        if cleaned and cleaned != "Codex" and cleaned not in CODEX_MODELS and cleaned not in names:
            names.append(cleaned)
    return names


def describe(admin: bool = False) -> dict:
    config = _load_config()
    ready = bool(config.get("LLM_BASE_URL") and config.get("LLM_API_KEY") and config.get("LLM_MODEL"))
    cli = _cli_path()
    names = model_names(config) if ready and cli else []
    if _codex_path():
        names.extend(CODEX_MODELS)
    allowed = ADMIN_MODES if admin else ALLOWED_MODES
    return {
        "ready": bool(names),
        "model": names[0] if names else "",
        "models": names,
        "reasoningEfforts": {name: reasoning_efforts(name) for name in names if reasoning_efforts(name)},
        "defaultReasoningEfforts": {},
        "cli": cli or "",
        "modes": [{"id": key, **value} for key, value in MODES.items() if key in allowed],
        "servers": _mcp_servers(),
    }


def _allowed_tools(mode: str, sources: list[str] | None = None) -> list[str]:
    full = mode == "dev"
    if mode == "admin":
        tools = ADMIN_FILE_TOOLS.copy()
    else:
        base = FULL_TOOLS if full else READ_TOOLS
        tools = [*base, *SHELL_TOOLS]
    for server in sources or _mcp_servers():
        tools.append(f"mcp__{server}__query")
        for extra in ("procedure", "list_tables", "describe_table"):
            tools.append(f"mcp__{server}__{extra}")
        if full and not server.endswith("-prod"):
            tools.append(f"mcp__{server}__execute")
    return tools


def _build_env(model: str = "") -> dict[str, str]:
    config = _load_config()
    base, key = config.get("LLM_BASE_URL", ""), config.get("LLM_API_KEY", "")
    names = model_names(config)
    if model.strip().casefold() == RETIRED_MODEL:
        raise AgentError("没有这个模型")
    if not base or not key or not names:
        raise AgentError("还没接入大模型")
    chosen = model if model in names else names[0]

    def configured_alias(key: str) -> str:
        alias = config.get(key, chosen)
        return chosen if alias.strip().casefold() == RETIRED_MODEL else alias

    env = dict(os.environ)
    # CLI 只认自家模型名，传 MiniMax 的名字每次都会打 unrecognized_model 警告。
    # 这是提示不是错误：名字按原样透传给第三方端点，功能不受影响；
    # 判断失败原因时 _failure_line() 会跳过这类已知提示。
    env.update(
        {
            "ANTHROPIC_BASE_URL": base,
            "ANTHROPIC_AUTH_TOKEN": key,
            "ANTHROPIC_MODEL": chosen,
            "ANTHROPIC_SMALL_FAST_MODEL": configured_alias("LLM_SMALL_MODEL"),
            # MiniMax 官方 Claude Code 配置：把 sonnet/opus/haiku 三个别名都指到同一个模型，
            # CLI 才不会因为模型名不认识而回退。
            "ANTHROPIC_DEFAULT_SONNET_MODEL": configured_alias("LLM_SONNET_MODEL"),
            "ANTHROPIC_DEFAULT_OPUS_MODEL": configured_alias("LLM_OPUS_MODEL"),
            "ANTHROPIC_DEFAULT_HAIKU_MODEL": configured_alias("LLM_HAIKU_MODEL"),
            "CLAUDE_CODE_AUTO_COMPACT_WINDOW": config.get("LLM_AUTO_COMPACT_WINDOW", "1000000"),
            "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC": "1",
        }
    )
    return env


def _deployment_config(deployment: tuple[int, str]) -> dict:
    port, token = deployment
    return {"command": str(SHELL_PYTHON), "args": [
        "-I", "-X", "utf8", str(ROOT / "agent/deployment_mcp.py"), str(port), token,
    ]}


def _command(mode: str, session_id: str, sources: list[str] | None = None, model: str = "",
             deployment: tuple[int, str] | None = None) -> list[str]:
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
        "--permission-prompts", "none",
    ]
    # --tools 控制可见的内置工具，--allowedTools 只是授权规则。
    scoped = None
    if deployment and mode in ("dev", "admin"):
        scoped = _database_mcp_servers(sources, read_only=mode == "admin")
        scoped["orbit-deployment"] = _deployment_config(deployment)
        if mode == "dev":
            scoped["orbit-shell"] = {
                "command": str(SHELL_PYTHON), "args": ["-I", "-X", "utf8", str(SHELL_SERVER)],
            }
    if mode == "admin":
        args += [
            "--restricted", "--bare", "--strict-mcp-config",
            "--mcp-config", json.dumps({"mcpServers": scoped or _query_mcp_servers(sources)}),
            "--settings", '{"disableAllHooks":true}',
        ]
        builtin_tools = ADMIN_FILE_TOOLS
    else:
        config = json.dumps({"mcpServers": scoped}) if scoped else str(_scoped_mcp_config(sources, read_only=mode == "plan"))
        args += ["--mcp-config", config, "--strict-mcp-config"]
        builtin_tools = FULL_TOOLS if mode == "dev" else READ_TOOLS
    args += ["--tools", ",".join(builtin_tools)]
    tools = _allowed_tools(mode, sources)
    if scoped:
        tools.extend(("mcp__orbit-deployment__submit_sql_review", "mcp__orbit-deployment__get_sql_review_result"))
    args += ["--allowedTools", ",".join(tools)]
    denied = DENY_ALWAYS.copy()
    if mode == "plan":
        denied += PLAN_DENY + PLAN_DENY_AGENTS
    if mode == "admin":
        denied += ["Agent", "Task", "Skill", "Workflow", "WebFetch", "WebSearch"]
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
    """挑一行实际报错，跳过已知的非致命提示。"""
    lines = [line.strip() for line in str(stderr or "").splitlines() if line.strip()]
    for line in reversed(lines):
        low = line.lower()
        if not any(mark.lower() in low for mark in BENIGN_STDERR):
            return line[:300]
    return ""


def _claude_failure(result: dict, api_error: str, stderr: str, exit_code: int | None) -> str:
    errors = result.get("errors")
    if isinstance(errors, list):
        for error in errors:
            if isinstance(error, str) and (message := _failure_line(error)):
                return message
    response = result.get("result")
    if isinstance(response, str) and response.lstrip().startswith("API Error:"):
        api_error = response
    return (
        _failure_line(api_error)
        or _failure_line(stderr)
        or (f"Claude 退出（{exit_code}）" if exit_code else f"Claude 回合失败（{result.get('subtype') or '未知原因'}）")
    )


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
    *,
    resume_fallback: Callable[[], str] | None = None,
    images: tuple[str, ...] = (),
    reasoning_effort: str = "",
    conversation_id: str = "",
    conversation_source: str = "",
    deployment: tuple[int, str] | None = None,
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
    if model.strip().casefold() == RETIRED_MODEL:
        raise AgentError("没有这个模型")
    if reasoning_effort and reasoning_effort not in reasoning_efforts(model):
        raise AgentError("此模型不支持所选思考强度")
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
        if deployment:
            prompt += ("\n\n用户要求审查 SQL 时，用 orbit-deployment 的 submit_sql_review 传本地文件路径、预期结果和修复的存储过程。"
                       "仅在用户明确要求上线时提交 deploy=true 和验证证据。"
                       "返回中没有 review 时，用同一个 id 调用 get_sql_review_result，拿到审查结论后向用户转述。")
        if model in CODEX_MODELS:
            yield from _run_codex(
                prompt, trace_id, images, model, reasoning_effort, mode, session_id, sources,
                conversation_id=conversation_id, conversation_source=conversation_source, deployment=deployment,
            )
            return
        options = {"reasoning_effort": reasoning_effort} if reasoning_effort else {}
        if deployment:
            options["deployment"] = deployment
        pending: list[dict] = []
        produced = False
        for event in _run_once(prompt, mode, session_id, sources, model, trace_id, **options):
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
                fresh_prompt = resume_fallback() if resume_fallback else prompt
                yield from _run_once(fresh_prompt, mode, "", sources, model, trace_id, **options)
                pending = []
                return
        for item in pending:
            yield item
    finally:
        _run_slots.release()


def _codex_environment(isolated: bool) -> dict[str, str]:
    env = {**os.environ, "PYTHONUTF8": "1", "PYTHONIOENCODING": "utf-8"}
    if not env.get("CODEX_HOME"):
        env["CODEX_HOME"] = str(Path.home() / ".codex")
    if os.name == "nt" and not isolated:
        git = shutil.which("git.exe")
        if git:
            git_bin = Path(git).parent.parent / "bin"
            if (git_bin / "bash.exe").is_file():
                env["PATH"] = os.pathsep.join((str(git_bin), env.get("PATH", "")))
        env.setdefault("LANG", "C.UTF-8")
    return env


def _decode_codex_stderr(data: bytes) -> str:
    try:
        return data.decode("utf-8-sig")
    except UnicodeDecodeError:
        return data.decode(locale.getencoding(), errors="replace")


def _run_codex(
    prompt: str, trace_id: str, images: tuple[str, ...], model: str, reasoning_effort: str,
    mode: str, session_id: str = "", sources: list[str] | None = None, *,
    conversation_id: str = "", conversation_source: str = "",
    deployment: tuple[int, str] | None = None,
) -> Iterator[dict]:
    cli = _codex_path()
    if not cli:
        raise AgentError("找不到 codex 命令")
    isolated = mode in ("plan", "admin")
    sandbox = "read-only" if isolated else "danger-full-access"
    command = [
        cli, "-a", "on-request" if isolated else "never", "exec", "--json", "--ignore-user-config",
        "--sandbox", sandbox, "--color", "never", "--model", CODEX_MODELS[model],
        "-c", 'model_reasoning_summary="auto"',
        "--disable", "shell_tool", "--disable", "unified_exec",
    ]
    mcp_servers = _database_mcp_servers(sources, read_only=isolated)
    if deployment and mode in ("dev", "admin"):
        mcp_servers["orbit-deployment"] = _deployment_config(deployment)
    if conversation_id:
        mcp_servers["orbit-screenshots"] = {
            "command": str(SHELL_PYTHON),
            "args": [
                "-I", "-X", "utf8", str(ROOT / "agent/screenshot_mcp.py"),
                conversation_id, mode, conversation_source,
            ],
        }
        prompt += (
            "\n\n【历史截图工具】用户要求搜索截图时，用 orbit-screenshots 的 search_screenshots "
            "按标签名或关键词查本对话的历史附件，再用 open_screenshot 查看相关图片。"
            "用户纠正关键词时继续上一轮的搜索。"
        )
    if mode != "admin":
        mcp_servers["orbit-shell"] = {
            "command": str(SHELL_PYTHON), "args": ["-I", "-X", "utf8", str(SHELL_SERVER)],
        }
    for config in mcp_servers.values():
        config["default_tools_approval_mode"] = "approve"
    native_plan = mode == "plan"
    if native_plan:
        # Replace the user MCP table before enabling only the workbench servers.
        command = [
            cli, "app-server", "--listen", "stdio://",
            "-c", "mcp_servers={}", "-c", 'sandbox_mode="read-only"',
            "-c", "mcp_servers.node_repl.enabled=false",
            "-c", 'approval_policy="on-request"', "-c", 'approvals_reviewer="auto_review"',
            "-c", 'model_reasoning_summary="auto"', "-c", 'web_search="disabled"',
            "--disable", "hooks", "--disable", "shell_tool", "--disable", "unified_exec",
            "--disable", "apps", "--disable", "plugins", "--disable", "js_repl",
        ]
        for config in mcp_servers.values():
            config["cwd"] = str(ROOT)
    if isolated and not native_plan:
        command.extend(("-c", 'approvals_reviewer="auto_review"'))
    for name, config in mcp_servers.items():
        for key, value in config.items():
            command.extend(("-c", f"mcp_servers.{name}.{key}={json.dumps(value, ensure_ascii=False)}"))
    if isolated and not native_plan:
        command.extend((
            "--skip-git-repo-check", "--ignore-rules",
            "--disable", "hooks", "-c", 'web_search="disabled"',
        ))
    if not native_plan:
        if reasoning_effort:
            command.extend(("-c", f'model_reasoning_effort="{reasoning_effort}"'))
        if session_id and mode != "admin":
            command.extend(("resume", session_id))
        for image in images:
            command.extend(("--image", str(ROOT / image)))
        command.append("-")
    started = time.monotonic()
    process = None
    workdir = None
    failure = ""
    turn_failed = False
    try:
        workdir = tempfile.TemporaryDirectory(prefix="orbit-agent-", ignore_cleanup_errors=True) if isolated else None
        with tempfile.TemporaryFile() as stderr_file:
            process = subprocess.Popen(
                command, cwd=workdir.name if workdir else ROOT, stdin=subprocess.PIPE,
                stdout=subprocess.PIPE, stderr=stderr_file, env=_codex_environment(isolated),
            )
            with _active_guard:
                _active[trace_id] = process
                already_cancelled = trace_id in _cancelled
            _track_pid(trace_id, process.pid)
            if already_cancelled:
                _terminate(process)
            assert process.stdin and process.stdout
            if not native_plan:
                try:
                    with process.stdin:
                        process.stdin.write(prompt.encode("utf-8"))
                except (BrokenPipeError, OSError):
                    pass

            yield {"type": "meta", "model": model, "traceId": trace_id}
            with process.stdout:
                events = codex_rpc.plan_events(
                    process, prompt, CODEX_MODELS[model], reasoning_effort, session_id,
                    tuple(ROOT / image for image in images), set(mcp_servers),
                ) if native_plan else process.stdout
                for raw in events:
                    try:
                        event = raw if native_plan else json.loads(raw)
                    except (ValueError, UnicodeError):
                        continue
                    kind = event.get("type")
                    item = event.get("item") or {}
                    if item.get("type") == "command_execution":
                        if kind == "item.started":
                            yield {
                                "type": "tool", "id": item.get("id", ""), "name": "Bash",
                                "input": {"command": item.get("command", "")},
                            }
                        elif kind == "item.completed":
                            yield {
                                "type": "tool_result", "id": item.get("id", ""),
                                "text": str(item.get("aggregated_output") or "")[:20000],
                                "isError": item.get("status") == "failed" or bool(item.get("exit_code")),
                            }
                    elif item.get("type") == "mcp_tool_call":
                        if kind == "item.started":
                            yield {
                                "type": "tool", "id": item.get("id", ""),
                                "name": f"mcp__{item.get('server', '')}__{item.get('tool', '')}",
                                "input": item.get("arguments") or {},
                            }
                        elif kind == "item.completed":
                            yield {
                                "type": "tool_result", "id": item.get("id", ""),
                                "text": json.dumps(item.get("error") or item.get("result"), ensure_ascii=False)[:20000],
                                "isError": item.get("status") == "failed" or bool(item.get("error")),
                            }
                    elif kind == "thread.started" and event.get("thread_id"):
                        yield {"type": "meta", "sessionId": event["thread_id"], "model": model, "traceId": trace_id}
                    elif kind == "item.completed":
                        if item.get("type") == "agent_message" and item.get("text"):
                            yield {"type": "text", "text": item["text"], "traceId": trace_id}
                        elif item.get("type") == "reasoning":
                            summary = item.get("text")
                            if isinstance(summary, str) and summary.strip():
                                yield {"type": "thinking_start", "traceId": trace_id}
                                yield {"type": "thinking_delta", "text": summary, "traceId": trace_id}
                                yield {"type": "thinking_done", "traceId": trace_id}
                    elif kind == "turn.failed":
                        turn_failed = True
                        failure = str(event.get("error", {}).get("message") or failure)
                    elif kind == "error":
                        failure = str(event.get("message") or failure)

            exit_code = process.wait()
            with _active_guard:
                cancelled = trace_id in _cancelled
            stderr_file.seek(0, os.SEEK_END)
            stderr_file.seek(max(0, stderr_file.tell() - 20000))
            stderr = _decode_codex_stderr(stderr_file.read()).strip()
            yield {
                "type": "done", "traceId": trace_id, "exitCode": exit_code, "cancelled": cancelled,
                "durationMs": int((time.monotonic() - started) * 1000),
                "isError": bool(exit_code or turn_failed) and not cancelled,
                "stderr": stderr,
            }
            if (exit_code or turn_failed) and not cancelled:
                message = failure or _failure_line(stderr) or f"Codex 退出（{exit_code}）"
                yield {"type": "error", "message": message, "traceId": trace_id, "exitCode": exit_code}
    except OSError as exc:
        raise AgentError(f"无法启动或读取 Codex：{exc}") from exc
    finally:
        with _active_guard:
            if _active.get(trace_id) is process:
                _active.pop(trace_id, None)
            _cancelled.pop(trace_id, None)
        if process is not None:
            if process.poll() is None:
                _terminate(process)
            _untrack_pid(process.pid)
        if workdir is not None:
            workdir.cleanup()


def _run_once(
    prompt: str,
    mode: str,
    session_id: str,
    sources: list[str] | None,
    model: str,
    trace_id: str,
    *,
    reasoning_effort: str = "",
    deployment: tuple[int, str] | None = None,
) -> Iterator[dict]:
    """跑一次，不带重试。"""
    process = None
    stderr_file = tempfile.TemporaryFile()
    try:
        chosen = model if model in model_names() else ""
        command = (_command(mode, session_id, sources, chosen, deployment) if deployment
                   else _command(mode, session_id, sources, chosen))
        if reasoning_effort:
            command.extend(("--effort", reasoning_effort))
        env = _build_env(chosen)
        process = subprocess.Popen(
            command,
            cwd=str(ROOT),
            env=env,
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=stderr_file,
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
        last_result: dict = {}
        api_error = ""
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
                    if block.get("type") == "text" and str(block.get("text") or "").lstrip().startswith("API Error:"):
                        api_error = block["text"]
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
                last_result = event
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
                    api_error = ""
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
                        api_error = ""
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
        stderr_file.seek(0, os.SEEK_END)
        stderr_file.seek(max(0, stderr_file.tell() - 20000))
        err = stderr_file.read().decode("utf-8", errors="replace").strip()
        exit_code = process.returncode
        # 用户点停止和 CLI 自己报错都会留下非零退出码，留档里要能分开。
        cancelled = trace_id in _cancelled
        failed = bool(result_payload.get("isError") or exit_code) and not cancelled
        yield {
            "type": "done",
            "traceId": trace_id,
            "sessionId": result_payload.get("sessionId", ""),
            "turns": result_payload.get("turns", 0),
            "durationMs": result_payload.get("durationMs", 0),
            "costUsd": result_payload.get("costUsd", 0),
            "usage": result_payload.get("usage") or {},
            "isError": failed,
            "subtype": result_payload.get("subtype", ""),
            "exitCode": exit_code,
            "cancelled": cancelled,
            "stderr": err,
        }
        # 被用户停掉的回合不当成失败，也不弹错误；失败原因另挑一行有用的。
        if failed:
            yield {
                "type": "error",
                "message": _claude_failure(last_result, api_error, err, exit_code),
                "traceId": trace_id,
                "exitCode": exit_code,
                "stderr": err,
            }
    except FileNotFoundError as exc:
        raise AgentError("找不到 claude 命令") from exc
    finally:
        stderr_file.close()
        # 这一轮结束（或被取消），把进程从活动表里摘掉。
        with _active_guard:
            if _active.get(trace_id) is process:
                _active.pop(trace_id, None)
            _cancelled.pop(trace_id, None)
        if process and process.pid:
            _untrack_pid(process.pid)
        if process and process.poll() is None:
            _terminate(process)
