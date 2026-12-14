#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""在总装正式库现网正文基础上，生成「标准值取设备设定」的发布脚本 + 回滚脚本。

输入：current/APIBP_QuectelEnvPull.prod.sql（pull_prod_proc.py 从正式库拉下来的现网正文）
输出：deploy/APIBP_QuectelEnvPull.std-from-device.sql
      rollback/APIBP_QuectelEnvPull.std-from-device.rollback.sql

改动三处（其余逐字不动）：
  1) @Src 表加 4 列：TempHi / TempLo / HumHi / HumLo（物模型 id=8/9/10/11）
  2) 帧解析多取 4 个 id
  3) 落库时 StdTemperature / StdHumidity 由写死值改为设备值（取不到才回落写死值）

用法
----
    .venv/Scripts/python.exe -I -X utf8 build_deploy.py
"""

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
BASE = HERE / "current" / "APIBP_QuectelEnvPull.prod.sql"

NEW_HEADER = """-- =====================================================================
-- 总装移远（quectel）温湿度：标准值改取设备设定，不再写死
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 对象：dbo.APIBP_QuectelEnvPull
--
-- 背景：过程落库时把 StdTemperature / StdHumidity 写死成 '18-28℃' / '40-70%'，
--   而设备（移远 App）每一帧都上报自己设的上下限 —— 2026-12-11 实测 dmData：
--     id=8 温度上限 25 / id=9 温度下限 19 / id=10 湿度上限 75 / id=11 湿度下限 45
--   （与设备 App 配置逐项对上）。写死值与设备设定不一致 ⇒ 看板预警判定和
--   设备自己的告警对不上（如「光学模切车间」湿度 71~73% 被判预警，设备上限是 75）。
--
-- 改动（现网正文 26579 基础上，三处）：
--   1) @Src 表加 4 列：TempHi / TempLo / HumHi / HumLo
--   2) 帧解析多取 id=8/9/10/11（与现有 id=1/2/13/15 同写法）
--   3) 落库时拼标准值：'下限-上限℃' / '下限-上限%'；
--      设备没报上下限（或数值非法）时回落到原来的 '18-28℃' / '40-70%'，看板行为不变
--      下限 < 0 时分隔符用 '~'（看板解析先找 '~' 再找 '-'，负值才不会切错）
--
-- 其余逻辑、参数签名、返回码、告警状态链（6.5 段）一律不动。
-- 回滚：rollback/APIBP_QuectelEnvPull.std-from-device.rollback.sql（= 现网原文改 ALTER）
-- =====================================================================
"""

ROLLBACK_HEADER = """-- =====================================================================
-- 回滚：APIBP_QuectelEnvPull 标准值改取设备设定 → 恢复为现网原文（写死 18-28℃ / 40-70%）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
-- 正文 = 2026-12-11 发布前的现网原文（sys.sql_modules，长度 26579，modify_date 2026-12-10 19:10:16）
-- =====================================================================
"""

REPLACEMENTS = [
    # 1) @Src 加 4 列
    (
        """        TempAlarm   VARCHAR(5)    NULL,
        HumAlarm    VARCHAR(5)    NULL,
""",
        """        TempAlarm   VARCHAR(5)    NULL,
        HumAlarm    VARCHAR(5)    NULL,
        -- 设备端自设的上下限（物模型 id=8 温度上限 / id=9 温度下限 /
        -- id=10 湿度上限 / id=11 湿度下限）：设备每帧都带，改成取这里而不是写死
        TempHi      NVARCHAR(20)  NULL,
        TempLo      NVARCHAR(20)  NULL,
        HumHi       NVARCHAR(20)  NULL,
        HumLo       NVARCHAR(20)  NULL,
""",
    ),
    # 2a) 帧解析：列名加 4 个
    (
        """                INSERT INTO @Src (SN, DeviceName, ProductKey, DeviceKey, Temperature, Humidity, TempAlarm, HumAlarm, RecordDate)""",
        """                INSERT INTO @Src (SN, DeviceName, ProductKey, DeviceKey, Temperature, Humidity, TempAlarm, HumAlarm, TempHi, TempLo, HumHi, HumLo, RecordDate)""",
    ),
    # 2b) 帧解析：多取 id=8/9/10/11
    (
        """                    (SELECT TOP 1 LEFT(JSON_VALUE(x.[value], '$.value'), 5) FROM OPENJSON(j.dmData) x WHERE JSON_VALUE(x.[value], '$.id') = '15'),
""",
        """                    (SELECT TOP 1 LEFT(JSON_VALUE(x.[value], '$.value'), 5) FROM OPENJSON(j.dmData) x WHERE JSON_VALUE(x.[value], '$.id') = '15'),
                    -- 设备自设的上下限（2026-12-11 实测：8 温度上限 / 9 温度下限 / 10 湿度上限 / 11 湿度下限）
                    (SELECT TOP 1 LEFT(JSON_VALUE(x.[value], '$.value'), 20) FROM OPENJSON(j.dmData) x WHERE JSON_VALUE(x.[value], '$.id') = '8'),
                    (SELECT TOP 1 LEFT(JSON_VALUE(x.[value], '$.value'), 20) FROM OPENJSON(j.dmData) x WHERE JSON_VALUE(x.[value], '$.id') = '9'),
                    (SELECT TOP 1 LEFT(JSON_VALUE(x.[value], '$.value'), 20) FROM OPENJSON(j.dmData) x WHERE JSON_VALUE(x.[value], '$.id') = '10'),
                    (SELECT TOP 1 LEFT(JSON_VALUE(x.[value], '$.value'), 20) FROM OPENJSON(j.dmData) x WHERE JSON_VALUE(x.[value], '$.id') = '11'),
""",
    ),
    # 3a) 内层查询：格式化上下限文本
    (
        """        FROM (
            SELECT s.*, ROW_NUMBER() OVER (PARTITION BY s.SN, s.RecordDate ORDER BY s.RowNo) AS rn
            FROM @Src s
""",
        """        FROM (
            SELECT s.*,
                   f.TempLoTxt, f.TempHiTxt, f.HumLoTxt, f.HumHiTxt,
                   ROW_NUMBER() OVER (PARTITION BY s.SN, s.RecordDate ORDER BY s.RowNo) AS rn
            FROM @Src s
            CROSS APPLY (SELECT
                    -- 上下限文本：整数去掉小数尾巴（'25.0' → '25'），其余原样
                    CASE WHEN TRY_CONVERT(DECIMAL(18,4), s.TempLo) IS NOT NULL
                          AND TRY_CONVERT(DECIMAL(18,4), s.TempLo) = FLOOR(TRY_CONVERT(DECIMAL(18,4), s.TempLo))
                         THEN CONVERT(NVARCHAR(20), CONVERT(INT, TRY_CONVERT(DECIMAL(18,4), s.TempLo)))
                         ELSE CONVERT(NVARCHAR(20), TRY_CONVERT(DECIMAL(18,4), s.TempLo)) END AS TempLoTxt,
                    CASE WHEN TRY_CONVERT(DECIMAL(18,4), s.TempHi) IS NOT NULL
                          AND TRY_CONVERT(DECIMAL(18,4), s.TempHi) = FLOOR(TRY_CONVERT(DECIMAL(18,4), s.TempHi))
                         THEN CONVERT(NVARCHAR(20), CONVERT(INT, TRY_CONVERT(DECIMAL(18,4), s.TempHi)))
                         ELSE CONVERT(NVARCHAR(20), TRY_CONVERT(DECIMAL(18,4), s.TempHi)) END AS TempHiTxt,
                    CASE WHEN TRY_CONVERT(DECIMAL(18,4), s.HumLo) IS NOT NULL
                          AND TRY_CONVERT(DECIMAL(18,4), s.HumLo) = FLOOR(TRY_CONVERT(DECIMAL(18,4), s.HumLo))
                         THEN CONVERT(NVARCHAR(20), CONVERT(INT, TRY_CONVERT(DECIMAL(18,4), s.HumLo)))
                         ELSE CONVERT(NVARCHAR(20), TRY_CONVERT(DECIMAL(18,4), s.HumLo)) END AS HumLoTxt,
                    CASE WHEN TRY_CONVERT(DECIMAL(18,4), s.HumHi) IS NOT NULL
                          AND TRY_CONVERT(DECIMAL(18,4), s.HumHi) = FLOOR(TRY_CONVERT(DECIMAL(18,4), s.HumHi))
                         THEN CONVERT(NVARCHAR(20), CONVERT(INT, TRY_CONVERT(DECIMAL(18,4), s.HumHi)))
                         ELSE CONVERT(NVARCHAR(20), TRY_CONVERT(DECIMAL(18,4), s.HumHi)) END AS HumHiTxt
                 ) f
""",
    ),
    # 3b) 落库：标准值改设备设定
    (
        """            N'18-28℃',
            u.Temperature,
            N'40-70%',
""",
        """            -- 标准值取设备自设的上下限（id=8/9/10/11）；取不到或数值非法时回落到写死值
            CASE WHEN u.TempLoTxt IS NULL OR u.TempHiTxt IS NULL
                  OR TRY_CONVERT(DECIMAL(18,4), u.TempLoTxt) IS NULL
                  OR TRY_CONVERT(DECIMAL(18,4), u.TempHiTxt) IS NULL
                  OR TRY_CONVERT(DECIMAL(18,4), u.TempHiTxt) <= 0
                  OR TRY_CONVERT(DECIMAL(18,4), u.TempHiTxt) < TRY_CONVERT(DECIMAL(18,4), u.TempLoTxt)
                 THEN N'18-28℃'
                 ELSE u.TempLoTxt
                    + CASE WHEN TRY_CONVERT(DECIMAL(18,4), u.TempLoTxt) < 0 THEN N'~' ELSE N'-' END
                    + u.TempHiTxt + N'℃' END,
            u.Temperature,
            CASE WHEN u.HumLoTxt IS NULL OR u.HumHiTxt IS NULL
                  OR TRY_CONVERT(DECIMAL(18,4), u.HumLoTxt) IS NULL
                  OR TRY_CONVERT(DECIMAL(18,4), u.HumHiTxt) IS NULL
                  OR TRY_CONVERT(DECIMAL(18,4), u.HumHiTxt) <= 0
                  OR TRY_CONVERT(DECIMAL(18,4), u.HumHiTxt) < TRY_CONVERT(DECIMAL(18,4), u.HumLoTxt)
                 THEN N'40-70%'
                 ELSE u.HumLoTxt
                    + CASE WHEN TRY_CONVERT(DECIMAL(18,4), u.HumLoTxt) < 0 THEN N'~' ELSE N'-' END
                    + u.HumHiTxt + N'%' END,
""",
    ),
]


def main():
    base = BASE.read_text(encoding="utf-8")
    if base.count("CREATE PROCEDURE dbo.APIBP_QuectelEnvPull") != 1:
        print("基线里 CREATE PROCEDURE 出现次数异常")
        return 2

    body = base
    for old, new in REPLACEMENTS:
        n = body.count(old)
        if n != 1:
            print("锚点命中 %d 次，失败：\n%s" % (n, old[:120]))
            return 3
        body = body.replace(old, new)

    # 去掉基线自带的头部注释，套新头
    idx = body.index("CREATE PROCEDURE dbo.APIBP_QuectelEnvPull")
    body = body[idx:]
    deploy = NEW_HEADER + "ALTER PROCEDURE dbo.APIBP_QuectelEnvPull" + body[len("CREATE PROCEDURE dbo.APIBP_QuectelEnvPull"):]

    # 回滚 = 现网原文改 ALTER
    rb_base = base[base.index("CREATE PROCEDURE dbo.APIBP_QuectelEnvPull"):]
    rollback = ROLLBACK_HEADER + "ALTER PROCEDURE dbo.APIBP_QuectelEnvPull" + rb_base[len("CREATE PROCEDURE dbo.APIBP_QuectelEnvPull"):]

    dep_dir = HERE / "deploy"
    rb_dir = HERE / "rollback"
    dep_dir.mkdir(exist_ok=True)
    rb_dir.mkdir(exist_ok=True)
    (dep_dir / "APIBP_QuectelEnvPull.std-from-device.sql").write_text(deploy, encoding="utf-8")
    (rb_dir / "APIBP_QuectelEnvPull.std-from-device.rollback.sql").write_text(rollback, encoding="utf-8")
    print("deploy 长度：", len(deploy))
    print("rollback 长度：", len(rollback), "（现网正文 26579 + 头部注释）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
