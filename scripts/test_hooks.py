"""hook 自测：喂构造的 payload，看退出码和提示。

用法：
    .venv/Scripts/python.exe -I scripts/test_hooks.py

改了 `.claude/hooks/*.py` 就跑一遍。退出码非 0 表示有用例没过。
连不上库时，涉及查库的用例会自动跳过（打 SKIP），不算失败。
"""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PY = str(ROOT / ".venv" / "Scripts" / "python.exe")

try:  # Windows 控制台默认 GBK，打中文会炸
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass
HOOKS = {
    "guard": ROOT / ".claude" / "hooks" / "guard_secrets.py",
    "edit": ROOT / ".claude" / "hooks" / "check_edit.py",
    "sql": ROOT / ".claude" / "hooks" / "check_sql.py",
}


def run(hook: str, payload: dict) -> tuple[int, str]:
    p = subprocess.run(
        [PY, "-I", str(HOOKS[hook])],
        input=json.dumps(payload).encode("utf-8"),
        capture_output=True,
        timeout=120,
    )
    return p.returncode, p.stderr.decode("utf-8", "replace").strip()


def bash(cmd: str) -> dict:
    return {"tool_name": "Bash", "tool_input": {"command": cmd}, "cwd": str(ROOT)}


def edit(inp: dict) -> dict:
    return {"tool_name": "Edit", "tool_input": inp, "cwd": str(ROOT)}


def sql(text: str, tool: str = "mcp__jiban-mes-prod__query") -> dict:
    return {"tool_name": tool, "tool_input": {"sql": text}, "cwd": str(ROOT)}


CASES = [
    # (hook, payload, 期望退出码)  0=放行 2=阻断
    # ---- guard_secrets：只看名字放行，读值阻断 ----
    ("guard", bash("ls secrets/"), 0),
    ("guard", bash("ls -la e:/OrBitMES/ && ls secrets/"), 0),
    ("guard", bash("grep -oE '^[A-Za-z_]+=' secrets/jiban-mes-prod.env"), 0),
    ("guard", bash("cat secrets/jiban-mes-prod.env"), 2),
    ("guard", bash("grep DB_PASSWORD secrets/jiban-mes-prod.env"), 2),
    ("guard", bash(".venv/Scripts/python.exe -I -c \"open('secrets/x.env')\""), 2),
    ("guard", bash("cat .gitignore && cat secrets/x.env"), 2),
    ("guard", {"tool_name": "Glob", "tool_input": {"pattern": "secrets/*", "path": str(ROOT)}}, 0),
    ("guard", {"tool_name": "Read", "tool_input": {"file_path": "e:/OrBitMES/secrets/x.env"}}, 2),

    # ---- check_edit：参数、锚点 ----
    ("edit", edit({"old_string": "a", "new_string": "b"}), 2),
    ("edit", edit({"file_path": "e:/OrBitMES/CLAUDE.md", "old_string": "不存在的一段文字zzz", "new_string": "b"}), 2),
    ("edit", edit({"file_path": "e:/OrBitMES/CLAUDE.md", "old_string": "## 三块", "new_string": "b"}), 0),
    ("edit", edit({"file_path": "e:/OrBitMES/nope.md", "old_string": "a", "new_string": "b"}), 2),
    ("edit", edit({"file_path": "e:/OrBitMES/CLAUDE.md", "old_string": "x" * 5000, "new_string": "b"}), 2),

    # ---- check_sql：静态红线 ----
    ("sql", sql("DECLARE @x INT SELECT 1"), 2),
    ("sql", sql("SELECT 1; SELECT 2"), 2),
    ("sql", sql("EXEC dbo.some_proc"), 2),
    ("sql", sql("SELECT SUM(CASE WHEN EXISTS (SELECT 1 FROM dbo.SysPlugIn p) THEN 1 ELSE 0 END) AS C FROM dbo.SysMetadata"), 2),
    ("sql", sql("SELECT 1 AS File FROM dbo.SysPlugIn"), 2),                      # 保留字当别名
    ("sql", sql("WITH plan AS (SELECT 1 AS x) SELECT x FROM plan"), 2),         # 保留字当 CTE 名
    # ---- check_sql：列名核对（需要连库） ----
    ("sql", sql("SELECT PluginCommand FROM dbo.SysPlugIn WHERE PluginCommand = 'ABKS'"), 0),
    ("sql", sql("SELECT TOP 20 PluginId, PluginCommand FROM dbo.SysPlugIn ORDER BY PluginCommand"), 0),
    ("sql", sql("SELECT NotARealColumnXyz FROM dbo.SysPlugIn"), 2),
    ("sql", sql("SELECT l.NotACol FROM dbo.SysPlugIn"), 2),                    # 别名没定义
    ("sql", sql("SELECT COUNT(*) FROM dbo.SysPlugIn WHERE PluginId = 'x'"), 0),
    ("sql", sql("SELECT TOP 5 PluginId FROM dbo.SysPlugIn"), 0),                # 小表允许裸 TOP
]


def main() -> int:
    bad = 0
    for hook, payload, expect in CASES:
        code, err = run(hook, payload)
        label = json.dumps(payload.get("tool_input"), ensure_ascii=False)[:80]
        if code != expect:
            bad += 1
            print(f"FAIL [{hook}] exit={code} 期望 {expect}  {label}")
            if err:
                print("      ->", err.replace("\n", " | ")[:220])
        else:
            print(f"OK   [{hook}] exit={code}  {label}")
    print(f"\n失败 {bad} / {len(CASES)}")
    return 1 if bad else 0


if __name__ == "__main__":
    raise SystemExit(main())
