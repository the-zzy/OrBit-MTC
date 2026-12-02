# -*- coding: utf-8 -*-
"""
并发双调 TxnBase_LotMove，复现「写号漏过站 / 下线连续过站」竞态。

用法（测试库 jiban-mes-test）:
    .venv/Scripts/python.exe -I tasks/jiban-mes-test/ops/dip-writenumber-race/scripts/race_lotmove.py \
        --rounds 20 --mode race

    --mode single   单连接基线（跑完即弃用该料）
    --mode race     两连接并发同料

约束:
  * 只连测试库，不碰正式库
  * 每轮只处理 1 块料，跑完该料即弃用
  * 凭据由 scripts/secret_env.py 自己加载，命令里不出现 secrets 目录
"""
import argparse
import json
import sys
import threading
import traceback
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]   # .../tasks/jiban-mes-test/ops/<功能>/scripts/xxx.py -> 仓库根
sys.path.insert(0, str(ROOT / 'scripts'))

import pymssql  # noqa: E402
from secret_env import load_env  # noqa: E402

SOURCE = 'jiban-mes-test'

# 试验料：停在 SMT 炉后目检 WFS100000494，下一站 DIP 写号 WFS10000049C
STOVE_STEP = 'WFS100000494'
WRITE_STEP = 'WFS10000049C'
OFFLINE_STEP = 'WFS100000495'

# 取料：MOId + WorkflowId + WorkflowStepId 走 IX_MOId_WorkflowId_WorkflowStepId 索引
PICK_SQL = """
SELECT TOP (%s) l.LotId, l.LotSN, l.MOId, l.WorkflowStepId, l.NextWorkflowStepId
FROM dbo.Lot l WITH (INDEX(IX_MOId_WorkflowId_WorkflowStepId))
WHERE l.MOId = %s AND l.WorkflowId = 'WKF10000011H' AND l.WorkflowStepId = %s
  AND l.LotStatus = '1'
  AND NOT EXISTS (SELECT 1 FROM dbo.DataChainMove dm WHERE dm.LotId = l.LotId)
  AND NOT EXISTS (SELECT 1 FROM dbo.DCStoveStationScan s WHERE s.LotId = l.LotId)
ORDER BY l.LotId
"""

CHAIN_SQL = """
SELECT dc.DataChainId, dc.TxnCode, dc.WorkflowStepId, dc.PluginId, dc.UserId, dc.CreateDate,
       dm.DataChainMoveId, dm.WorkflowStepId AS MoveFrom, dm.ToWorkflowStepId, dm.CreateDate AS MoveDate
FROM dbo.DataChain dc
LEFT JOIN dbo.DataChainMove dm ON dm.DataChainId = dc.DataChainId
WHERE dc.LotId = %s
ORDER BY dc.CreateDate, dc.DataChainId
"""

LOT_SQL = "SELECT LotId, LotSN, WorkflowStepId, NextWorkflowStepId, SpecificationId FROM dbo.Lot WHERE LotId = %s"

MOVE_PROC = "EXEC dbo.TxnBase_LotMove @I_ReturnMessage=@msg OUTPUT, @I_PlugInCommand=%s, @I_OrBitUserId=%s, @I_ResourceId=%s, @LotSN=%s"


def connect():
    cfg = load_env(SOURCE)
    catalog = {}
    for line in (ROOT / 'db' / 'catalog' / SOURCE).read_text(encoding='utf-8').splitlines():
        if '=' in line:
            k, v = line.split('=', 1)
            catalog[k.strip()] = v.strip()
    return pymssql.connect(
        server=cfg.get('DB_HOST') or catalog.get('HOST', ''),
        port=int(cfg.get('DB_PORT') or '1433'),
        user=cfg.get('DB_USER', ''),
        password=cfg.get('DB_PASSWORD', ''),
        database=catalog.get('DB', ''),
        autocommit=True,
    )


def call_move(conn, lot_sn, plugin='DSSS', user_id='SUR1000005AL', resource_id=''):
    """调一次 TxnBase_LotMove，返回 (return_value, message)。"""
    cur = conn.cursor()
    try:
        cur.execute(
            "DECLARE @msg NVARCHAR(MAX)=''; "
            + MOVE_PROC % ('%s', '%s', '%s', '%s'),
            (plugin, user_id, resource_id, lot_sn),
        )
        rows = cur.fetchall()
        msg = rows[0][0] if rows and rows[0] else ''
        return 0, (msg or '')
    except Exception:
        return -1, traceback.format_exc(limit=2)
    finally:
        cur.close()


def pick_lots(conn, mo, n):
    cur = conn.cursor()
    cur.execute(PICK_SQL, (n, mo, STOVE_STEP))
    rows = cur.fetchall()
    cur.close()
    return [{'LotId': r[0], 'LotSN': r[1], 'MOId': r[2]} for r in rows]


def fetch_chain(conn, lot_id):
    cur = conn.cursor()
    cur.execute(CHAIN_SQL, lot_id)
    rows = cur.fetchall()
    cur.execute(LOT_SQL, lot_id)
    lot = cur.fetchone()
    cur.close()
    return rows, lot


def analyze(rows):
    """判定是否命中竞态：链记录错乱 / 写号漏过站 / 下线连续过站。"""
    issues = []
    dc_steps = [r[2] for r in rows]
    moves = [(r[7], r[8]) for r in rows if r[8]]  # (MoveFrom, ToWorkflowStepId)

    # 1) 写号漏过站：DataChain 里没有写号节点
    if WRITE_STEP not in dc_steps:
        issues.append('写号漏过站: DataChain 无 ' + WRITE_STEP)

    # 2) 下线连续过站：DataChainMove 出现两次以上到下线
    offline_moves = [m for m in moves if m[1] == OFFLINE_STEP]
    if len(offline_moves) > 1:
        issues.append('下线连续过站: DataChainMove 到 %s 有 %d 条' % (OFFLINE_STEP, len(offline_moves)))

    # 3) 两条同源移站但目标不一致（回读串号）
    froms = {}
    for f, t in moves:
        froms.setdefault(f, []).append(t)
    for f, ts in froms.items():
        if len(ts) > 1 and len(set(ts)) > 1:
            issues.append('同起点 %s 的移站目标不一致: %s' % (f, sorted(set(ts))))

    # 4) DataChain 行与 DataChainMove 目标不一致
    for r in rows:
        if r[8] and r[2] and r[8] != r[2]:
            issues.append('DataChain(%s) 与 DataChainMove.To(%s) 不一致' % (r[2], r[8]))

    return issues


def run_round(conn, lot, mode, user_id):
    lot_id, lot_sn = lot['LotId'], lot['LotSN']
    results = {}

    if mode == 'single':
        rc, msg = call_move(conn, lot_sn, user_id=user_id)
        results['single'] = {'rc': rc, 'msg': msg[:200]}
    else:
        barrier = threading.Barrier(2)
        lock = threading.Lock()

        def worker(idx):
            c = connect()
            try:
                barrier.wait()
                rc, msg = call_move(c, lot_sn, user_id=user_id)
                with lock:
                    results['w%d' % idx] = {'rc': rc, 'msg': msg[:200]}
            finally:
                c.close()

        threads = [threading.Thread(target=worker, args=(i,)) for i in range(2)]
        for t in threads:
            t.start()
        for t in threads:
            t.join()

    rows, lot_now = fetch_chain(conn, lot_id)
    issues = analyze(rows)
    return {
        'lot_id': lot_id,
        'lot_sn': lot_sn,
        'mode': mode,
        'results': results,
        'lot_after': list(lot_now) if lot_now else None,
        'chain': [
            {'txn': r[1], 'dc_step': r[2], 'plugin': (r[3] or '').strip(), 'move_from': r[7], 'move_to': r[8],
             'dc_time': str(r[5]), 'move_time': str(r[9]) if r[9] else None}
            for r in rows
        ],
        'issues': issues,
        'hit': bool(issues),
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--rounds', type=int, default=20)
    ap.add_argument('--mode', choices=['single', 'race'], default='race')
    ap.add_argument('--mo', default='MOD10000HOF8', help='取料的 MOId')
    ap.add_argument('--user', default='SUR1000005AL', help='SysUser.UserId')
    ap.add_argument('--out', default=str(ROOT / 'var' / 'race_lotmove.json'))
    args = ap.parse_args()

    conn = connect()
    try:
        lots = pick_lots(conn, args.mo, args.rounds)
        print('取到 %d 块试验料 (%s @ %s)' % (len(lots), args.mo, STOVE_STEP), flush=True)
        if len(lots) < args.rounds:
            print('警告: 可用料不足，缺 %d 块' % (args.rounds - len(lots)), flush=True)

        results = []
        hits = 0
        for i, lot in enumerate(lots, 1):
            try:
                r = run_round(conn, lot, args.mode, args.user)
            except Exception:
                r = {'lot_id': lot['LotId'], 'lot_sn': lot['LotSN'], 'mode': args.mode,
                     'error': traceback.format_exc(limit=3), 'issues': [], 'hit': False}
            results.append(r)
            if r.get('hit'):
                hits += 1
            print('  [%2d/%d] %s %s -> %s' % (i, len(lots), lot['LotId'], lot['LotSN'],
                                              'HIT: ' + '; '.join(r['issues']) if r.get('hit') else 'ok'), flush=True)

        summary = {'mode': args.mode, 'mo': args.mo, 'rounds': len(results), 'hits': hits,
                   'hit_rate': round(hits / len(results), 3) if results else 0,
                   'results': results}
        Path(args.out).write_text(json.dumps(summary, ensure_ascii=False, indent=1), encoding='utf-8')
        print('\n完成: %d/%d 轮命中 (%.1f%%) -> %s' % (hits, len(results),
                                                     100.0 * summary['hit_rate'], args.out))
    finally:
        conn.close()


if __name__ == '__main__':
    main()
