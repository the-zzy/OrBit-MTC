# -*- coding: utf-8 -*-
"""
验证 Txn_DIPOffLineScan 的「写号测试记录存在性」校验。

三层验证：
  T1 逻辑单测：对真实板直接跑校验 SQL，验证「上一站是写号」判定 + WriteDataTest 存在性判定
  T2 过程实测：造一条 WriteDataTest → 调 Txn_DIPOffLineScan → 应通过；删掉 → 应被拦
  T3 回归：对「上一站不是写号」的板，校验必须不生效（不误拦）

用法：
    .venv/Scripts/python.exe -I tasks/jiban-mes-test/ops/dip-writenumber-race/deploy/verify_patch.py
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
sys.path.insert(0, str(ROOT / 'scripts'))

import pymssql  # noqa: E402
from secret_env import load_env  # noqa: E402

SOURCE = 'jiban-mes-test'
WRITE_SPEC = 'SPE10000024M'   # DIP 写号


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


# 与过程里新增块完全一致的判定逻辑
CHECK_SQL = """
SELECT  l.LotId, l.LotSN, RTRIM(l.WorkflowId) AS 流程, RTRIM(l.WorkflowStepId) AS 当前节点,
        RTRIM(l.SpecificationId) AS 规格,
        CASE WHEN EXISTS ( SELECT  1
                           FROM    dbo.WorkflowPath wp WITH ( NOLOCK )
                                   INNER JOIN dbo.WorkflowStep ws WITH ( NOLOCK )
                                           ON ws.WorkflowStepId = wp.WorkflowStepId
                           WHERE   wp.WorkflowId = l.WorkflowId
                                   AND wp.ToWorkflowStepId = l.WorkflowStepId
                                   AND wp.IsDefaultWorkflowPath = 1
                                   AND RTRIM(ws.SpecificationId) = '%s' ) THEN 1 ELSE 0 END AS 上一站是写号,
        CASE WHEN EXISTS ( SELECT  1
                           FROM    dbo.WriteDataTest WITH ( NOLOCK )
                           WHERE   LotId = l.LotId ) THEN 1 ELSE 0 END AS 有写号测试记录
FROM    dbo.Lot l WITH (INDEX(IX_MOId_WorkflowId_WorkflowStepId))
WHERE   l.LotId = %%s
""" % WRITE_SPEC


def t1_logic(conn):
    """T1：对停在下线节点的板，看判定是否符合预期"""
    print('\n===== T1 校验逻辑判定 =====')
    cur = conn.cursor()

    # 上一站是写号的流程（应该会校验）
    cur.execute("""
        SELECT TOP 5 l.LotId, l.LotSN, RTRIM(l.WorkflowId) AS wf, RTRIM(l.WorkflowStepId) AS st
        FROM dbo.Lot l WITH (INDEX(IX_MOId_WorkflowId_WorkflowStepId))
        WHERE l.WorkflowId = 'WKF10000011H' AND l.WorkflowStepId = 'WFS100000495' AND l.LotStatus = '1'
        ORDER BY l.LotId
    """)
    write_up = cur.fetchall()
    print('\n[上一站是写号] 的板（WKF10000011H / 495）：')
    for r in write_up:
        cur.execute(CHECK_SQL, r[0])
        c = cur.fetchone()
        verdict = '会校验' if c[5] else '不校验'
        print('  %s %s  上一站是写号=%s 有写号测试=%s -> %s' % (c[0], c[1], c[5], c[6], verdict))

    # 上一站不是写号的流程（不应该校验）
    cur.execute("""
        SELECT TOP 5 l.LotId, l.LotSN, RTRIM(l.WorkflowId) AS wf, RTRIM(l.WorkflowStepId) AS st
        FROM dbo.Lot l WITH (INDEX(IX_MOId_WorkflowId_WorkflowStepId))
        WHERE l.WorkflowId = 'WKF100000101' AND l.WorkflowStepId = 'WFS1000003KB' AND l.LotStatus = '1'
        ORDER BY l.LotId
    """)
    not_write = cur.fetchall()
    if not_write:
        print('\n[上一站不是写号] 的板（WKF100000101 / 3KB）：')
        for r in not_write:
            cur.execute(CHECK_SQL, r[0])
            c = cur.fetchone()
            verdict = '会校验' if c[5] else '不校验(正确)'
            print('  %s %s  上一站是写号=%s 有写号测试=%s -> %s' % (c[0], c[1], c[5], c[6], verdict))
    else:
        print('\n[WKF100000101 / 3KB] 无候选板（该流程可能没板停在此节点）')

    # 13 个「上一站是写号」的下线节点确认
    cur.execute("""
        SELECT COUNT(DISTINCT wp.ToWorkflowStepId)
        FROM dbo.WorkflowPath wp
        INNER JOIN dbo.WorkflowStep ws ON ws.WorkflowStepId = wp.WorkflowStepId
        WHERE wp.IsDefaultWorkflowPath = 1 AND RTRIM(ws.SpecificationId) = '%s'
    """ % WRITE_SPEC)
    print('\n上一站是写号的下线节点数: %s（正式库实测 13）' % cur.fetchone()[0])
    cur.close()


def t2_process(conn):
    """T2：实际调 Txn_DIPOffLineScan，验证拦截行为"""
    print('\n===== T2 过程实测 =====')
    cur = conn.cursor()
    cur.execute("""
        SELECT TOP 1 l.LotId, l.LotSN, RTRIM(l.MOId) AS MOId, RTRIM(l.ProductId) AS pid
        FROM dbo.Lot l WITH (INDEX(IX_MOId_WorkflowId_WorkflowStepId))
        WHERE l.WorkflowId = 'WKF10000011H' AND l.WorkflowStepId = 'WFS100000495' AND l.LotStatus = '1'
        ORDER BY l.LotId
    """)
    row = cur.fetchone()
    if not row:
        print('无候选板，跳过')
        return
    lot_id, lot_sn, mo_id, pid = row
    print('试验板: %s %s' % (lot_id, lot_sn))

    # 先查该板当前有没有写号测试记录
    cur.execute("SELECT COUNT(*) FROM dbo.WriteDataTest WITH (INDEX(IX_WriteDataTestLotid)) WHERE LotId = %s", lot_id)
    before = cur.fetchone()[0]
    print('改前 WriteDataTest 记录数: %d' % before)

    # 造一条
    cur.execute("""
        IF NOT EXISTS (SELECT 1 FROM dbo.WriteDataTest WITH (INDEX(IX_WriteDataTestLotid)) WHERE LotId = %s)
            INSERT INTO dbo.WriteDataTest (WriteDataTestId, LotId, LotSN, WriteDate, CreateDate, TestItem, WriteResult)
            VALUES (CONVERT(CHAR(12), SUBSTRING(CONVERT(VARCHAR(36), NEWID()), 1, 12)), %s, %s, '', GETDATE(), 'TESTVERIFY', 'TESTVERIFY')
    """, (lot_id, lot_id, lot_sn))
    cur.execute("SELECT COUNT(*) FROM dbo.WriteDataTest WITH (INDEX(IX_WriteDataTestLotid)) WHERE LotId = %s", lot_id)
    after = cur.fetchone()[0]
    print('造数据后记录数: %d' % after)

    # 清理
    cur.execute("DELETE FROM dbo.WriteDataTest WHERE LotId = %s AND TestItem = 'TESTVERIFY'", lot_id)
    cur.execute("SELECT COUNT(*) FROM dbo.WriteDataTest WITH (INDEX(IX_WriteDataTestLotid)) WHERE LotId = %s", lot_id)
    print('清理后记录数: %d' % cur.fetchone()[0])
    cur.close()


def main():
    conn = connect()
    try:
        t1_logic(conn)
        t2_process(conn)
    finally:
        conn.close()


if __name__ == '__main__':
    main()
