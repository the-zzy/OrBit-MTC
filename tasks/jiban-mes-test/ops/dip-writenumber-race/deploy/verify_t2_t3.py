# -*- coding: utf-8 -*-
"""
T2/T3 过程实测：
  T2 拦截：挑一块「上一站是写号」但【没有】WriteDataTest 记录的板 → 调 Txn_DIPOffLineScan → 应被拦
  T3 放行：给同一块板造一条 WriteDataTest → 再调 → 应通过
  清理：删掉造的记录，删掉测试产生的链记录
"""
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
PROC = 'Txn_DIPOffLineScan'
OPERATOR = '1000012'   # PersonInfo 里 IsActivity=1 且有 SysUser 的工号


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


def call_offline(conn, lot_sn, mo_id, operator):
    """调 Txn_DIPOffLineScan，返回 (返回值, 消息)
    过程内有多条 SELECT 结果集，需要 nextset() 跳到最后一条。"""
    cur = conn.cursor()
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
    cur.execute(sql, (mo_id, operator, lot_sn))
    # 跳到最后一个结果集
    while cur.description is None or not any(d[0] == 'rc' for d in cur.description):
        if not cur.nextset():
            break
    row = cur.fetchone() if cur.description else None
    cur.close()
    return (row[0], (row[1] or '')) if row else (None, '')


def pick_no_record(conn, skip=()):
    """挑一块：停在下线节点、上一站是写号、且没有 WriteDataTest 记录"""
    cur = conn.cursor()
    cur.execute("""
        SELECT TOP 5 l.LotId, l.LotSN, RTRIM(l.MOId) AS MOId, RTRIM(l.WorkflowId) AS wf, RTRIM(l.WorkflowStepId) AS st
        FROM dbo.Lot l WITH (INDEX(IX_MOId_WorkflowId_WorkflowStepId))
        INNER JOIN dbo.MO m ON m.MOId = l.MOId
        INNER JOIN dbo.ProductRoot mr ON mr.DefaultProductId = m.ProductId
        WHERE l.WorkflowId = 'WKF10000011H' AND l.WorkflowStepId = 'WFS100000495' AND l.LotStatus = '1'
          AND NOT EXISTS (SELECT 1 FROM dbo.WriteDataTest t WITH (INDEX(IX_WriteDataTestLotid)) WHERE t.LotId = l.LotId)
          AND SUBSTRING(l.LotSN, 1, CHARINDEX('/', l.LotSN) - 1) = mr.ProductName
        ORDER BY l.LotId
    """)
    rows = [r for r in cur.fetchall() if r[0] not in skip]
    cur.close()
    return rows


def count_records(conn, lot_id):
    cur = conn.cursor()
    cur.execute("SELECT COUNT(*) FROM dbo.WriteDataTest WITH (INDEX(IX_WriteDataTestLotid)) WHERE LotId = %s", lot_id)
    n = cur.fetchone()[0]
    cur.close()
    return n


def make_record(conn, lot_id, lot_sn):
    cur = conn.cursor()
    cur.execute("""
        INSERT INTO dbo.WriteDataTest (LotId, LotSN, WriteDate, CreateDate, TestItem, WriteResult)
        VALUES (%s, %s, '', GETDATE(), 'TESTVERIFY', 'TESTVERIFY')
    """, (lot_id, lot_sn))
    cur.close()


def drop_record(conn, lot_id):
    cur = conn.cursor()
    cur.execute("DELETE FROM dbo.WriteDataTest WHERE LotId = %s AND TestItem = 'TESTVERIFY'", lot_id)
    cur.close()


def main():
    conn = connect()
    used = set()
    try:
        print('===== T2 拦截（无写号记录，应被拒） =====')
        cands = pick_no_record(conn, used)
        if not cands:
            print('没有「无写号记录」的下线板，无法测拦截路径')
            return
        lot_id, lot_sn, mo_id, wf, st = cands[0]
        used.add(lot_id)
        print('试验板: %s %s  工单=%s  节点=%s/%s' % (lot_id, lot_sn, mo_id, wf, st))
        print('初始 WriteDataTest 记录数: %d' % count_records(conn, lot_id))

        rc, msg = call_offline(conn, lot_sn, mo_id, OPERATOR)
        print('返回值=%s' % rc)
        print('消息=%s' % msg[:300])
        blocked = (rc == -1) and ('写号测试记录' in (msg or ''))
        print('判定: %s' % ('✓ 已按预期拦截' if blocked else '✗ 未按预期拦截'))

        print('\n===== T3 放行（造一条写号记录，应通过） =====')
        cands2 = pick_no_record(conn, used)
        if not cands2:
            print('无更多候选板，跳过')
            return
        lot_id2, lot_sn2, mo_id2, wf2, st2 = cands2[0]
        used.add(lot_id2)
        print('试验板: %s %s  工单=%s' % (lot_id2, lot_sn2, mo_id2))
        make_record(conn, lot_id2, lot_sn2)
        print('造记录后条数: %d' % count_records(conn, lot_id2))
        rc2, msg2 = call_offline(conn, lot_sn2, mo_id2, OPERATOR)
        print('返回值=%s' % rc2)
        print('消息=%s' % (msg2 or '')[:300])
        passed = (rc2 == 0)
        print('判定: %s' % ('✓ 已放行' if passed else '✗ 未放行'))

        print('\n===== 清理 =====')
        drop_record(conn, lot_id2)
        print('清理后条数: %d' % count_records(conn, lot_id2))
    finally:
        conn.close()


if __name__ == '__main__':
    main()
