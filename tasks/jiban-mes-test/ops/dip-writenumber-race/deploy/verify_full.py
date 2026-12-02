# -*- coding: utf-8 -*-
"""
测试环境验证：DIP 下线「写号测试记录存在性」校验

一次连接跑完，避免多次往返。测试前先备好数据，测完清理。

用例：
  T1 逻辑判定   —— 「上一站是写号」判定正确（13 个节点）
  T2 拦截       —— 有写号记录但板未写号（无 WriteDataTest）→ 应被拒
  T3 放行       —— 同一板补上 WriteDataTest → 应通过
  T4 不误拦     —— 「上一站不是写号」的板 → 校验不应触发
  T5 清理       —— 删掉测试造的记录

用法：
    .venv/Scripts/python.exe -I tasks/jiban-mes-test/ops/dip-writenumber-race/deploy/verify_full.py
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
OPERATOR = '1000012'
WRITE_SPEC = 'SPE10000024M'
OFFLINE_SPEC = 'SPE10000019G'

ok_all = True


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


def q(cur, sql, args=None):
    cur.execute(sql, args) if args else cur.execute(sql)
    return cur.fetchall()


def call_offline(cur, lot_sn, mo_id, item_value, collect_str):
    """调 Txn_DIPOffLineScan，跨结果集取最后一条 (rc, msg)"""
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
        @ItemValue = %s,
        @CollectStr = %s;
    SELECT @rc AS rc, @msg AS msg;
    """
    cur.execute(sql, (mo_id, OPERATOR, lot_sn, item_value, collect_str))
    while cur.description is None or not any(d[0] == 'rc' for d in cur.description):
        if not cur.nextset():
            break
    row = cur.fetchone() if cur.description else None
    return (row[0], (row[1] or '')) if row else (None, '')


def main():
    global ok_all
    conn = connect()
    cur = conn.cursor()

    # ---------- T1 逻辑判定 ----------
    print('===== T1 逻辑判定 =====')
    r = q(cur, """
        SELECT COUNT(DISTINCT wp.ToWorkflowStepId)
        FROM dbo.WorkflowPath wp
        INNER JOIN dbo.WorkflowStep ws ON ws.WorkflowStepId = wp.WorkflowStepId
        WHERE wp.IsDefaultWorkflowPath = 1 AND RTRIM(ws.SpecificationId) = %s
    """, (WRITE_SPEC,))[0][0]
    print('  上一站是写号的下线节点数: %s（正式库实测 13）' % r)

    # 找「上一站是写号 + 无写号记录 + 有采集项配置」的板
    # 分两步：先从小表 Product_CollectSetting 拿到候选产品，再用产品驱动 Lot 索引 seek，
    # 避免对 1.4 亿行 Lot 做 NOT EXISTS + 大排序把 tempdb 撑爆
    prods = q(cur, """
        SELECT pcs.ProductId, MIN(RTRIM(ci.CollectItemName)) AS Item
        FROM dbo.Product_CollectSetting pcs
        INNER JOIN dbo.CollectItem ci ON ci.CollectItemId = pcs.CollectItemId
        WHERE RTRIM(pcs.SpecificationId) = %s AND RTRIM(ci.CollectItemName) <> 'NULL'
        GROUP BY pcs.ProductId
    """, (OFFLINE_SPEC,))
    print('  有采集项配置的产品数: %d' % len(prods))
    prod_ids = [p[0] for p in prods]

    # 这些产品对应的「上一站是写号」的下线节点
    write_steps = q(cur, """
        SELECT DISTINCT wp.WorkflowId, wp.ToWorkflowStepId
        FROM dbo.WorkflowPath wp
        INNER JOIN dbo.WorkflowStep ws ON ws.WorkflowStepId = wp.WorkflowStepId
        WHERE wp.IsDefaultWorkflowPath = 1 AND RTRIM(ws.SpecificationId) = %s
    """, (WRITE_SPEC,))
    print('  上一站是写号的下线节点数: %d' % len(write_steps))

    cand = []
    for wf, st in write_steps:
        if not cand:
            break
        plist = ','.join(['%s'] * len(prod_ids))
        rows = q(cur, """
            SELECT TOP 3 l.LotId, l.LotSN, RTRIM(l.MOId) AS MOId, RTRIM(l.ProductId) AS ProductId,
                   RTRIM(l.WorkflowId) AS wf, RTRIM(l.WorkflowStepId) AS st
            FROM dbo.Lot l WITH (INDEX(IX_MOId_WorkflowId_WorkflowStepId))
            INNER JOIN dbo.MO m ON m.MOId = l.MOId
            INNER JOIN dbo.ProductRoot mr ON mr.DefaultProductId = m.ProductId
            WHERE l.WorkflowId = %s AND l.WorkflowStepId = %s AND l.LotStatus = '1'
              AND l.ProductId IN (%s)
              AND SUBSTRING(l.LotSN, 1, CHARINDEX('/', l.LotSN) - 1) = mr.ProductName
            ORDER BY l.LotId
        """ % ('%s', '%s', plist), [wf, st] + prod_ids)
        for r in rows:
            # 再单独查是否有写号记录（走 LotId 索引，不做大表 join）
            n = q(cur, "SELECT COUNT(*) FROM dbo.WriteDataTest WITH (INDEX(IX_WriteDataTestLotid)) WHERE LotId = %s", (r[0],))[0][0]
            if n == 0:
                cand.append(r)

    if not cand:
        print('  [跳过] 找不到「有采集项配置 + 上一站是写号 + 无写号记录」的板')
        conn.close()
        return
    lot_id, lot_sn, mo_id, pid, wf, st, item = cand[0]
    print('  试验板: %s %s 工单=%s 流程=%s 节点=%s 采集项=%s' % (lot_id, lot_sn, mo_id, wf, st, item))

    # 备数据：先不造写号记录
    n = q(cur, "SELECT COUNT(*) FROM dbo.WriteDataTest WITH (INDEX(IX_WriteDataTestLotid)) WHERE LotId = %s", (lot_id,))[0][0]
    print('  初始 WriteDataTest 记录数: %d' % n)

    # ---------- T2 拦截 ----------
    print('\n===== T2 拦截（无写号记录，应被拒） =====')
    rc, msg = call_offline(cur, lot_sn, mo_id, item, '')
    print('  返回值=%s' % rc)
    print('  消息=%s' % msg[:250])
    blocked = (rc == -1) and ('写号测试记录' in msg)
    print('  判定: %s' % ('PASS 已按预期拦截' if blocked else 'FAIL 未按预期拦截'))
    if not blocked:
        ok_all = False

    # ---------- T3 放行 ----------
    print('\n===== T3 放行（补上写号记录，应通过） =====')
    cur.execute("""
        INSERT INTO dbo.WriteDataTest (LotId, LotSN, WriteDate, CreateDate, TestItem, WriteResult)
        VALUES (%s, %s, '', GETDATE(), 'TESTVERIFY', 'TESTVERIFY')
    """, (lot_id, lot_sn))
    n = q(cur, "SELECT COUNT(*) FROM dbo.WriteDataTest WITH (INDEX(IX_WriteDataTestLotid)) WHERE LotId = %s", (lot_id,))[0][0]
    print('  造记录后条数: %d' % n)
    rc2, msg2 = call_offline(cur, lot_sn, mo_id, item, '')
    print('  返回值=%s' % rc2)
    print('  消息=%s' % (msg2 or '')[:250])
    passed = (rc2 == 0)
    print('  判定: %s' % ('PASS 已放行' if passed else 'FAIL 未放行'))
    if not passed:
        ok_all = False

    # ---------- T4 不误拦：上一站不是写号的板 ----------
    print('\n===== T4 不误拦（上一站不是写号） =====')
    cand2 = q(cur, """
        WITH cfg AS (
            SELECT pcs.ProductId, MIN(RTRIM(ci.CollectItemName)) AS Item
            FROM dbo.Product_CollectSetting pcs
            INNER JOIN dbo.CollectItem ci ON ci.CollectItemId = pcs.CollectItemId
            WHERE RTRIM(pcs.SpecificationId) = %s AND RTRIM(ci.CollectItemName) <> 'NULL'
            GROUP BY pcs.ProductId
        )
        SELECT TOP 3 l.LotId, l.LotSN, RTRIM(l.MOId) AS MOId, RTRIM(l.WorkflowId) AS wf,
               RTRIM(l.WorkflowStepId) AS st, c.Item
        FROM dbo.Lot l WITH (INDEX(IX_MOId_WorkflowId_WorkflowStepId))
        INNER JOIN dbo.MO m ON m.MOId = l.MOId
        INNER JOIN dbo.ProductRoot mr ON mr.DefaultProductId = m.ProductId
        INNER JOIN cfg c ON c.ProductId = l.ProductId
        WHERE l.LotStatus = '1'
          AND NOT EXISTS (SELECT 1 FROM dbo.WorkflowPath wp
                          INNER JOIN dbo.WorkflowStep ws ON ws.WorkflowStepId = wp.WorkflowStepId
                          WHERE wp.WorkflowId = l.WorkflowId AND wp.ToWorkflowStepId = l.WorkflowStepId
                            AND wp.IsDefaultWorkflowPath = 1 AND RTRIM(ws.SpecificationId) = %s)
          AND SUBSTRING(l.LotSN, 1, CHARINDEX('/', l.LotSN) - 1) = mr.ProductName
        ORDER BY l.LotId
    """, (OFFLINE_SPEC, WRITE_SPEC))
    if not cand2:
        print('  [跳过] 找不到「上一站不是写号」且有采集项配置的板')
    else:
        for c2 in cand2:
            lot2, sn2, mo2, wf2, st2, item2 = c2
            n2 = q(cur, "SELECT COUNT(*) FROM dbo.WriteDataTest WITH (INDEX(IX_WriteDataTestLotid)) WHERE LotId = %s", (lot2,))[0][0]
            rc3, msg3 = call_offline(cur, sn2, mo2, item2, '')
            hit = '写号测试记录' in (msg3 or '')
            print('  %s %s 节点=%s/%s 写号记录=%d -> 返回%s %s'
                  % (lot2, sn2, wf2, st2, n2, rc3, ('【误拦!】' if hit else '【未触发校验，正确】')))
            print('    消息: %s' % (msg3 or '')[:150])
            if hit:
                ok_all = False

    # ---------- T5 清理 ----------
    print('\n===== T5 清理 =====')
    cur.execute("DELETE FROM dbo.WriteDataTest WHERE LotId = %s AND TestItem = 'TESTVERIFY'", (lot_id,))
    n = q(cur, "SELECT COUNT(*) FROM dbo.WriteDataTest WITH (INDEX(IX_WriteDataTestLotid)) WHERE LotId = %s", (lot_id,))[0][0]
    print('  清理后条数: %d' % n)

    # 试验板状态
    stt = q(cur, """
        SELECT RTRIM(l.WorkflowStepId), RTRIM(l.SpecificationId),
               (SELECT COUNT(*) FROM dbo.DataChain dc WITH (INDEX(idex_datachainlotid)) WHERE dc.LotId = l.LotId)
        FROM dbo.Lot l WHERE l.LotId = %s
    """, (lot_id,))[0]
    print('  试验板当前: 节点=%s 规格=%s 链行数=%s' % (stt[0], stt[1], stt[2]))

    cur.close()
    conn.close()
    print('\n===== 总判定: %s =====' % ('全部通过' if ok_all else '有未通过项'))


if __name__ == '__main__':
    main()
