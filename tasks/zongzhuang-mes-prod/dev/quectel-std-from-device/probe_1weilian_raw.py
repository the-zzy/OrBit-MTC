#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""探测易维联网关返回的设备记录里有没有「设备自设的温湿度上下限」字段（只读）。

背景
----
总装移远链路（`APIBP_QuectelEnvPull`）的 dmData 里带 id=8/9/10/11 = 温度上限/下限、湿度上限/下限，
所以标准值可以改成取设备设定。基板走的是易维联链路（`APIBP_1weilianRealTimePull`），
返回体按字段名给值、过程里只解析了 temperature/humidity 等 —— 需要确认原始 JSON 里
到底有没有上下限字段，有才能同样改成"取设备设定的"。

用法
----
    .venv/Scripts/python.exe -I -X utf8 probe_1weilian_raw.py --env jiban-mes-prod
"""

import argparse
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
sys.path.insert(0, str(ROOT / "scripts"))
from secret_env import load_env  # noqa: E402

import httpx  # noqa: E402
import pymssql  # noqa: E402


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--env", default="jiban-mes-prod")
    ap.add_argument("--db", default="OrBitXIZC")
    ap.add_argument("--rows", type=int, default=3)
    args = ap.parse_args()

    cfg = load_env(args.env)
    conn = pymssql.connect(server=cfg["DB_HOST"], port=int(cfg.get("DB_PORT") or 1433),
                            user=cfg["DB_USER"], password=cfg["DB_PASSWORD"], database=args.db)
    try:
        cur = conn.cursor(as_dict=True)
        cur.execute("SELECT ParameterName, ISNULL(ParameterValue, N'') AS pv FROM dbo.SysParameter "
                    "WHERE ParameterName IN (N'[TH Monitor GatewayUrl]', N'[TH Monitor ClientId]')")
        p = {r["ParameterName"]: r["pv"].strip() for r in cur.fetchall()}
        cur.close()
    finally:
        conn.close()

    url = p.get("[TH Monitor GatewayUrl]", "")
    client_id = p.get("[TH Monitor ClientId]", "")
    if not url or not client_id:
        print("缺 SysParameter 配置")
        return 2
    login_url = url[:url.index("/api/")] + "/api/rest/core/auth/login"

    with httpx.Client(timeout=30.0, verify=False) as c:
        r = c.post(login_url, json={"userName": "admin01", "password": "Admin_01"})
        r.raise_for_status()
        token = r.json().get("identitytoken")
        if not token:
            print("登录失败", r.text[:200])
            return 3
        variants = [
            ("POST", url, {"clientId": client_id, "page": 0, "rows": args.rows}),
            ("POST", url + "/", {"clientId": client_id, "page": 0, "rows": args.rows}),
            ("POST", url.replace("https://", "http://"), {"clientId": client_id, "page": 0, "rows": args.rows}),
            ("GET", url, None),
        ]
        js = None
        for meth, u, body in variants:
            try:
                rr = c.request(meth, u, json=body, headers={"identitytoken": token})
                print("试 %s %s -> %s" % (meth, u, rr.status_code))
                if rr.status_code == 200 and rr.text.strip().startswith("{"):
                    js = rr.json()
                    break
            except Exception as e:
                print("试 %s %s -> 异常 %s" % (meth, u, type(e).__name__))
        if js is None:
            print("所有变体都没拿到 JSON")
            return 4

    lst = ((js.get("data") or {}).get("data") or {}).get("dataList") or []
    print("记录数：", len(lst))
    for rec in lst[:2]:
        print("---- 一条设备记录的全部字段 ----")
        for k, v in rec.items():
            print("   %-22s = %s" % (k, v))
    return 0


if __name__ == "__main__":
    sys.exit(main())
