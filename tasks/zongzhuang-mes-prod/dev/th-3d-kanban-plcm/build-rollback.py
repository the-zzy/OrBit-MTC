"""生成第二批整体回滚脚本 sql/03-rollback-all.sql。

内容：
  批次 1  恢复 dbo.Interface_PLC_ValueSetAndGet 为发布前正式库定义（逐字）
  批次 2  删除本批新建的过程 dbo.APIBP_PLCEnvPull
  批次 3  删除本批写入的插件明细行（ClientId='PLC' 且 SN 在 5 台之列）
  批次 4  核对输出

运行：.venv/Scripts/python.exe -I -X utf8 build-rollback.py
"""
import pathlib

base = pathlib.Path(__file__).resolve().parent
prod = (base.parents[3] / 'var' / 'prod-interface-def.txt').read_text(encoding='utf-8')
esc = prod.replace("'", "''")

head = """-- =====================================================================
-- 第二批（取数过程 + 采集入口）整体回滚
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 回滚顺序：先恢复调用方（核心采集过程），再删对象，最后清本批写入的数据。
--
-- 批次 1：把 dbo.Interface_PLC_ValueSetAndGet 恢复为发布前定义
--   （逐字一致：发布前正式库定义，2026-12-08 只读导出）
-- 批次 2：删除本批新建的过程 dbo.APIBP_PLCEnvPull
-- 批次 3：删除本批写入的插件明细行
--   条件：ClientId='PLC' 且 sn 在 5 台 PLC 设备之列
--   （写库过程用的就是 ClientId='PLC'，与其它来源的 ClientId（p11zM5 等）不冲突）
-- 批次 4：核对输出（回滚后应全部为 0）
--
-- 注意：脚本内不开事务（由执行器统一管理）。
-- =====================================================================
SET NOCOUNT ON;

-- 批次 1：恢复核心采集过程
EXEC (N'
"""

tail = """
');

-- 批次 2：删除本批新建的过程
IF OBJECT_ID(N'dbo.APIBP_PLCEnvPull', N'P') IS NOT NULL
    DROP PROCEDURE dbo.APIBP_PLCEnvPull;

-- 批次 3：删除本批写入的插件明细行
DELETE FROM dbo.TemperatureDeviceData
WHERE  ClientId = 'PLC'
  AND  RTRIM(sn) IN ('3007667', 'SZ4F1M', 'SZ4F8-1M', 'SZ5F1M', 'SZ5F7M');
SELECT @@ROWCOUNT AS DeletedDetailRows;

-- 批次 4：核对输出（回滚后应全部为 0）
SELECT (SELECT COUNT(*) FROM dbo.TemperatureDeviceData
        WHERE ClientId = 'PLC'
          AND RTRIM(sn) IN ('3007667','SZ4F1M','SZ4F8-1M','SZ5F1M','SZ5F7M')) AS RemainingPlcDetailRows,
       (SELECT COUNT(*) FROM sys.objects
        WHERE object_id = OBJECT_ID('dbo.APIBP_PLCEnvPull')) AS RemainingPullProc,
       CASE WHEN OBJECT_DEFINITION(OBJECT_ID('dbo.Interface_PLC_ValueSetAndGet')) LIKE N'%PLCM-PLUGIN-INSERT-BEGIN%'
            THEN 1 ELSE 0 END AS InterfaceStillHasInsertBlock;
GO
"""

out = base / 'sql' / '03-rollback-all.sql'
out.write_text(head + esc + tail, encoding='utf-8')
t = out.read_text(encoding='utf-8')
print('written', len(t.encode('utf-8')), 'bytes; GO lines =',
      sum(1 for l in t.splitlines() if l.strip().upper() == 'GO'))
