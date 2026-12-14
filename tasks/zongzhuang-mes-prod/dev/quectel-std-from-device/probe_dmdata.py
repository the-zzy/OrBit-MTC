#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""探测移远(怀兴)网关设备帧 dmData 的 item id → 含义映射（只读，不落库、不打印凭据）。

用途
----
`APIBP_QuectelEnvPull` 现在把 `StdTemperature` / `StdHumidity` 写死成 '18-28℃' / '40-70%'，
而设备端（手机 App）可以自己设上下限。要改成"取设备设定的"，必须先知道
dmData 里哪几个 id 分别是 温度上限 / 温度下限 / 湿度上限 / 湿度下限。

做法
----
照抄 `dbo.APIBP_QuectelEnvPull` 的调用链：
  1) 怀兴 REST 登录 → identitytoken
  2) 移远 accessKey 换 access_token
  3) /quectel/history 取最近若干帧 → 打印每帧 dmData 的 id→value 对照

凭据：总装正式库 dbo.SysParameter 的 [TH Monitor *] 参数 + 本机 secrets（脚本自加载）。
      全部只在进程内使用，不打印、不落盘。

用法
----
    .venv/Scripts/python.exe -I -X utf8 tasks/zongzhuang-mes-prod/dev/quectel-std-from-device/probe_dmdata.py
    .venv/Scripts/python.exe -I -X utf8 tasks/zongzhuang-mes-prod/dev/quectel-std-from-device/probe_dmdata.py --sn 2CC68283E7CB --page-size 5
"""

import argparse
import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "scripts"))
from secret_env import load_env  # noqa: E402

import httpx  # noqa: E402
import pymssql  # noqa: E402


def read_params(conn, names):
    q = ("SELECT ParameterName, ISNULL(ParameterValue, N'') AS pv, ISNULL(ParameterValueEx, N'') AS pvx "
         "FROM dbo.SysParameter WHERE ParameterName IN (%s)" % ",".join(["%s"] * len(names)))
    cur = conn.cursor(as_dict=True)
    cur.execute(q, tuple(names))
    out = {}
    for r in cur.fetchall():
        out[r["ParameterName"]] = (r["pv"] or "").strip() or (r["pvx"] or "").strip()
    cur.close()
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--env", default="zongzhuang-mes-prod")
    ap.add_argument("--sn", default="2CC68283E7CB")
    ap.add_argument("--page-size", type=int, default=3)
    ap.add_argument("--db", default="OrBitXIZC")
    args = ap.parse_args()

    cfg = load_env(args.env)
    conn = pymssql.connect(server=cfg["DB_HOST"], port=int(cfg.get("DB_PORT") or 1433),
                            user=cfg["DB_USER"], password=cfg["DB_PASSWORD"], database=args.db)
    try:
        p = read_params(conn, [
            "[TH Monitor QuecGatewayUrl]", "[TH Monitor QuecAccessKey]", "[TH Monitor QuecAccessSecret]",
            "[TH Monitor QuecProductKey]", "[TH Monitor Gateway User]", "[TH Monitor Gateway Pass]",
        ])
        cur = conn.cursor(as_dict=True)
        cur.execute("SELECT TOP 1 RTRIM(SN) AS SN, DeviceName FROM dbo.TemperatureDevice "
                    "WHERE IsActivity=1 AND ISNULL(IsCancel,0)=0 AND RTRIM(SN)=%s", args.sn)
        row = cur.fetchone()
        cur.close()
    finally:
        conn.close()

    if not row:
        print("设备不在台账：", args.sn)
        return 2
    device_key = row["SN"]

    token_url = p["[TH Monitor QuecGatewayUrl]"]
    ak = p["[TH Monitor QuecAccessKey]"]
    a_s = p["[TH Monitor QuecAccessSecret]"]
    pk = p["[TH Monitor QuecProductKey]"]
    gw_user = p["[TH Monitor Gateway User]"]
    gw_pass = p["[TH Monitor Gateway Pass]"]

    history_url = token_url.replace("/quectel/token", "/quectel/history")
    login_url = token_url[:token_url.index("/api/")] + "/api/rest/core/auth/login"

    with httpx.Client(timeout=30.0) as c:
        r = c.post(login_url, json={"userName": gw_user, "password": gw_pass})
        r.raise_for_status()
        id_tok = r.json().get("identitytoken")
        if not id_tok:
            print("登录失败", r.text[:200])
            return 3

        raw = ("ver=1&auth_mode=accessKey&sign_method=sha256&access_key=%s&timestamp=%d"
               % (ak, int(__import__("time").time() * 1000)))
        enc = raw.replace("=", "%253D").replace("&", "%2526")
        pwd = hashlib.sha256((raw + a_s).encode("utf-8")).hexdigest()
        r = c.get(token_url, params={"username": enc, "password": pwd, "grant_type": "password"},
                  headers={"identitytoken": id_tok})
        r.raise_for_status()
        q_tok = (r.json().get("data") or {}).get("access_token")
        if not q_tok:
            print("取 token 失败", r.text[:200])
            return 4

        r = c.get(history_url, params={"token": q_tok, "productKey": pk, "deviceKey": device_key,
                                       "pageNo": 1, "pageSize": args.page_size},
                  headers={"identitytoken": id_tok, "Authorization": q_tok})
        r.raise_for_status()
        js = r.json()

    inner = (js.get("data") or {})
    arr = inner.get("data")
    if arr is None:
        arr = inner.get("data", {}).get("list") if isinstance(inner.get("data"), dict) else None
    if arr is None:
        arr = []
    print("设备：", row["DeviceName"], device_key, " 帧数：", len(arr))
    for k, f in enumerate(arr):
        print("---- 帧%d  createTime=%s" % (k, f.get("createTime")))
        dm = json.loads(f.get("dmData") or "[]")
        for it in sorted(dm, key=lambda x: int(x.get("id") or 0)):
            print("   id=%-3s value=%-12s name=%s" % (it.get("id"), it.get("value"), it.get("name") or it.get("identifier") or ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
