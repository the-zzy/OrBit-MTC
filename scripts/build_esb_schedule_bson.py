#!/usr/bin/env python
"""把 ESB 定时任务 bson 草稿的 configId / processId / 节点 id / 时间戳替换成正式值。

用法：
    .venv/Scripts/python.exe -I scripts/build_esb_schedule_bson.py \
        --src <草稿.bson> --dst <最终.bson> \
        --config-id ESB_FLOW_260914007 --process-id <24hex> \
        --node-ids <id1,id2,id3,id4,id5>
"""
import argparse
import json
import sys
from datetime import datetime
from pathlib import Path

try:
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--dst", required=True)
    ap.add_argument("--config-id", required=True)
    ap.add_argument("--process-id", required=True)
    ap.add_argument("--node-ids", required=True, help="逗号分隔，顺序：开始,结束,SQL,路由1,路由2")
    ap.add_argument("--db-conn-id", default=None, help="SQL 节点数据源 ID")
    ap.add_argument("--cron", default=None, help="cron 表达式")
    ap.add_argument("--now", default=None, help="yyyy-MM-dd HH:mm:ss，默认当前时间")
    args = ap.parse_args()

    node_ids = [x.strip() for x in args.node_ids.split(",") if x.strip()]
    if len(node_ids) != 5:
        print("node-ids 需要 5 个：开始,结束,SQL,路由1,路由2", file=sys.stderr)
        return 1
    if len(args.process_id) != 24:
        print("process-id 必须是 24 位 hex", file=sys.stderr)
        return 1

    src = Path(args.src)
    dst = Path(args.dst)
    data = json.loads(src.read_text(encoding="utf-8"))

    now = args.now or datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    pid = args.process_id

    model = data[0]["P_ESBProcessModelConfig"]
    model["configId"] = args.config_id
    model["processId"] = pid
    model["id"] = pid
    if args.cron:
        model["expression"] = args.cron
    model["createTime"] = now
    model["editTime"] = now

    nodes = data[1]["P_ESBProcessNodeConfig"]
    by_key = {}
    for n in nodes:
        by_key.setdefault(n["pNodeId"], []).append(n)

    order = ["E00001", "E00002", "T00001", "R00001", "R00002"]
    for key, nid in zip(order, node_ids):
        for n in by_key.get(key, []):
            n["id"] = nid
            n["processId"] = pid
            n["createTime"] = now
            n["editTime"] = now

    for n in nodes:
        if n.get("pNodeType") == "sqlExecuterNode" and args.db_conn_id:
            n["dbConnId"] = args.db_conn_id

    # 节点 id 与 processId 同前缀、末字节递增，校验一遍
    for key, nid in zip(order, node_ids):
        if nid[:23] != pid[:23]:
            print(f"节点 {key} 的 id 与 processId 前缀不一致", file=sys.stderr)
            return 1

    dst.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"written: {dst}")
    print(f"configId={args.config_id} processId={pid}")
    for key, nid in zip(order, node_ids):
        print(f"  {key} -> {nid}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
