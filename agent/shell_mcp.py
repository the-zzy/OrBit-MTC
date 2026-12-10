"""Read-only workspace diagnostics exposed over MCP."""

from collections import Counter
from datetime import datetime
import hashlib
import io
import os
import re
from pathlib import Path
import shutil
import subprocess
import sys
import tokenize
from typing import Literal

from mcp.server.fastmcp import FastMCP
from mcp.types import ToolAnnotations


ROOT = Path(__file__).resolve().parents[1]
server = FastMCP("orbit-shell", log_level="WARNING")
READ_ONLY = ToolAnnotations(readOnlyHint=True, openWorldHint=False)
WRITE_TOOLS = ToolAnnotations(readOnlyHint=False, destructiveHint=True, openWorldHint=False)
MAX_GIT_CHARS = 12000
GIT_HEAD_LINES = 200
GIT_TAIL_LINES = 5
GIT_OUT_DIR = ROOT / "var" / "git"


def _run(executable: str, arguments: list[str], *, timeout: int = 10) -> str:
    environment = {
        key: os.environ[key]
        for key in ("SystemRoot", "WINDIR", "PATH", "TEMP", "TMP")
        if key in os.environ
    }
    environment["LANG"] = "C.UTF-8"
    try:
        result = subprocess.run(
            [executable, *arguments],
            cwd=ROOT,
            env=environment,
            stdin=subprocess.DEVNULL,
            capture_output=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout,
            check=False,
        )
    except subprocess.TimeoutExpired as error:
        raise RuntimeError(f"命令执行超过 {timeout} 秒") from error
    if result.returncode:
        raise RuntimeError(f"退出码 {result.returncode}\n{result.stderr.strip()}")
    return result.stdout.strip()


def _git_exe() -> str | None:
    found = shutil.which("git.exe")
    if found:
        return found
    for raw in (r"C:\Program Files\Git\cmd\git.exe",
                r"C:\Program Files (x86)\Git\cmd\git.exe",
                r"E:\soft\Git\cmd\git.exe"):
        if Path(raw).is_file():
            return raw
    return None


@server.tool(annotations=READ_ONLY)
def powershell() -> str:
    """只返回 Windows PowerShell 版本，不执行任意命令；脚本验证用 validate_sql_parse。"""
    executable = Path(os.environ["SystemRoot"]) / "System32/WindowsPowerShell/v1.0/powershell.exe"
    script = "[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false); $PSVersionTable.PSVersion.ToString()"
    return _run(str(executable), ["-NoProfile", "-NonInteractive", "-Command", script])


@server.tool(annotations=READ_ONLY)
def python() -> str:
    """只返回项目 Python 版本和输出编码，不执行任意代码。"""
    script = "import sys; print(sys.version.split()[0], sys.stdout.encoding, sys.stderr.encoding)"
    return _run(sys.executable, ["-I", "-X", "utf8", "-c", script])


def _save_git_output(operation: str, output: str) -> str:
    GIT_OUT_DIR.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now().strftime("%Y%m%d-%H%M%S")
    target = GIT_OUT_DIR / f"{operation}-{stamp}.txt"
    target.write_text(output, encoding="utf-8")
    try:
        return target.relative_to(ROOT).as_posix()
    except ValueError:
        return target.as_posix()


def _cap_git_output(operation: str, output: str, scope: str) -> str:
    if len(output) <= MAX_GIT_CHARS:
        return output or "（无输出）"
    lines = output.splitlines()
    parts = [
        f"输出过长（{len(output)} 字符 / {len(lines)} 行），已截断。完整内容：{_save_git_output(operation, output)}",
        f"范围：{scope}",
    ]
    if operation == "status":
        counts = Counter(line[:2].strip() for line in lines if line.strip())
        parts.append("变更条数：" + "，".join(f"{code} {count}" for code, count in sorted(counts.items())))
    head = lines[:GIT_HEAD_LINES]
    parts.append(f"前 {len(head)} 行：")
    parts.extend(head)
    if operation == "diff_stat":
        parts.append("…（中间省略）…")
        parts.append("末尾汇总：")
        parts.extend(lines[-GIT_TAIL_LINES:])
    parts.append("要缩小范围，给 git 工具传 path 参数。")
    return "\n".join(parts)


@server.tool(annotations=READ_ONLY)
def git(operation: Literal["status", "diff_stat", "diff_check"], path: str = "") -> str:
    """查看 Git 状态、变更统计或检查变更中的空白错误。

    path 可选，只看某个目录或文件。输出过长会自动截断，完整内容写到 var/git/。"""
    executable = _git_exe()
    if not executable:
        raise RuntimeError("找不到 Git")
    commands = {
        "status": ["status", "--short"],
        "diff_stat": ["diff", "--no-ext-diff", "--no-textconv", "--stat", "HEAD"],
        "diff_check": ["diff", "--no-ext-diff", "--no-textconv", "--check", "HEAD"],
    }
    scope = path.strip()
    tail = ["--", scope] if scope else []
    output = _run(executable, [
        "--no-pager", "--no-optional-locks",
        "-c", f"safe.directory={ROOT.as_posix()}",
        "-c", "core.fsmonitor=false", *commands[operation], *tail,
    ], timeout=60)
    return _cap_git_output(operation, output, scope or "整个仓库")


@server.tool(annotations=READ_ONLY)
def sha256(paths: list[str]) -> str:
    """计算仓库内文件的 SHA256，用于发布前记录哈希。最多 20 个文件。"""
    if not 1 <= len(paths) <= 20:
        raise ValueError("请传入 1 到 20 个文件")
    lines = []
    for item in paths:
        path = (ROOT / item).resolve()
        if not path.is_relative_to(ROOT) or not path.is_file():
            raise ValueError(f"找不到工作区内的文件：{item}")
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        lines.append(f"{digest}  {path.relative_to(ROOT).as_posix()}")
    return "\n".join(lines)


@server.tool(annotations=READ_ONLY)
def validate_sql_parse(sql_file: str, env_name: str) -> str:
    """在指定测试库上做 SET PARSEONLY 语法验证，不执行 SQL 内容。
    env_name 用测试库名，如 zongzhuang-mes-test。"""
    path = (ROOT / sql_file).resolve()
    if not path.is_relative_to(ROOT) or not path.is_file() or path.suffix.lower() != ".sql":
        raise ValueError("只接受工作区内的 .sql 文件")
    if not re.fullmatch(r"[a-z0-9-]{2,60}", env_name):
        raise ValueError("环境名不合法")
    executable = Path(os.environ["SystemRoot"]) / "System32/WindowsPowerShell/v1.0/powershell.exe"
    output = _run(str(executable), [
        "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
        "-File", str(ROOT / "scripts/validate_sql_parse.ps1"),
        "-SqlFile", str(path), "-EnvName", env_name,
    ], timeout=90)
    return output or "语法验证通过（SET PARSEONLY）"


@server.tool(annotations=WRITE_TOOLS)
def remove_files(paths: list[str]) -> str:
    """删除 tasks/ 下的文件，不删目录。只接受显式文件路径，最多 20 个。
    删除前先确认目标确实作废；这是不可逆操作。"""
    if not 1 <= len(paths) <= 20:
        raise ValueError("请传入 1 到 20 个文件")
    tasks = (ROOT / "tasks").resolve()
    targets = []
    for item in paths:
        path = (ROOT / item).resolve()
        if not path.is_relative_to(tasks):
            raise ValueError(f"只允许删除 tasks/ 下的文件：{item}")
        if path.is_symlink() or not path.is_file():
            raise ValueError(f"不是普通文件或不存在：{item}")
        targets.append(path)
    for path in targets:
        path.unlink()
    return "\n".join(f"已删除 {path.relative_to(ROOT).as_posix()}" for path in targets)


@server.tool(annotations=READ_ONLY)
def python_syntax(paths: list[str]) -> str:
    """检查仓库 Python 源文件的语法，最多 20 个文件。"""
    if not 1 <= len(paths) <= 20:
        raise ValueError("请传入 1 到 20 个 Python 文件")
    source_roots = {"agent", "server", "db", "scripts", "tests", "tasks"}
    for item in paths:
        path = (ROOT / item).resolve()
        if not path.is_relative_to(ROOT):
            raise ValueError("源文件须位于工作区内")
        relative = path.relative_to(ROOT)
        if len(relative.parts) < 2 or relative.parts[0] not in source_roots or path.suffix != ".py":
            raise ValueError("只接受项目源码目录内的 .py 文件")
        if not path.is_file():
            raise ValueError(f"找不到文件：{relative.as_posix()}")
        with path.open("rb") as stream:
            data = stream.read(1_000_001)
        if len(data) > 1_000_000:
            raise ValueError(f"文件超过 1 MB：{relative.as_posix()}")
        encoding, _ = tokenize.detect_encoding(io.BytesIO(data).readline)
        compile(data.decode(encoding), relative.as_posix(), "exec", dont_inherit=True)
    return f"{len(paths)} 个 Python 文件语法检查通过"


if __name__ == "__main__":
    server.run(transport="stdio")
