# secrets/ 怎么碰

上周 14 次工具报错是 `guard_secrets` hook 拦下来的：命令里只要出现 `secrets/` 字样就被整条挡回，
连 `ls secrets/` 这种只看文件名的也不放过 → 白跑十几轮。

现在的规则：**凭据值不读进对话，名字可以看。**

## 可以

| 目的 | 怎么写 |
|---|---|
| 只看有哪些凭据文件 | `ls secrets/` |
| 只看变量名 | `grep -oE '^[A-Za-z_]+=' secrets/jiban-mes-prod.env` |
| 让脚本自己加载凭据 | `.venv/Scripts/python.exe -I -X utf8 scripts/secret_env.py --env jiban-mes-prod --keys` |
| 脚本里连库 | `sys.path.insert(0, 'scripts')` 后 `from secret_env import load_env; cfg = load_env('jiban-mes-prod')` |

`scripts/secret_env.py` 是统一入口：命令里只出现脚本名，不出现目录名，hook 就不会拦。

## 不可以

- `cat` / `head` / `tail` / `type` / `sed` 取值 / `grep` 整行 读 `secrets/` 下的文件。
- Python 脚本把 `secrets/` 下的内容 print 出来。
- 凭据进对话、进日志、进 git。

## 为什么这么分

`secrets/{MCP名}.env` 里的 DB_PASSWORD、DB_USER 是连库必需的，脚本内部用是正常的；
把**值**打到对话里才是泄露。hook 现在按「有没有读内容的动作」判断，
只看名字的一律放行，并且在拦的时候直接给出上面这张表，不用再猜。

`permissions.deny` 里的 `Read(**/secrets/**)` 保持不变：Read 工具永远读不到凭据文件。
