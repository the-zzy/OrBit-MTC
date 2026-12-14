"""Search Jiban functions, SQL and scripts or inspect their source links."""

import argparse
from collections import deque
from pathlib import Path
import sqlite3


HOME_DIR = Path(__file__).resolve().parent


def search(db, words, kind, limit):
    text = words.strip()
    args = []
    if len(text) >= 3:
        condition = "search MATCH ?"
        args.append('"' + text.replace('"', '""') + '"')
    else:
        condition = "instr(lower(title || ' ' || summary || ' ' || body), lower(?)) > 0"
        args.append(text)
    if kind:
        condition += " AND kind = ?"
        args.append(kind)
    ranking = "bm25(search, 0, 8, 3, 1, 0)" if len(text) >= 3 else "title"
    for row in db.execute(
        "SELECT kind,title,summary,source FROM search WHERE " + condition +
        f" ORDER BY {ranking} LIMIT ?", (*args, limit),
    ):
        print(f"{row['kind']}  {row['title']}  [{row['summary']}]")
        print(f"  {row['source']}")


def node_names(db, node):
    if node.startswith("sql:"):
        row = db.execute("SELECT qualified,status,file FROM modules WHERE object_id=?",
                         (node.split(":", 1)[1],)).fetchone()
        return f"{row['qualified']} ({row['status']}, {row['file']})" if row else node
    if node.startswith("function:"):
        row = db.execute("SELECT channel,command,name,source FROM functions WHERE id=?", (node,)).fetchone()
        return f"{row['channel']} {row['command']} {row['name']} ({row['source']})" if row else node
    return node


def walk(db, starts, reverse, max_depth, limit):
    queue = deque((node, 0) for node in starts)
    visited = set(starts)
    identity, other = ("target", "origin") if reverse else ("origin", "target")
    shown = 0
    while queue and shown < limit:
        node, depth = queue.popleft()
        if depth >= max_depth:
            continue
        edges = db.execute(
            f"SELECT {other},kind,label,source FROM edges WHERE {identity}=? "
            "ORDER BY kind, label, source", (node,),
        )
        for destination, kind, label, source in edges:
            print(f"  {depth + 1}  {node_names(db, node)} {'←' if reverse else '→'} {node_names(db, destination)}")
            print(f"     {kind}  {label}  [{source}]")
            if destination not in visited:
                visited.add(destination)
                queue.append((destination, depth + 1))
            shown += 1
            if shown == limit:
                print(f"输出达到 {limit} 条，可调整 --limit。")
                return
    if not shown:
        print("当前索引没有此方向的关联记录。")


def function(db, command, channel, depth, limit, config):
    rows = db.execute(
        "SELECT * FROM functions WHERE command=? COLLATE NOCASE AND (? IS NULL OR channel=?) "
        "ORDER BY channel,id", (command, channel, channel),
    ).fetchall()
    for row in rows:
        print(f"{row['command']}  {row['name']}  {row['kind']}  {row['channel']}")
        print(f"  {row['plugin_file']}  对象 {row['object_count']}  内嵌脚本 {row['script_count']}")
        print(f"  配置证据 {row['source']}")
        if row["issues"]:
            print(f"  待核实 {row['issues']}")
        if config:
            for item in db.execute(
                "SELECT o.name,c.source,c.detail FROM objects o "
                "JOIN configuration c ON c.node=o.node WHERE o.function_id=? "
                "ORDER BY o.name,c.source LIMIT ?", (row["id"], limit),
            ):
                print(f"  {item['name']}  {item['detail']} [{item['source']}]")
    if rows:
        walk(db, [row["id"] for row in rows], False, depth, limit)
    else:
        print("没有匹配的命令。")


def sql(db, name, reverse, depth, limit):
    rows = db.execute(
        "SELECT * FROM modules WHERE qualified=? COLLATE NOCASE "
        "OR substr(qualified,instr(qualified,'.')+1)=? COLLATE NOCASE "
        "ORDER BY qualified", (name, name),
    ).fetchall()
    for row in rows:
        print(f"{row['qualified']}  {row['type']}  {row['status']}  {row['file']}")
        if row["dynamic_sql"]:
            print("  文本扫描发现动态执行迹象。")
    if rows:
        walk(db, [f"sql:{row['object_id']}" for row in rows], reverse, depth, limit)
    else:
        print("没有匹配的 SQL 模块。")


def positive(value):
    number = int(value)
    if number < 1:
        raise argparse.ArgumentTypeError("必须是正整数")
    return number


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="operation", required=True)
    keywords = commands.add_parser("search", help="按中文或标识符搜索")
    keywords.add_argument("text")
    keywords.add_argument("--kind", choices=("function", "sql", "script"))
    command = commands.add_parser("function", help="按命令查看配置与源码链")
    command.add_argument("command")
    command.add_argument("--channel", choices=("PC", "OrDroid"))
    command.add_argument("--config", action="store_true", help="显示提取的参数、按钮和过程字段")
    procedure = commands.add_parser("sql", help="查看 SQL 依赖或反向引用")
    procedure.add_argument("name")
    procedure.add_argument("--reverse", action="store_true")
    for item in (keywords, command, procedure):
        item.add_argument("--limit", type=positive, default=30)
    for item in (command, procedure):
        item.add_argument("--depth", type=positive, default=3)
    args = parser.parse_args()
    database = HOME_DIR / "jiban.sqlite"
    if not database.is_file():
        parser.error("缺少 jiban.sqlite，请先运行 build_index.py")
    with sqlite3.connect(database.as_uri() + "?mode=ro", uri=True) as db:
        db.row_factory = sqlite3.Row
        if args.operation == "search":
            if not args.text.strip():
                parser.error("搜索词不能为空")
            search(db, args.text, args.kind, args.limit)
        elif args.operation == "function":
            function(db, args.command, args.channel, args.depth, args.limit, args.config)
        else:
            sql(db, args.name, args.reverse, args.depth, args.limit)


if __name__ == "__main__":
    main()
