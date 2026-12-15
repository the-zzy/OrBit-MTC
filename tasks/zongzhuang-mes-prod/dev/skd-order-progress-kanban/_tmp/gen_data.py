# -*- coding: utf-8 -*-
"""从总装 MES 正式库只读汇总 SKD 成品订单进度，生成看板 data.js（真实数据）。

口径：
- 订单范围：SKDOrderInfo.ProductsCode LIKE '745%'，CreateTime >= 2026-07-01（近 6 个月）
- 订单数量：SKDOrderInfo.OrderQty（成品 PCS）
- 包装进度：同一订单下非 508 虚拟物料的 KDBoxItem.RealQty 合计 / TotalQty 合计
  （IsCancel=0、IsGift='否'，与现有完成判定同口径）
- 已包装当量 = OrderQty × 包装进度；剩余当量 = OrderQty - 已包装当量
- 月/周按 SKDOrderInfo.CreateTime 归集
"""
import sys
import json
import datetime as dt
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
sys.path.insert(0, str(ROOT / "scripts"))
from secret_env import load_env  # noqa: E402

import pymssql  # noqa: E402

ENV = "zongzhuang-mes-prod"


def read_env_lines(path: Path) -> dict:
    values = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        k, v = line.split("=", 1)
        values[k.strip()] = v.strip().strip("'\"")
    return values


def connect():
    catalog = read_env_lines(ROOT / "db" / "catalog" / ENV)
    sec = load_env(ENV)
    return pymssql.connect(
        server=sec.get("DB_HOST") or catalog.get("HOST", ""),
        port=int(sec.get("DB_PORT") or "1433"),
        user=sec.get("DB_USER", ""),
        password=sec.get("DB_PASSWORD", ""),
        database=catalog.get("DB", ""),
        login_timeout=10,
        timeout=180,
        as_dict=True,
    )


SQL = r"""
WITH Ord AS (
    SELECT a.SKDOrderInfoId, a.OrderNo, a.Customer, a.ProductsCode, a.Area, a.Preparer,
           a.OrderQty, a.CreateTime, a.CompleteTime, a.MainState,
           CASE WHEN ISNULL(c.AssemblyType, N'') <> N'' THEN c.AssemblyType
                WHEN LEFT(a.SOName, 3) IN (N'203', N'212', N'221') THEN N'CKD'
                WHEN LEFT(a.SOName, 3) IN (N'202', N'213') THEN N'SKD'
                WHEN LEFT(a.SOName, 3) IN (N'201') THEN N'FG'
                ELSE N'' END AS AssemblyType
    FROM dbo.SKDOrderInfo a WITH (NOLOCK)
    LEFT JOIN dbo.SO c WITH (NOLOCK) ON c.SOName = a.SOName
    WHERE ISNULL(a.ProductsCode, N'') LIKE N'745%'
      AND a.CreateTime >= '2026-07-01'
),
OrdItem AS (
    SELECT i.SKDOrderInfoId,
           ISNULL(i.TotalQty, 0) AS TotalQty,
           ISNULL(p.RealQty, 0) AS RealQty
    FROM dbo.SKDOrderItem i WITH (NOLOCK)
    JOIN Ord o ON o.SKDOrderInfoId = i.SKDOrderInfoId
    OUTER APPLY (
        SELECT SUM(bi.RealQty) AS RealQty
        FROM dbo.KDOrderItem b WITH (NOLOCK)
        JOIN dbo.KDBoxItem bi WITH (NOLOCK) ON bi.KDOrderItemId = b.KDOrderItemId
        JOIN dbo.KDBoxInfo d WITH (NOLOCK) ON d.KDBoxInfoId = bi.KDBoxInfoId
        WHERE b.SKDOrderItemId = i.SKDOrderItemId
          AND b.IsCancel = 0
          AND bi.IsCancel = 0
          AND d.IsCancel = 0
          AND bi.IsGift = N'否'
    ) p
    WHERE ISNULL(LTRIM(RTRIM(i.MtcPartNo)), N'') NOT LIKE N'508%'
      AND ISNULL(LTRIM(RTRIM(i.BoxUnit)), N'') <> N'假机'
)
SELECT o.OrderNo, o.Customer, o.ProductsCode, o.Area, o.AssemblyType, o.Preparer,
       o.OrderQty, o.MainState, o.CreateTime, o.CompleteTime,
       ISNULL(SUM(it.TotalQty), 0) AS PlannedQty,
       ISNULL(SUM(it.RealQty), 0) AS PackedQty
FROM Ord o
LEFT JOIN OrdItem it ON it.SKDOrderInfoId = o.SKDOrderInfoId
GROUP BY o.SKDOrderInfoId, o.OrderNo, o.Customer, o.ProductsCode, o.Area,
         o.AssemblyType, o.Preparer, o.OrderQty, o.MainState, o.CreateTime, o.CompleteTime
ORDER BY o.CreateTime
"""

STATE_DESC = {
    0: "待装箱", 1: "待装栈", 2: "待QC检验", 3: "待入库",
    4: "待客户检验", 5: "待出库", 6: "订单完结", 7: "已完成",
}


def norm_customer(name: str) -> str:
    n = (name or "未知").strip() or "未知"
    if "SHARP" in n.upper():
        return "Sharp"
    return n


def main():
    conn = connect()
    cur = conn.cursor()
    cur.execute(SQL)
    rows = cur.fetchall()
    conn.close()

    orders = []
    for r in rows:
        ms = r["MainState"]
        ms_key = str(ms).strip() if ms is not None else ""
        try:
            ms_desc = STATE_DESC.get(int(ms_key), ms_key)
        except ValueError:
            ms_desc = ms_key or "待装箱"
        ct = r["CreateTime"]
        planned_comp = float(r["PlannedQty"] or 0)
        packed_comp = float(r["PackedQty"] or 0)
        ratio = min(packed_comp / planned_comp, 1.0) if planned_comp > 0 else 0.0
        order_qty = float(r["OrderQty"] or 0)
        orders.append({
            "orderNo": r["OrderNo"] or "",
            "customer": norm_customer(r["Customer"]),
            "productsCode": r["ProductsCode"] or "",
            "area": (r["Area"] or "未知").strip(),
            "assemblyType": (r["AssemblyType"] or "").strip() or "其他",
            "preparer": (r["Preparer"] or "").strip(),
            "mainState": ms_desc,
            "createTime": ct.strftime("%Y-%m-%d %H:%M:%S") if ct else "",
            "completeTime": r["CompleteTime"].strftime("%Y-%m-%d %H:%M:%S") if r["CompleteTime"] else "",
            "orderQty": order_qty,
            "ratio": ratio,
            "packedQty": round(order_qty * ratio, 2),
            "remainQty": round(order_qty * (1 - ratio), 2),
            "fullyPacked": planned_comp > 0 and packed_comp >= planned_comp,
        })

    now = dt.datetime.now()
    cur_month = f"{now.year}-{now.month:02d}"
    months = []
    y, m = now.year, now.month
    for _ in range(6):
        months.append(f"{y}-{m:02d}")
        m -= 1
        if m == 0:
            m = 12
            y -= 1
    months.reverse()

    today = now.date()
    monday = today - dt.timedelta(days=today.weekday())
    weeks = [monday - dt.timedelta(weeks=7 - i) for i in range(8)]

    def week_index(s):
        try:
            d = dt.datetime.strptime(s, "%Y-%m-%d %H:%M:%S").date()
        except Exception:
            return None
        return (d - monday).days // 7

    def agg(os_):
        planned = sum(o["orderQty"] for o in os_)
        packed = sum(o["packedQty"] for o in os_)
        remain = sum(o["remainQty"] for o in os_)
        rate = (packed / planned * 100) if planned > 0 else 0
        return planned, packed, remain, round(rate, 1)

    # KPI：本月
    cur_orders = [o for o in orders if o["createTime"][:7] == cur_month]
    planned, packed, remain, rate = agg(cur_orders)
    prev_orders = [o for o in orders if o["createTime"][:7] == months[-2]]
    _, _, _, prev_rate = agg(prev_orders)

    # 客户（本月），按剩余降序，超过 6 家合并为「其他」
    cust_map = {}
    for o in cur_orders:
        key = o["customer"] or "未知"
        cm = cust_map.setdefault(key, {"name": key, "planned": 0.0, "packed": 0.0, "remain": 0.0})
        cm["planned"] += o["orderQty"]
        cm["packed"] += o["packedQty"]
        cm["remain"] += o["remainQty"]
    for c in cust_map.values():
        c["rate"] = round(c["packed"] / c["planned"] * 100, 1) if c["planned"] > 0 else 0
    cust_list = sorted(cust_map.values(), key=lambda x: x["planned"], reverse=True)
    if len(cust_list) > 6:
        rest = cust_list[5:]
        merged = {
            "name": "其他",
            "planned": sum(x["planned"] for x in rest),
            "packed": sum(x["packed"] for x in rest),
            "remain": sum(x["remain"] for x in rest),
        }
        merged["rate"] = round(merged["packed"] / merged["planned"] * 100, 1) if merged["planned"] > 0 else 0
        cust_list = cust_list[:5] + [merged]
    for c in cust_list:
        c["planned"] = round(c["planned"])
        c["packed"] = round(c["packed"])
        c["remain"] = round(c["remain"])
    cust_list.sort(key=lambda x: x["remain"], reverse=True)

    # 月度趋势
    month_series = []
    for mo in months:
        os_ = [o for o in orders if o["createTime"][:7] == mo]
        p, k, rm, rt = agg(os_)
        month_series.append({"label": f"{int(mo[5:])}月", "planned": round(p), "packed": round(k), "remain": round(rm), "rate": rt})

    # 周度趋势
    week_series = []
    for idx, wk in enumerate(weeks):
        os_ = [o for o in orders if week_index(o["createTime"]) == idx - 7]
        p, k, rm, rt = agg(os_)
        week_series.append({"label": f"W{wk.isocalendar()[1]:02d}", "planned": round(p), "packed": round(k), "remain": round(rm), "rate": rt})

    # 热力图：本月前 6 大客户 × 近 8 周剩余当量（避免新订单周完成率天然偏低）
    heat_base = sorted(cust_map.values(), key=lambda x: x["planned"], reverse=True)[:6]
    heat_customers = [c["name"] for c in heat_base]
    heat_remain = []
    for name in heat_customers:
        row = []
        for idx in range(8):
            os_ = [o for o in orders if o["customer"] == name and week_index(o["createTime"]) == idx - 7]
            row.append(round(sum(o["remainQty"] for o in os_)) if os_ else None)
        heat_remain.append(row)

    # 占比：本月组装类型 / 国家（按订单数量）
    def group_dist(field):
        dist = {}
        for o in cur_orders:
            key = o[field] or "其他"
            dist[key] = dist.get(key, 0) + o["orderQty"]
        return [
            {"name": k, "value": round(v)}
            for k, v in sorted(dist.items(), key=lambda kv: kv[1], reverse=True)
        ]

    type_dist = group_dist("assemblyType")
    country_dist = group_dist("area")

    # 预警：本月未完成订单按剩余当量降序 TOP 6
    open_orders = [o for o in cur_orders if o["remainQty"] > 0]
    open_orders.sort(key=lambda o: o["remainQty"], reverse=True)
    alerts = []
    for o in open_orders[:6]:
        alerts.append({
            "order": o["orderNo"],
            "cust": f'{o["customer"]} · {o["assemblyType"]} · {o["area"]}',
            "remain": o["remainQty"],
            "rate": round(o["ratio"] * 100),
            "state": o["mainState"],
        })

    # 侧边指标
    cur_week_orders = [o for o in orders if week_index(o["createTime"]) == 0]
    wp, wk, _, wrate = agg(cur_week_orders)
    done_cnt = sum(1 for o in cur_orders if o["mainState"] == "已完成")
    full_cnt = sum(1 for o in cur_orders if o["fullyPacked"])

    data = {
        "generatedAt": now.strftime("%Y-%m-%d %H:%M:%S"),
        "dataDate": cur_month,
        "months": month_series,
        "weeks": week_series,
        "customers": cust_list,
        "heatCustomers": heat_customers,
        "heatWeeks": [f"W{wk_.isocalendar()[1]:02d}" for wk_ in weeks],
        "heatMatrix": heat_remain,
        "typeDist": type_dist,
        "countryDist": country_dist,
        "alerts": alerts,
        "kpi": {
            "planned": round(planned),
            "packed": round(packed),
            "remain": round(remain),
            "rate": rate,
            "prevRate": prev_rate,
            "orderCount": len(cur_orders),
            "customerCount": len(cust_map),
            "topRemainName": cust_list[0]["name"] if cust_list else "",
            "topRemainValue": round(cust_list[0]["remain"]) if cust_list else 0,
            "weekRate": wrate,
            "doneCount": done_cnt,
            "fullCount": full_cnt,
            "openCount": sum(1 for o in cur_orders if o["remainQty"] > 0),
            "weekPlanned": round(wp),
            "weekPacked": round(wk),
            "planTotal": round(planned),
        },
        "meta": {
            "orderRange": [orders[0]["createTime"][:10] if orders else "", orders[-1]["createTime"][:10] if orders else ""],
            "orderCount": len(orders),
        },
    }

    out = Path(__file__).resolve().parent / "data.js"
    out.write_text("window.SKD_DATA = " + json.dumps(data, ensure_ascii=False, indent=2) + ";\n", encoding="utf-8")

    print(json.dumps({
        "orders": len(orders),
        "range": data["meta"]["orderRange"],
        "kpi": data["kpi"],
        "months": [(m["label"], m["planned"], m["packed"], m["rate"]) for m in month_series],
        "weeks": [(w["label"], w["planned"], w["packed"], w["rate"]) for w in week_series],
        "customers": [(c["name"], c["planned"], c["packed"], c["remain"], c["rate"]) for c in cust_list],
        "heat": heat_customers,
        "alerts": [(a["order"], a["cust"], a["remain"], a["rate"]) for a in alerts],
        "out": str(out),
    }, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
