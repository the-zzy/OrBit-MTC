# -*- coding: utf-8 -*-
"""T4：上一站不是写号的下线节点，新增校验不应触发（不误拦）"""
import sys
from pathlib import Path

try:
    sys.stdout.reconfigure(encoding='utf-8')
except Exception:
    pass

ROOT = Path(__file__).resolve().parents[5]
sys.path.insert(0, str(ROOT / 'scripts'))

import pymssql  # noqa: E402
from secret_env import load_env  # noqa: E402

SOURCE = 'jiban-mes-test'
OPERATOR = '1000012'
WRITE_SPEC = 'SPE10000024M'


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


def call_offline(cur, lot_sn, mo_id):
    sql = """
    DECLARE @msg NVARCHAR(MAX) = '';
    DECLARE @rc INT;
    EXEC @rc = dbo.Txn_DIPOffLineScan
        @I_ReturnMessage = @msg OUTPUT,
        @I_PlugInCommand = 'DIPO',
        @I_OrBitUserId = 'SUR1000005AL',
        @I_OrBitUserName = 'SC1239',
        @MOId = %s,
        @Operator = %s,
        @LotSN = %s,
        @ItemValue = 'TESTVERIFY';
    SELECT @rc AS rc, @msg AS msg;
    """
    cur.execute(sql, (mo_id, OPERATOR, lot_sn))
    while cur.description is None or not any(d[0] == 'rc' for d in cur.description):
        if not cur.nextset():
            break
    row = cur.fetchone() if cur.description else None
    return (row[0], (row[1] or '')) if row else (None, '')


def main():
    conn = connect()
    cur = conn.cursor()

    # 下线节点中「上一站不是写号」的 (流程, 节点)
    cur.execute("""
        SELECT TOP 6 wp.WorkflowId, wp.ToWorkflowStepId
        FROM dbo.WorkflowPath wp
        INNER JOIN dbo.WorkflowStep ws ON ws.WorkflowStepId = wp.WorkflowStepId
        INNER JOIN dbo.WorkflowStep wt ON wt.WorkflowStepId = wp.ToWorkflowStepId
        WHERE wp.IsDefaultWorkflowPath = 1
          AND RTRIM(wt.SpecificationId) = 'SPE10000019G'
          AND RTRIM(ws.SpecificationId) <> %s
        ORDER BY wp.WorkflowId
    """, (WRITE_SPEC,))
    steps = cur.fetchall()
    print('上一站【不是】写号的下线节点: %d 个（取样 %d）' % (len(steps), len(steps)))

    tested = 0
    bad = 0
    for wf, st in steps:
        cur.execute("""
            SELECT TOP 2 l.LotId, l.LotSN, RTRIM(l.MOId)
            FROM dbo.Lot l WITH (INDEX(IX_MOId_WorkflowId_WorkflowStepId))
            WHERE l.WorkflowId = %s AND l.WorkflowStepId = %s AND l.LotStatus = '1'
            ORDER BY l.LotId
        """, (wf, st))
        rows = cur.fetchall()
        if not rows:
            print('  [无板] %s / %s' % (wf, st))
            continue
        for lot_id, lot_sn, mo_id in rows:
            cur.execute("SELECT COUNT(*) FROM dbo.WriteDataTest WITH (INDEX(IX_WriteDataTestLotid)) WHERE LotId = %s", (lot_id,))
            n = cur.fetchone()[0]
            rc, msg = call_offline(cur, lot_sn, mo_id)
            hit = '写号测试记录' in (msg or '')
            tested += 1
            if hit:
                bad += 1
            print('  %s %s 节点=%s 写号记录=%d -> 返回%s  %s'
                  % (lot_id, lot_sn, st, n, rc, '【误拦!】' if hit else '【未触发，正确】'))
            print('    消息: %s' % (msg or '')[:140])
        if tested >= 6:
            break

    print('\n测试板数=%d，误拦=%d，判定: %s' % (tested, bad, 'PASS' if (tested and bad == 0) else ('FAIL' if bad else '样本不足')))
    cur.close()
    conn.close()


if __name__ == '__main__':
    main()
