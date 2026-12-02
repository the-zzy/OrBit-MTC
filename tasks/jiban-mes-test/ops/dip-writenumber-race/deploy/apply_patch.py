# -*- coding: utf-8 -*-
"""
给 Txn_DIPOffLineScan 插入「写号测试记录存在性」校验。

做法：从库里取当前过程原文，做定点插入（唯一锚点），生成 ALTER 脚本后执行。
不做任何重写，避免与原过程正文产生偏差。

用法（测试库）：
    .venv/Scripts/python.exe -I tasks/jiban-mes-test/ops/dip-writenumber-race/deploy/apply_patch.py --source jiban-mes-test
    .venv/Scripts/python.exe -I tasks/jiban-mes-test/ops/dip-writenumber-race/deploy/apply_patch.py --source jiban-mes-test --dry-run
"""
import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
sys.path.insert(0, str(ROOT / 'scripts'))

import pymssql  # noqa: E402
from secret_env import load_env  # noqa: E402

PROC = 'Txn_DIPOffLineScan'

# 唯一锚点：原过程 L453-461 的「重复扫描！已过本节点」检查结束处（正则，兼容 CRLF/制表符）
import re

ANCHOR_RE = re.compile(
    r"(\t--\s*获取 Lot 规程名称\r?\n)"
    r"(    SELECT\s+@LotSpecificationName = SpecificationRoot\.SpecificationName)"
)

PATCH_BODY = """
\t-- ============================================================
\t-- 写号测试记录存在性校验（2026-12-02 新增）
\t--   目的：防止跳站后无写号测试记录直接下线
\t--   条件：当前流程中本节点的上一站是 DIP 写号(SPE10000024M) 时才校验
\t--         （58 个 DIP 下线节点里仅 13 个上一站是写号，其余 45 个不经过写号）
\t--   动作：WriteDataTest 中查不到该 LotId 的写号测试记录 -> 拒绝下线
\t-- ============================================================
    IF EXISTS ( SELECT  1
                FROM    dbo.WorkflowPath wp WITH ( NOLOCK )
\t\t\t\t\t\tINNER JOIN dbo.WorkflowStep ws WITH ( NOLOCK )
\t\t\t\t\t\t\t\tON ws.WorkflowStepId = wp.WorkflowStepId
                WHERE   wp.WorkflowId = @LotWorkflowId
\t\t\t\t\t\tAND wp.ToWorkflowStepId = @LotWorkflowStepId
\t\t\t\t\t\tAND wp.IsDefaultWorkflowPath = 1
\t\t\t\t\t\tAND RTRIM(ws.SpecificationId) = 'SPE10000024M' )
    BEGIN
        IF NOT EXISTS ( SELECT  1
                        FROM    dbo.WriteDataTest WITH ( NOLOCK )
                        WHERE   LotId = @LotId )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}产品批号 [' + @LotSN + '] 没有写号测试记录，不允许下线!';
            SET @I_ExceptionFieldName = 'LotSN';
            SELECT  '' AS LotSN, '' AS ItemValue, 'error.png' AS WarnImage;
            RETURN -1;
        END;
    END;
"""


def connect(source):
    cfg = load_env(source)
    catalog = {}
    for line in (ROOT / 'db' / 'catalog' / source).read_text(encoding='utf-8').splitlines():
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


def get_definition(conn):
    cur = conn.cursor()
    cur.execute("SELECT definition FROM sys.sql_modules WHERE object_id = OBJECT_ID(%s)", ('dbo.' + PROC,))
    row = cur.fetchone()
    cur.close()
    if not row or not row[0]:
        raise SystemExit('取不到过程定义：' + PROC)
    return row[0]


def build(defi):
    """把 CREATE 改成 ALTER，并在锚点处插入校验块。"""
    if '写号测试记录存在性校验' in defi:
        raise SystemExit('过程已含该校验块，勿重复执行')
    matches = list(ANCHOR_RE.finditer(defi))
    if len(matches) != 1:
        raise SystemExit('锚点命中 %d 次（应为 1 次），中止' % len(matches))
    m = matches[0]
    # 在「获取 Lot 规程名称」注释之前插入校验块
    new = defi[:m.start(1)] + PATCH_BODY.lstrip('\n') + '\r\n' + defi[m.start(1):]
    # CREATE PROCEDURE → ALTER PROCEDURE
    new2, n = re.subn(r'(?i)CREATE\s+PROCEDURE', 'ALTER PROCEDURE', new, count=1)
    if n != 1:
        raise SystemExit('未找到 CREATE PROCEDURE')
    return new2


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--source', default='jiban-mes-test')
    ap.add_argument('--dry-run', action='store_true', help='只生成脚本，不执行')
    args = ap.parse_args()

    conn = connect(args.source)
    try:
        defi = get_definition(conn)
        patched = build(defi)
        out = ROOT / 'var' / ('Txn_DIPOffLineScan_%s_patched.sql' % args.source)
        out.write_text(patched, encoding='utf-8')
        print('原过程 %d 字符 -> 改后 %d 字符' % (len(defi), len(patched)))
        print('已生成: %s' % out)

        if args.dry_run:
            print('--dry-run，未执行')
            return

        # 备份
        cur = conn.cursor()
        cur.execute("IF OBJECT_ID('dbo.%s_bak_20261202') IS NULL "
                    "EXEC ('SELECT * INTO dbo.%s_bak_20261202 FROM sys.sql_modules WHERE object_id = OBJECT_ID(''dbo.%s'')')"
                    % (PROC, PROC, PROC))
        cur.close()
        print('备份完成: dbo.%s_bak_20261202' % PROC)

        cur = conn.cursor()
        cur.execute(patched)
        cur.close()
        print('ALTER 执行完成')

        # 回读校验
        new_defi = get_definition(conn)
        assert '写号测试记录存在性校验' in new_defi, '回读未找到新增块'
        assert new_defi.count('WriteDataTest') == 2, 'WriteDataTest 引用次数异常: %d' % new_defi.count('WriteDataTest')
        print('回读校验通过：新增块已生效，WriteDataTest 引用 2 处')
        print('原定义备份: var/procs/%s/%s.sql' % (args.source, PROC))
    finally:
        conn.close()


if __name__ == '__main__':
    main()
