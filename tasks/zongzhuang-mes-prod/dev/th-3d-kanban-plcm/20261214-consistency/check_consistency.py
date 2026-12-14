#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""核对基板 / 总装两个 3D 温湿度看板（WebAPI_THKanbanFlash）的取数是否一致。

背景
----
两个库各有同名过程 `dbo.WebAPI_THKanbanFlash`，取数方向相反：
  - 基板看板：二层读**基板本库**，其余楼层（-2/-1/1/3/4/5/7）**跨实例读总装**；
  - 总装看板：二层**跨实例读基板**，其余楼层读**总装本库**。
过程代码（除这 8 处取数源外）逐字相同，但读取路径不同 ⇒ 跨实例那半边
可能因为时延/失败而与本地读到的结果不一致。

本脚本按两个看板各自的真实访问路径（本地 vs 跨实例）取房间集合与最新一条温湿度，
逐房间比对并打印差异。只读，不写库，不打印凭据。

用法
----
    .venv/Scripts/python.exe -I -X utf8 check_consistency.py
"""

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[4]
sys.path.insert(0, str(ROOT / "scripts"))
from secret_env import load_env  # noqa: E402

import pymssql  # noqa: E402

# 每个过程里的设计格数与左翼格数（照抄 WebAPI_THKanbanFlash）
DESIGN_N = {-2: 2, -1: 6, 1: 3, 2: 12, 3: 6, 4: 6, 5: 6, 7: 2}
LC = {-2: 1, -1: 2, 1: 1, 2: 6, 3: 3, 4: 3, 5: 3, 7: 1}
JB_MAX = 13          # 二层挂点上限（两层都是 13）
TV_FLOORS = (-2, -1, 1, 3, 4, 5, 7)


LATEST = ("SELECT RTRIM(SN) AS sn, RecordDate AS rd, temperature AS t, humidity AS h, "
          "StdTemperature AS std FROM (SELECT RTRIM(SN) AS sn, RecordDate, temperature, humidity, "
          "StdTemperature, ROW_NUMBER() OVER (PARTITION BY RTRIM(SN) ORDER BY RecordDate DESC) AS rn "
          "FROM %s) x WHERE x.rn = 1")


def conn(env):
    cfg = load_env(env)
    return pymssql.connect(server=cfg["DB_HOST"], port=int(cfg.get("DB_PORT") or 1433),
                            user=cfg["DB_USER"], password=cfg["DB_PASSWORD"], database="OrBitXIZC")


def q(c, sql, args=()):
    cur = c.cursor(as_dict=True)
    cur.execute(sql, args)
    rows = cur.fetchall()
    cur.close()
    return rows


def rooms(c, dev_sql, data_sql):
    """按看板规则取房间集合（floor/pos/房间名/SN）与最新一条温湿度。"""
    dev_rows = q(c, dev_sql)
    data = {r["sn"]: r for r in q(c, data_sql)}
    out = {}
    for r in dev_rows:
        if r["pos"] < 1:
            continue
        n = JB_MAX if r["floor"] == 2 else DESIGN_N.get(r["floor"])
        if n is None or not (1 <= r["pos"] <= n):
            continue
        key = (r["floor"], r["pos"])
        if key in out:      # 同层同号只挂第一个（ROW_NUMBER ... ORDER BY sn）
            continue
        d = data.get(r["sn"])
        out[key] = {
            "room": (r["loc"] or "").strip(),
            "sn": r["sn"],
            "last": d["rd"] if d else None,
            "T": d["t"] if d else None,
            "H": d["h"] if d else None,
            "std": (d["std"] if d else None),
        }
    return out


def main():
    jb = conn("jiban-mes-prod")
    zz = conn("zongzhuang-mes-prod")
    try:
        # —— 基板看板：二层本地，其余跨实例读总装 ——
        jb_dev = ("SELECT Floor AS floor, LocationNo AS pos, LTRIM(RTRIM(Location)) AS loc, RTRIM(SN) AS sn "
                  "FROM dbo.TemperatureDevice WHERE IsActivity=1 AND IsCancel=0 AND Floor=2 "
                  "AND LocationNo BETWEEN 1 AND %d" % JB_MAX)
        jb_tv_dev = ("SELECT Floor AS floor, LocationNo AS pos, LTRIM(RTRIM(Location)) AS loc, RTRIM(SN) AS sn "
                     "FROM [172.16.8.31].OrBitXIZC.dbo.TemperatureDevice WHERE IsActivity=1 AND IsCancel=0 "
                     "AND Floor IN (-2,-1,1,3,4,5,7)")
        jb_data = LATEST % "dbo.TemperatureDeviceData"
        jb_tv_data = LATEST % "[172.16.8.31].OrBitXIZC.dbo.TemperatureDeviceData"

        board_jb = {}
        board_jb.update(rooms(jb, jb_dev, jb_data))
        board_jb.update(rooms(jb, jb_tv_dev, jb_tv_data))

        # —— 总装看板：二层跨实例读基板，其余本地 ——
        zz_dev = ("SELECT Floor AS floor, LocationNo AS pos, LTRIM(RTRIM(Location)) AS loc, RTRIM(SN) AS sn "
                  "FROM dbo.TemperatureDevice WHERE IsActivity=1 AND IsCancel=0 "
                  "AND Floor IN (-2,-1,1,3,4,5,7)")
        zz_jb_dev = ("SELECT Floor AS floor, LocationNo AS pos, LTRIM(RTRIM(Location)) AS loc, RTRIM(SN) AS sn "
                     "FROM [172.16.9.111].OrBitXIZC.dbo.TemperatureDevice WHERE IsActivity=1 AND IsCancel=0 "
                     "AND Floor=2 AND LocationNo BETWEEN 1 AND %d" % JB_MAX)
        zz_data = LATEST % "dbo.TemperatureDeviceData"
        zz_jb_data = LATEST % "[172.16.9.111].OrBitXIZC.dbo.TemperatureDeviceData"

        board_zz = {}
        board_zz.update(rooms(zz, zz_dev, zz_data))
        board_zz.update(rooms(zz, zz_jb_dev, zz_jb_data))
    finally:
        jb.close()
        zz.close()

    print("基板看板房间数：", len(board_jb), " 总装看板房间数：", len(board_zz))

    only_jb = sorted(set(board_jb) - set(board_zz))
    only_zz = sorted(set(board_zz) - set(board_jb))
    both = sorted(set(board_jb) & set(board_zz))
    diff = []
    for k in both:
        a, b = board_jb[k], board_zz[k]
        if a["sn"] != b["sn"] or a["room"] != b["room"] or a["last"] != b["last"]:
            diff.append((k, a, b))

    print("只在基板看板的房间：", only_jb)
    print("只在总装看板的房间：", only_zz)
    print("两边都有的房间数：", len(both), " 其中 SN/房间名/最新数据不一致的：", len(diff))
    for k, a, b in diff:
        print("  差异 %s\n    基板：%s %s last=%s\n    总装：%s %s last=%s"
              % (k, a["room"], a["sn"], a["last"], b["room"], b["sn"], b["last"]))

    # 掉线口径：最新一条日期早于今天 → 'noday'
    import datetime
    today = datetime.date.today()
    def off(d):
        return [k for k, v in d.items() if v["last"] is None or v["last"].date() < today]
    print("按今日口径判掉线 —— 基板：", len(off(board_jb)), " 总装：", len(off(board_zz)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
