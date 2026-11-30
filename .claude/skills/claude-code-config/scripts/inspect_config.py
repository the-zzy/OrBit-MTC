"""打印 Claude Code / 工作台配置的现状。只读，不改任何文件。

用法：
    .venv\\Scripts\\python.exe -I .claude\\skills\\claude-code-config\\scripts\\inspect_config.py
"""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
CLAUDE_DIR = ROOT / ".claude"


def out(line: str = "") -> None:
    print(line)


def head(title: str) -> None:
    out()
    out(f"== {title} ==")


def read_json(path: Path) -> dict | None:
    if not path.is_file():
        return None
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        out(f"  !! 读不了 {path.name}: {exc}")
        return None


def ignored(rel: str) -> bool:
    """相对仓库根的路径是否被 git 忽略。"""
    proc = subprocess.run(
        ["git", "-C", str(ROOT), "check-ignore", "-q", rel],
        capture_output=True,
    )
    return proc.returncode == 0


def tracked(rel: str) -> bool:
    proc = subprocess.run(
        ["git", "-C", str(ROOT), "ls-files", "--error-unmatch", rel],
        capture_output=True,
    )
    return proc.returncode == 0


def show_memory_locations() -> None:
    head("记忆文件")
    candidates = [
        ("托管策略", Path(r"C:\Program Files\ClaudeCode\CLAUDE.md")),
        ("用户级", Path.home() / ".claude" / "CLAUDE.md"),
        ("项目级", ROOT / "CLAUDE.md"),
        ("项目级", CLAUDE_DIR / "CLAUDE.md"),
        ("本地级", ROOT / "CLAUDE.local.md"),
        ("AutoMem", Path.home() / ".claude" / "projects" / "e--OrBitMES" / "memory" / "MEMORY.md"),
    ]
    for label, path in candidates:
        mark = "有" if path.is_file() else "无"
        size = f"{path.stat().st_size} B" if path.is_file() else ""
        out(f"  [{mark}] {label:8} {path}  {size}")

    rules = CLAUDE_DIR / "rules"
    if rules.is_dir():
        for item in sorted(rules.glob("*.md")):
            out(f"  [有] 路径规则  {item.relative_to(ROOT)}")


def show_claude_dir() -> None:
    head(".claude/ 目录")
    if not CLAUDE_DIR.is_dir():
        out("  没有 .claude/ 目录")
        return
    for item in sorted(CLAUDE_DIR.iterdir()):
        if item.is_dir():
            count = sum(1 for f in item.rglob("*") if f.is_file() and "node_modules" not in f.parts)
            out(f"  {item.name + '/':22} {count} 个文件（不含 node_modules）")
        else:
            rel = item.relative_to(ROOT).as_posix()
            flags = []
            flags.append("忽略" if ignored(rel) else "提交")
            if not tracked(rel):
                flags.append("未跟踪")
            out(f"  {item.name:22} {' '.join(flags)}")


def show_settings() -> None:
    head("settings")
    for name in ("settings.json", "settings.local.json"):
        path = CLAUDE_DIR / name
        data = read_json(path)
        if data is None:
            out(f"  {name}: 没有")
            continue
        rel = path.relative_to(ROOT).as_posix()
        flags = []
        flags.append("忽略" if ignored(rel) else "提交")
        if not tracked(rel):
            flags.append("未跟踪")
        out(f"  {name}  [{' '.join(flags)}]")
        for key in sorted(data):
            value = data[key]
            if isinstance(value, (dict, list)):
                preview = json.dumps(value, ensure_ascii=False)
                if len(preview) > 120:
                    preview = preview[:117] + "..."
            else:
                preview = str(value)
            out(f"      {key} = {preview}")


def show_mcp() -> None:
    head("MCP")
    data = read_json(ROOT / ".mcp.json")
    servers = sorted((data or {}).get("mcpServers", {}))
    settings = read_json(CLAUDE_DIR / "settings.json") or {}
    local = read_json(CLAUDE_DIR / "settings.local.json") or {}

    enabled = set(settings.get("enabledMcpjsonServers", []))
    enabled |= set(local.get("enabledMcpjsonServers", []))
    disabled = set(settings.get("disabledMcpjsonServers", []))
    disabled |= set(local.get("disabledMcpjsonServers", []))
    all_on = settings.get("enableAllProjectMcpServers") or local.get("enableAllProjectMcpServers")

    out(f"  .mcp.json 服务器 {len(servers)} 个")
    for name in servers:
        if name in disabled:
            state = "已拒绝"
        elif name in enabled:
            state = "已批准"
        elif all_on:
            state = "批量批准"
        else:
            state = "未批准"
        out(f"      {name:22} {state}")

    if not all_on:
        out("  注意：enableAllProjectMcpServers 没开，未信任目录只认未提交文件里的开关")


def show_skills() -> None:
    head("技能")
    skills_dir = CLAUDE_DIR / "skills"
    if not skills_dir.is_dir():
        out("  没有 .claude/skills/")
        return
    for skill_dir in sorted(p for p in skills_dir.iterdir() if p.is_dir()):
        md = skill_dir / "SKILL.md"
        if not md.is_file():
            out(f"  {skill_dir.name:26} (没有 SKILL.md)")
            continue
        fields: list[str] = []
        name = ""
        in_front = False
        for line in md.read_text(encoding="utf-8").splitlines():
            if line.strip() == "---":
                if in_front:
                    break
                in_front = True
                continue
            if not in_front:
                continue
            if ":" in line and not line.startswith(" "):
                key = line.split(":", 1)[0].strip()
                fields.append(key)
                if key == "name":
                    name = line.split(":", 1)[1].strip()
        extra = [f for f in fields if f not in ("name", "description")]
        mark = f" +{','.join(extra)}" if extra else ""
        out(f"  {name or skill_dir.name:26} 字段 {','.join(fields)}{mark}")


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    out(f"仓库根 {ROOT}")
    show_memory_locations()
    show_claude_dir()
    show_settings()
    show_mcp()
    show_skills()
    out()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
