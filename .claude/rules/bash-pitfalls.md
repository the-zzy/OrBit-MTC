# Bash 常见执行错误

排错先定位失败的子命令和 stderr。搜索命令只返回退出码 1 时先核对是否没有匹配项。路径报错时先确认工具的工作目录，再定位文件。

## 1. 手拼路径 → 文件不存在（占了近一半）

```
cd "e:/work/.../deliverables/20261022_station_bom_compare/" && sed -n 1,200p 20261030-SolderSummaryGrid.sql
→ sed: can't read 20261030-SolderSummaryGrid.sql: No such file or directory
```

文件早就改名或挪走了。

**做法**：先 Glob 定位，再按定位到的路径操作。

```
Glob(pattern="**/SolderSummaryGrid.sql")
```

不要用 `ls` 整个目录找文件（`library/jiban/` 有几百个插件目录）。

## 2. cwd 不是仓库根

```
cat .gitignore            → No such file or directory
cd .claude/skills          → No such file or directory
```

Bash 的 cwd 跟着会话走，不一定是仓库根。

**做法**：路径写绝对路径，或命令里先 `cd e:/OrBitMES &&`。

## 3. `sleep` 等条件 → 被 harness 拦

```
sleep 45; echo waited
→ Blocked: sleep 45 followed by: echo waited. To wait for a condition, use Monitor with an until-loop
```

**做法**：用 Monitor 工具的 until 循环等条件，不要 sleep。

## 4. 裸调 python → 退出码 49

```
python - <<'EOF' ...       → exit 49，无任何输出
```

**做法**：`.venv/Scripts/python.exe -I -X utf8`。hook 会拦，别试。

## 5. 输出中文 → gbk 报错

见 `.claude/rules/python-utf8.md`。

## 6. `db/catalog/{env}` 是文件不是目录

```
ls db/catalog/shuma-mes-prod/     → Not a directory
```

`db/catalog/` 下面每个环境是一个文件（`HOST=... DB=... TOOLS=...`），不是目录。

## 7. 复合命令里一段失败，后面全断

`&&` 链上前一步 exit 1 就整条停。查文件是否存在用 `test -f ... && ... || echo 缺`，
别让存在性判断决定整条命令成败。

## 8. Read 传目录 → EISDIR

Read 只能读文件。传目录会报 `EISDIR: illegal operation on a directory`，
不要靠「读一下目录看看有什么」。

**做法**：用 Glob 定位文件（`Glob(pattern="tasks/**/*.md")`），或按已知路径直接读。
需要看某目录下有哪些文件时也用 Glob，不要用 Read。
