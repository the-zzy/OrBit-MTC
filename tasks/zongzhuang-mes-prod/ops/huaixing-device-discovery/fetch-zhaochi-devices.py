#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""拉取「怀兴（移远）平台」下所有「兆驰」产品的全部设备清单（只读）。

口径
----
- 平台 = 移远 OneNET 风格开放平台（iot-api.quectelcn.com），怀兴账号可见范围即平台可见范围。
- 「兆驰」= 产品名里含「兆驰」二字的产品（已知 p11zM5 = HD-9W 兆驰）。
- 设备清单 = 每个产品下 device/overview 全量分页拉取。

用法
----
    .venv/Scripts/python.exe -I -X utf8 fetch-zhaochi-devices.py
    .venv/Scripts/python.exe -I -X utf8 fetch-zhaochi-devices.py --product-key p11zM5 --keyword ""
    .venv/Scripts/python.exe -I -X utf8 fetch-zhaochi-devices.py --out var/out/quec

凭据
----
- 默认从 inbox/API文档-兆驰.txt（GBK）读 AccessKey / AccessSecret，**只在进程内使用，不打印、不落盘**。
- 也可走环境变量 QUECTEL_AK / QUECTEL_AS（此时不需要凭据文件）。
- 也可 --ak-file 指向别处的凭据文件。

产物
----
    <out>/devices.csv        设备明细（Excel 可直接打开）
    <out>/devices.md         Markdown 表格
    <out>/quec_products.json 平台产品清单原始返回
    <out>/dev_<productKey>.json 各产品设备清单原始返回
"""

import argparse
import csv
import hashlib
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

BASE = "https://iot-api.quectelcn.com"
TOKEN_URL = BASE + "/v2/quecauth/accessKeyAuthrize/accessKeyLogin"
PRODUCTS_URL = BASE + "/v2/quecproductmgr/r3/openapi/products"
DEVICES_URL = BASE + "/v2/devicemgr/r3/openapi/product/device/overview"

HERE = Path(__file__).resolve().parent
DEFAULT_CRED = HERE / "inbox" / "API文档-兆驰.txt"
DEFAULT_OUT = HERE / "out"

# 凭据文件里的标签写法在不同版本说明里不一致，按别名找
AK_ALIASES = ["accesskey", "access_key", "ak", "accesskeyid", "账号", "accesskey账号"]
AS_ALIASES = ["accesssecret", "access_secret", "as", "secret", "accesskeysecret",
              "密钥", "产品密钥", "productsecret"]

# 平台返回体里常见的字段名
PRODUCT_KEY_FIELDS = ["productKey", "product_id", "productId"]
DEVICE_KEY_FIELDS = ["deviceKey", "device_key", "deviceId", "device_id"]
NAME_FIELDS = ["productName", "productCnName", "name", "deviceName", "product_name", "device_name"]


# ---------------------------------------------------------------- 小工具

def out_utf8():
    """Windows 控制台默认 GBK，强制 UTF-8 输出，避免中文报错。"""
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8", errors="replace")
        except Exception:
            pass


def read_text(path: Path) -> str:
    raw = path.read_bytes()
    for enc in ("utf-8-sig", "utf-8", "gbk", "gb18030", "latin-1"):
        try:
            return raw.decode(enc)
        except UnicodeDecodeError:
            continue
    return raw.decode("utf-8", errors="replace")


def parse_cred_file(path: Path) -> dict:
    """把「标签：值」的行解析成 {标签: 值}。只取标签，不打印值。"""
    pairs = {}
    for line in read_text(path).splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        m = re.split(r"[：:]", line, maxsplit=1)
        if len(m) != 2:
            continue
        label = re.sub(r"\s+", "", m[0]).lower()
        value = m[1].strip()
        if label and value and label not in pairs:
            pairs[label] = value
    return pairs


def pick(pairs: dict, aliases: list) -> str:
    for a in aliases:
        if a in pairs and pairs[a]:
            return pairs[a]
    return ""


def http_get(url: str, headers: dict, timeout: int, retries: int) -> str:
    last = ""
    for attempt in range(retries + 1):
        try:
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                return resp.read().decode("utf-8", errors="replace")
        except urllib.error.HTTPError as e:
            body = e.read().decode("utf-8", errors="replace")[:300]
            last = "HTTP %s %s" % (e.code, body)
            if e.code in (400, 401, 403):
                break  # 鉴权/参数问题，重试无意义
        except Exception as e:  # 超时、连接重置等
            last = "%s: %s" % (type(e).__name__, e)
        if attempt < retries:
            time.sleep(1.5 * (attempt + 1))
    raise RuntimeError(last or "请求失败")


def sha256hex(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


# ---------------------------------------------------------------- 平台接口

def login(ak: str, secret: str, timeout: int, retries: int) -> str:
    ms = int(time.time() * 1000)
    raw = ("ver=1&auth_mode=accessKey&sign_method=sha256"
           "&access_key=%s&timestamp=%d" % (ak, ms))
    password = sha256hex(raw + secret)
    url = ("%s?username=%s&password=%s&grant_type=password"
           % (TOKEN_URL, urllib.parse.quote(raw, safe=""), password))
    body = http_get(url, {"User-Agent": "orbitmes-zhaochi-fetcher/1.0"}, timeout, retries)
    try:
        obj = json.loads(body)
    except Exception:
        raise RuntimeError("登录返回不是 JSON：%s" % body[:200])
    token = ""
    for path in (("access_token",), ("data", "access_token"),
                 ("result", "access_token"), ("data", "result", "access_token")):
        cur = obj
        ok = True
        for p in path:
            if isinstance(cur, dict) and p in cur:
                cur = cur[p]
            else:
                ok = False
                break
        if ok and isinstance(cur, str) and cur:
            token = cur
            break
    if not token:
        # 只回显错误码/消息，不回显请求体（里面带签名信息）
        code = obj.get("code") or obj.get("errorCode") or "?"
        msg = obj.get("msg") or obj.get("message") or obj.get("errorMsg") or "无消息"
        raise RuntimeError("登录失败 code=%s msg=%s" % (code, str(msg)[:200]))
    return token


def walk_dicts(node):
    """递归吐出所有 dict。"""
    if isinstance(node, dict):
        yield node
        for v in node.values():
            yield from walk_dicts(v)
    elif isinstance(node, list):
        for v in node:
            yield from walk_dicts(v)


def pick_field(d: dict, fields: list) -> str:
    for f in fields:
        if f in d and d[f] not in (None, ""):
            return str(d[f])
    # 忽略大小写再试一次
    low = {str(k).lower(): v for k, v in d.items()}
    for f in fields:
        v = low.get(f.lower())
        if v not in (None, ""):
            return str(v)
    return ""


def collect(node, key_fields: list):
    """从任意结构的返回体里收集带指定主键字段的 dict（去重）。"""
    out = []
    seen = set()
    for d in walk_dicts(node):
        k = pick_field(d, key_fields)
        if k and k not in seen:
            seen.add(k)
            out.append(d)
    return out


def name_of(d: dict) -> str:
    for f in NAME_FIELDS:
        if f in d and isinstance(d[f], str) and d[f].strip():
            return d[f].strip()
    # 退而求其次：所有字符串值里挑一个像产品/设备名的
    cands = [str(v).strip() for v in d.values()
             if isinstance(v, str) and v.strip() and len(v.strip()) <= 60]
    return cands[0] if cands else ""


def fetch_products(token: str, page_size: int, timeout: int, retries: int, max_pages: int):
    """分页拉产品清单，返回 (products, raw_pages)。"""
    headers = {"Authorization": token, "User-Agent": "orbitmes-zhaochi-fetcher/1.0"}
    products, raw_pages = [], []
    for page in range(1, max_pages + 1):
        url = "%s?pageNo=%d&pageSize=%d" % (PRODUCTS_URL, page, page_size)
        body = http_get(url, headers, timeout, retries)
        raw_pages.append(body)
        try:
            obj = json.loads(body)
        except Exception:
            raise RuntimeError("产品清单返回不是 JSON：%s" % body[:200])
        code = obj.get("code")
        if code not in (None, 200, "200", 0, "0"):
            raise RuntimeError("产品清单返回 code=%s msg=%s"
                               % (code, str(obj.get("msg") or obj.get("message") or "")[:200]))
        items = collect(obj, PRODUCT_KEY_FIELDS)
        products.extend(items)
        if len(items) < page_size:
            break
    return products, raw_pages


def fetch_devices(token: str, product_key: str, page_size: int, timeout: int, retries: int,
                  max_pages: int):
    """分页拉某产品下的设备清单，返回 (devices, raw_pages)。"""
    headers = {"Authorization": token, "User-Agent": "orbitmes-zhaochi-fetcher/1.0"}
    devices, raw_pages = [], []
    for page in range(1, max_pages + 1):
        url = "%s?productKey=%s&pageNo=%d&pageSize=%d" % (
            DEVICES_URL, urllib.parse.quote(product_key), page, page_size)
        body = http_get(url, headers, timeout, retries)
        raw_pages.append(body)
        try:
            obj = json.loads(body)
        except Exception:
            raise RuntimeError("设备清单返回不是 JSON：%s" % body[:200])
        code = obj.get("code")
        if code not in (None, 200, "200", 0, "0"):
            raise RuntimeError("设备清单 code=%s msg=%s"
                               % (code, str(obj.get("msg") or obj.get("message") or "")[:200]))
        items = collect(obj, DEVICE_KEY_FIELDS)
        devices.extend(items)
        if len(items) < page_size:
            break
    return devices, raw_pages


# ---------------------------------------------------------------- 输出

def device_row(product_key: str, product_name: str, d: dict) -> dict:
    row = {
        "productKey": product_key,
        "产品名": product_name,
        "deviceKey": pick_field(d, DEVICE_KEY_FIELDS),
        "设备名": name_of(d),
        "deviceStatus": str(d.get("deviceStatus", d.get("status", "")) or ""),
        "设备类型": str(d.get("deviceType", d.get("type", "")) or ""),
        "创建时间": str(d.get("createTime", d.get("createdAt", "")) or ""),
        "激活时间": str(d.get("activeTime", d.get("activatedAt", "")) or ""),
        "最后上线": str(d.get("lastOnlineTime", d.get("lastActiveTime", "")) or ""),
        "备注": str(d.get("remark", d.get("description", "")) or ""),
    }
    return row


def write_outputs(rows: list, outdir: Path, product_lines: list):
    outdir.mkdir(parents=True, exist_ok=True)
    cols = ["productKey", "产品名", "deviceKey", "设备名", "deviceStatus",
            "设备类型", "创建时间", "激活时间", "最后上线", "备注"]
    csv_path = outdir / "devices.csv"
    with csv_path.open("w", encoding="utf-8-sig", newline="") as f:
        w = csv.DictWriter(f, fieldnames=cols)
        w.writeheader()
        for r in rows:
            w.writerow(r)

    md = ["# 怀兴（移远）平台 · 兆驰设备清单", "",
          "> 拉取时间：%s" % time.strftime("%Y-%m-%d %H:%M:%S"),
          "> 设备数：%d" % len(rows), "",
          "## 产品", "", "| productKey | 产品名 | 设备数 |", "|---|---|---|"]
    for pk, nm, cnt in product_lines:
        md.append("| %s | %s | %d |" % (pk, nm, cnt))
    md += ["", "## 设备", "",
           "| productKey | 产品名 | deviceKey | 设备名 | deviceStatus |",
           "|---|---|---|---|---|"]
    for r in rows:
        md.append("| %s | %s | %s | %s | %s |" % (
            r["productKey"], r["产品名"], r["deviceKey"], r["设备名"], r["deviceStatus"]))
    md_path = outdir / "devices.md"
    md_path.write_text("\n".join(md) + "\n", encoding="utf-8")
    return csv_path, md_path


# ---------------------------------------------------------------- 主流程

def main() -> int:
    ap = argparse.ArgumentParser(description="拉取怀兴（移远）平台下全部兆驰设备")
    ap.add_argument("--cred", default=str(DEFAULT_CRED), help="凭据文件（默认 inbox/API文档-兆驰.txt）")
    ap.add_argument("--ak-file", default=None, help="AccessKey 文件（只含 AK 一行）")
    ap.add_argument("--out", default=str(DEFAULT_OUT), help="输出目录（默认 out/）")
    ap.add_argument("--keyword", default="兆驰", help="产品名过滤关键字，置空则取全部产品")
    ap.add_argument("--product-key", action="append", default=[],
                    help="直接指定 productKey，可重复；给了就不按关键字过滤")
    ap.add_argument("--page-size", type=int, default=100)
    ap.add_argument("--max-pages", type=int, default=200)
    ap.add_argument("--timeout", type=int, default=40)
    ap.add_argument("--retries", type=int, default=2)
    args = ap.parse_args()

    out_utf8()

    # --- 凭据 ---
    ak = os.environ.get("QUECTEL_AK", "").strip()
    secret = os.environ.get("QUECTEL_AS", "").strip()
    if not ak or not secret:
        cred_path = Path(args.cred)
        if not cred_path.exists():
            print("找不到凭据文件：%s" % cred_path)
            print("可用环境变量 QUECTEL_AK / QUECTEL_AS 代替。")
            return 2
        pairs = parse_cred_file(cred_path)
        if not ak:
            ak = pick(pairs, AK_ALIASES)
        if not secret:
            secret = pick(pairs, AS_ALIASES)
        if not ak or not secret:
            labels = ", ".join(sorted(pairs.keys())) if pairs else "（无）"
            print("凭据文件里没找到 AccessKey / AccessSecret。已识别到的标签：%s" % labels)
            return 2
    if args.ak_file:
        ak = Path(args.ak_file).read_text(encoding="utf-8").strip()

    # --- 登录 ---
    try:
        token = login(ak, secret, args.timeout, args.retries)
    except Exception as e:
        print("登录失败：%s" % e)
        return 3
    print("登录成功（token 不回显）")

    # --- 产品 ---
    try:
        products, raw_products = fetch_products(token, args.page_size,
                                                args.timeout, args.retries, args.max_pages)
    except Exception as e:
        print("拉产品清单失败：%s" % e)
        return 4

    outdir = Path(args.out)
    outdir.mkdir(parents=True, exist_ok=True)
    (outdir / "quec_products.json").write_text(
        "\n".join(raw_products), encoding="utf-8")

    print("平台可见产品：%d 个" % len(products))

    selected = []
    if args.product_key:
        wanted = set(args.product_key)
        for p in products:
            pk = pick_field(p, PRODUCT_KEY_FIELDS)
            if pk in wanted:
                selected.append((pk, name_of(p)))
        missing = wanted - {pk for pk, _ in selected}
        if missing:
            print("注意：这些 productKey 不在可见产品里：%s" % ", ".join(sorted(missing)))
    else:
        kw = (args.keyword or "").strip()
        for p in products:
            pk = pick_field(p, PRODUCT_KEY_FIELDS)
            nm = name_of(p)
            if not kw or kw in nm or kw in pk:
                selected.append((pk, nm))
        if not selected:
            print("没有产品名里含「%s」的产品。可见产品如下（productKey | 名称）：" % kw)
            for p in products[:100]:
                print("  %s | %s" % (pick_field(p, PRODUCT_KEY_FIELDS), name_of(p)))
            return 5

    print("\n=== 兆驰名下产品（%d 个）===" % len(selected))
    for pk, nm in selected:
        print("  %s | %s" % (pk, nm))

    # --- 逐产品拉设备 ---
    rows, product_lines = [], []
    for pk, nm in selected:
        try:
            devices, raw_devices = fetch_devices(token, pk, args.page_size,
                                                args.timeout, args.retries, args.max_pages)
        except Exception as e:
            print("  %s 拉设备失败：%s" % (pk, e))
            continue
        (outdir / ("dev_%s.json" % pk)).write_text("\n".join(raw_devices), encoding="utf-8")
        for d in devices:
            rows.append(device_row(pk, nm, d))
        product_lines.append((pk, nm, len(devices)))
        print("  %s | %s → 设备 %d 台" % (pk, nm, len(devices)))

    # --- 输出 ---
    csv_path, md_path = write_outputs(rows, outdir, product_lines)
    print("\n设备合计：%d 台" % len(rows))
    print("CSV     -> %s" % csv_path)
    print("Markdown-> %s" % md_path)
    print("原始 JSON -> %s" % outdir)

    print("\n| productKey | 产品名 | deviceKey | 设备名 | deviceStatus |")
    print("|---|---|---|---|---|")
    for r in rows:
        print("| %s | %s | %s | %s | %s |" % (
            r["productKey"], r["产品名"], r["deviceKey"], r["设备名"], r["deviceStatus"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
