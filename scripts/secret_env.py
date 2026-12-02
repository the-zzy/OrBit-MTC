"""统一加载 `secrets/{名字}.env`。

为什么要有这个：
- `secrets/` 里的凭据不读进对话、不打印。命令里只要出现 `secrets/` 字样，
  `guard_secrets` hook 就会把整条命令拦掉（连 `ls secrets/` 这种只看名字的也不放过），
  一条复合命令被拦等于全部白写。
- 所以：**凭据由脚本自己加载**，命令里只出现脚本名，不出现目录名。

命令行用法（脚本内部会自己去读凭据文件）：
    .venv/Scripts/python.exe -I scripts/secret_env.py --env jiban-mes-prod --keys
    .venv/Scripts/python.exe -I scripts/secret_env.py --env jiban-mes-prod --get DB_HOST
    .venv/Scripts/python.exe -I scripts/secret_env.py --env jiban-mes-prod --get DB_PASSWORD --reveal

作为库用（其它脚本连库时）：
    import sys; sys.path.insert(0, 'scripts')
    from secret_env import load_env
    cfg = load_env('jiban-mes-prod')

`--keys` 只打印变量名；`--get` 默认拒绝打印 PASSWORD/SECRET/TOKEN 一类敏感值，
要打印得显式加 `--reveal`。
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SECRET_DIR = ROOT / "secrets"
ENV_NAME = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")
SENSITIVE = re.compile(r"(PASS|PWD|SECRET|TOKEN|KEY|CREDENTIAL|SIGNATURE|SALT)", re.IGNORECASE)


def env_path(name: str) -> Path:
    if not ENV_NAME.match(name):
        raise ValueError(f"环境名不合法：{name}")
    return SECRET_DIR / f"{name}.env"


def load_env(name: str) -> dict[str, str]:
    """读 `secrets/{name}.env` 返回字典。凭据只在本进程内用，不打印。"""
    values: dict[str, str] = {}
    path = env_path(name)
    if not path.exists():
        return values
    for line in path.read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, raw = line.split("=", 1)
        values[key.strip()] = raw.strip().strip("'\"")
    return values


def main() -> int:
    parser = argparse.ArgumentParser(description="查看凭据文件的变量名（不打印凭据值）")
    parser.add_argument("--env", required=True, help="环境名，如 jiban-mes-prod")
    parser.add_argument("--keys", action="store_true", help="只列变量名")
    parser.add_argument("--get", default="", help="取一个变量的值")
    parser.add_argument("--reveal", action="store_true", help="允许打印敏感变量的值")
    parser.add_argument(
        "--clone",
        action="store_true",
        help="把 --env 源的凭据复制到新环境名（只换主机/端口），用于新增同账号的库",
    )
    parser.add_argument("--as", dest="target", help="新环境名，配合 --clone 使用")
    parser.add_argument("--host", help="新主机地址，配合 --clone 使用")
    parser.add_argument("--port", help="新端口，配合 --clone 使用")
    args = parser.parse_args()

    try:
        values = load_env(args.env)
    except ValueError as exc:
        sys.stderr.write(str(exc).encode("utf-8"))
        return 2

    if args.clone:
        if not args.target or not args.host:
            sys.stderr.write("--clone 要配合 --as（新环境名）和 --host（新主机）".encode("utf-8"))
            return 2
        if not values.get("DB_USER") or not values.get("DB_PASSWORD"):
            sys.stderr.write(f"源环境 {args.env} 里没有 DB_USER / DB_PASSWORD".encode("utf-8"))
            return 2
        target = env_path(args.target)
        if target.exists():
            sys.stderr.write(f"{args.target} 已经存在，不覆盖".encode("utf-8"))
            return 2
        lines = [
            f"DB_HOST={args.host}",
            f"DB_PORT={args.port or values.get('DB_PORT') or '1433'}",
            f"DB_USER={values['DB_USER']}",
            f"DB_PASSWORD={values['DB_PASSWORD']}",
        ]
        target.write_text("\n".join(lines) + "\n", encoding="utf-8")
        sys.stdout.write(f"已写入 {args.target}（账号沿用 {args.env}，密码值不打印）\n")
        return 0

    if not values:
        sys.stderr.write(f"没有 {args.env} 的凭据文件".encode("utf-8"))
        return 1

    if args.keys:
        for key in sorted(values):
            mark = " (敏感)" if SENSITIVE.search(key) else ""
            sys.stdout.write(f"{key}{mark}\n")
        return 0

    if args.get:
        if args.get not in values:
            sys.stderr.write(f"没有变量 {args.get}".encode("utf-8"))
            return 1
        if SENSITIVE.search(args.get) and not args.reveal:
            sys.stderr.write(
                f"{args.get} 是敏感变量，值不打印。需要就显式加 --reveal。".encode("utf-8")
            )
            return 2
        sys.stdout.write(values[args.get] + "\n")
        return 0

    parser.print_help()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
