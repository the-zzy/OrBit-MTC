"""把客户端 C# 脚本写进 MESTxnObject.ObjectScript（生成 UPDATE 语句）。

服务端没有脚本编译校验，只能把源码写进库里，由客户端登入后编译。
本脚本负责把 .cs 转成 SQL（单引号转义），落到 var/ 供 proc_sql.ps1 提交。

用法：
    .venv/Scripts/python.exe -I tasks/jiban-mes-prod/dev/tooling-auto-replenish/tools/apply_object_script.py \
        --cs ObjectScript.cs --object ToolingPrepCheck [--env jiban-mes-prod] [--out var/xxx.sql]
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
try:
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--cs", required=True)
    ap.add_argument("--object", required=True)
    ap.add_argument("--out", default="")
    args = ap.parse_args()

    cs_path = Path(args.cs)
    if not cs_path.is_absolute():
        cs_path = Path.cwd() / cs_path
    src = cs_path.read_text(encoding="utf-8")

    # NVARCHAR 字面量里单引号要成对
    esc = src   # ⚠️ 不要转义单引号：写库时把 ' 变成 '' 会让客户端编译报 CS1011「空字符」

    sql = (
        "SET NOCOUNT ON;\n"
        "UPDATE dbo.MESTxnObject\n"
        "SET ObjectScript = N'" + esc + "',\n"
        "    UIStyle = N'[BackColor|White]'\n"
        "WHERE MESTxnObjectName = N'" + args.object.replace("'", "''") + "';\n"
        "GO\n"
        "-- 自检\n"
        "SELECT RTRIM(MESTxnObjectName) AS ObjectName, LEN(ISNULL(ObjectScript,'')) AS ScriptLen\n"
        "FROM dbo.MESTxnObject WITH(NOLOCK) WHERE MESTxnObjectName = N'"
        + args.object.replace("'", "''") + "';\n"
        "GO\n"
    )

    if args.out:
        out = Path(args.out)
        if not out.is_absolute():
            out = ROOT / out
    else:
        out = ROOT / "var" / f"object_script_{args.object}.sql"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(sql, encoding="utf-8")

    print(f"源码字符数: {len(src)}")
    print(f"SQL 已生成: {out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
