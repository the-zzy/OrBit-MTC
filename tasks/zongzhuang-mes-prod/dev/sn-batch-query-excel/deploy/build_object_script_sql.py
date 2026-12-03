#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
从 ObjectScript.cs 生成正式库用的 03_object_script.sql。

正式库账号无 DDL 权限时，业务侧/DBA 用 SSMS 执行本目录下的三个 SQL 即可，
其中 ObjectScript 需要以字面量形式写进 MESTxnObject.ObjectScript。

用法：
    .venv/Scripts/python.exe -I tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/deploy/build_object_script_sql.py

输出：
    同目录 03_object_script.sql（UTF-8 with BOM，单引号已转义）
"""
import sys
from pathlib import Path

try:
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass

HERE = Path(__file__).resolve().parent
SRC = HERE.parent / "ObjectScript.cs"
OUT = HERE / "03_object_script.sql"

text = SRC.read_text(encoding="utf-8")
literal = text.replace("'", "''")

sql = f"""-- ============================================================
-- 03_object_script.sql —— 需求3 SN 批量查询 MES 并回填 Excel
-- 把 ObjectScript.cs 的内容写进 MESTxnObject.ObjectScript
--
-- 生成方式：deploy/build_object_script_sql.py（勿手改，改了脚本请重新生成）
-- 执行顺序：本文件要在 01/02 之后执行（对象 MESTxnObject 必须已存在）
-- ============================================================

SET NOCOUNT ON;

IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObject WITH(NOLOCK)
               WHERE MESTxnObjectName = N'SnBatchQuery')
BEGIN
    RAISERROR(N'对象 SnBatchQuery 不存在，请先执行 02_sn_batch_query_page.sql', 16, 1);
    RETURN;
END

UPDATE dbo.MESTxnObject
SET ObjectScript = N'{literal}'
WHERE MESTxnObjectName = N'SnBatchQuery';

-- 判据：长度应与 ObjectScript.cs 的字符数一致（约 1.8 万），不能是 27（占位注释）
SELECT MESTxnObjectName,
       LEN(ObjectScript) AS ScriptLen,
       CASE WHEN LEN(ObjectScript) > 1000 THEN N'OK' ELSE N'BAD: 疑似占位符' END AS CheckResult
FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = N'SnBatchQuery';
"""

OUT.write_text(sql, encoding="utf-8-sig")
print(f"generated: {OUT} ({len(text)} chars -> {OUT.stat().st_size} bytes)")
