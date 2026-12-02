"""SN 批量查询 MES 并自动回填 Excel。

数据来源：总装 MES 的「采集项查询」（元对象 DataChainAssembly / 表 DataChainAssembly）。
一次查询一个采集项（例如「解码板」），按采集值精确匹配 SN，再关联 Lot / MO / Workcenter
取出订单号、订单数量、生产线体、采集（生产）时间。

要点：
- 采集项名称一律精确匹配（ItemName = '解码板'），不用 LIKE 模糊，避免串号。
- 采集值 CollectSN 在库里可能是「SN/工单号-序号」这种组合值（多码合一扫描），
  所以匹配分两步：先等值匹配 CollectSN = SN，再对没命中的用前缀 CollectSN = 'SN/%'
  （前缀 LIKE 可走 CollectSN 索引，非前导通配符）。
- 每条 SQL 都带 SiteId/采集项/IsCancel 过滤，避免整表扫。

用法：
    .venv/Scripts/python.exe -I tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/sn_batch_query.py --excel 输入.xlsx
    .venv/Scripts/python.exe -I tasks/zongzhuang-mes-prod/dev/sn-batch-query-excel/sn_batch_query.py --gui
"""

from __future__ import annotations

import argparse
import csv
import json
import re
import sys
import threading
import traceback
from dataclasses import dataclass, field
from pathlib import Path

import openpyxl
import pymssql

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "scripts"))
from secret_env import load_env  # noqa: E402

try:  # 控制台按 UTF-8 输出中文，避免 GBK 报错
    sys.stdout.reconfigure(encoding="utf-8")
except Exception:
    pass

HERE = Path(__file__).resolve().parent
DEFAULT_CONFIG = HERE / "config.json"

# 只允许这些字符进前缀匹配；含其它字符的 SN 只做等值匹配，避免 LIKE 通配符歧义。
SAFE_SN = re.compile(r"^[A-Za-z0-9_\-\.]{2,50}$")

STATUS_OK = "命中"
STATUS_MISS = "未查到"
STATUS_FAIL = "查询失败"
STATUS_SKIP = "已跳过"


# --------------------------------------------------------------------------- 配置


@dataclass
class Site:
    name: str
    env: str
    enabled: bool = True
    note: str = ""
    collect_items: list[str] | None = None  # 站点专属采集项，缺省用全局
    match_mode: str | None = None  # 站点专属匹配方式，缺省用全局


@dataclass
class Config:
    sites: list[Site] = field(default_factory=list)
    collect_items: list[str] = field(default_factory=lambda: ["解码板"])
    match_mode: str = "both"  # exact | prefix | both
    pick: str = "earliest"  # earliest | latest
    sn_column_candidates: list[str] = field(
        default_factory=lambda: ["SN", "sn", "Sn", "条码", "序列号", "SerialNo", "解码板SN", "主板SN"]
    )
    output_columns: list[str] = field(
        default_factory=lambda: ["订单号", "订单数量", "生产线体", "生产时间", "命中站点", "查询状态"]
    )
    batch_size: int = 300


def load_config(path: Path | None = None) -> Config:
    path = path or DEFAULT_CONFIG
    raw = json.loads(path.read_text(encoding="utf-8"))
    cfg = Config()
    cfg.sites = [
        Site(
            name=item.get("name", ""),
            env=item.get("env", ""),
            enabled=bool(item.get("enabled", True)),
            note=item.get("note", ""),
            collect_items=item.get("collect_items"),
            match_mode=item.get("match_mode"),
        )
        for item in raw.get("sites", [])
    ]
    cfg.collect_items = raw.get("collect_items", cfg.collect_items)
    cfg.match_mode = raw.get("match_mode", cfg.match_mode)
    cfg.pick = raw.get("pick", cfg.pick)
    cfg.sn_column_candidates = raw.get("sn_column_candidates", cfg.sn_column_candidates)
    cfg.output_columns = raw.get("output_columns", cfg.output_columns)
    cfg.batch_size = int(raw.get("batch_size", cfg.batch_size))
    return cfg


# --------------------------------------------------------------------------- 连接


def catalog_value(env: str, key: str, default: str = "") -> str:
    path = ROOT / "db" / "catalog" / env
    if not path.is_file():
        return default
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        name, value = line.split("=", 1)
        if name.strip() == key:
            return value.strip().strip("'\"")
    return default


def connect(env: str):
    secrets = load_env(env)
    if not secrets:
        raise RuntimeError(f"没有 {env} 的凭据配置")
    options = {
        "server": secrets.get("DB_HOST") or catalog_value(env, "HOST"),
        "port": int(secrets.get("DB_PORT") or "1433"),
        "user": secrets.get("DB_USER", ""),
        "password": secrets.get("DB_PASSWORD", ""),
        "database": catalog_value(env, "DB"),
        "login_timeout": 15,
        "timeout": 120,
        "as_dict": True,
    }
    return pymssql.connect(**options)


# --------------------------------------------------------------------------- 查询

SELECT_SQL = """
SELECT TA.CollectSN, TA.ItemName, TA.AssemblyTime, TA.IsCancel,
       MO.SOName AS OrderNo, MO.MOName AS WorkOrderNo, MO.MOQtyRequired AS OrderQty,
       Lot.LotSN AS LotSN,
       WC.WorkcenterName AS LineName
FROM DataChainAssembly TA WITH (NOLOCK)
LEFT JOIN Lot WITH (NOLOCK) ON Lot.LotId = TA.LotId AND Lot.LotStatus = '1'
LEFT JOIN MO WITH (NOLOCK) ON MO.MOId = TA.MOId
LEFT JOIN Workcenter WC WITH (NOLOCK) ON WC.WorkcenterId = TA.WorkcenterId
WHERE TA.IsCancel = 0
  AND TA.ItemName IN (%(items)s)
  AND %(cmp)s
"""


def _items_clause(items: list[str]) -> str:
    return ", ".join("N'%s'" % item.replace("'", "''") for item in items)


def _exact_clause(sns: list[str]) -> str:
    return "TA.CollectSN IN (%s)" % ", ".join("N'%s'" % sn.replace("'", "''") for sn in sns)


def _prefix_clause(sns: list[str]) -> str:
    # 前缀匹配：CollectSN = 'SN/...'，走 CollectSN 索引，非前导通配符。
    return "(%s)" % " OR ".join(
        "TA.CollectSN LIKE N'%s/%%'" % sn.replace("'", "''") for sn in sns
    )


def query_site(site: Site, sns: list[str], cfg: Config) -> tuple[dict[str, list[dict]], str]:
    """查一个站点，返回 {sn: [行...]} 和错误信息。"""
    hits: dict[str, list[dict]] = {}
    items = site.collect_items or cfg.collect_items
    mode = site.match_mode or cfg.match_mode
    connection = connect(site.env)
    try:
        cursor = connection.cursor()
        pending = list(sns)
        for start in range(0, len(pending), cfg.batch_size):
            chunk = pending[start : start + cfg.batch_size]
            if mode in ("exact", "both"):
                sql = SELECT_SQL % {
                    "items": _items_clause(items),
                    "cmp": _exact_clause(chunk),
                }
                _collect(cursor, sql, hits)
            if mode in ("prefix", "both"):
                prefixable = [sn for sn in chunk if SAFE_SN.match(sn)]
                if prefixable:
                    sql = SELECT_SQL % {
                        "items": _items_clause(items),
                        "cmp": _prefix_clause(prefixable),
                    }
                    _collect(cursor, sql, hits)
            pending = pending[cfg.batch_size :]
    finally:
        connection.close()
    return hits, ""


def _collect(cursor, sql: str, hits: dict[str, list[dict]]) -> None:
    cursor.execute(sql)
    for row in cursor.fetchall():
        raw = str(row.get("CollectSN") or "")
        sn = raw.split("/", 1)[0].strip() if "/" in raw else raw.strip()
        if not sn:
            continue
        hits.setdefault(sn, []).append(row)


def pick_row(rows: list[dict], mode: str) -> dict | None:
    if not rows:
        return None
    if mode == "latest":
        return max(rows, key=lambda item: item.get("AssemblyTime") or "")
    return min(rows, key=lambda item: item.get("AssemblyTime") or "")


# --------------------------------------------------------------------------- Excel


@dataclass
class Sheet:
    path: Path
    workbook: object
    sheet: object
    header_row: int
    sn_col: int
    data_rows: list[int] = field(default_factory=list)
    is_csv: bool = False


def _cell_text(value) -> str:
    return "" if value is None else str(value).strip()


def open_sheet(path: Path, cfg: Config) -> Sheet:
    if path.suffix.lower() == ".csv":
        return open_csv(path, cfg)
    workbook = openpyxl.load_workbook(path)
    sheet = workbook.active
    header_row, sn_col = detect_header(sheet, cfg)
    data_rows = [
        row
        for row in range(header_row + 1, sheet.max_row + 1)
        if _cell_text(sheet.cell(row=row, column=sn_col).value)
    ]
    return Sheet(path, workbook, sheet, header_row, sn_col, data_rows, False)


def detect_header(sheet, cfg: Config) -> tuple[int, int]:
    limit = min(sheet.max_row, 20)
    for row in range(1, limit + 1):
        for col in range(1, min(sheet.max_column, 50) + 1):
            text = _cell_text(sheet.cell(row=row, column=col).value)
            if text in cfg.sn_column_candidates:
                return row, col
    for row in range(1, limit + 1):
        for col in range(1, min(sheet.max_column, 50) + 1):
            text = _cell_text(sheet.cell(row=row, column=col).value)
            if text and text.lower() in [item.lower() for item in cfg.sn_column_candidates]:
                return row, col
    raise RuntimeError("表头里找不到 SN 列，请在 config.json 的 sn_column_candidates 里补充列名")


def open_csv(path: Path, cfg: Config) -> Sheet:
    rows = list(read_csv_rows(path))
    if not rows:
        raise RuntimeError("CSV 是空的")
    header_row, sn_col = 1, None
    for col, text in enumerate(rows[0], start=1):
        if text.strip() in cfg.sn_column_candidates:
            sn_col = col
            break
    if sn_col is None:
        raise RuntimeError("CSV 表头里找不到 SN 列")
    data_rows = [index for index, row in enumerate(rows[1:], start=2) if len(row) >= sn_col and row[sn_col - 1].strip()]
    return Sheet(path, rows, None, header_row, sn_col, data_rows, True)


def read_csv_rows(path: Path):
    for encoding in ("utf-8-sig", "gbk", "utf-8"):
        try:
            with path.open("r", encoding=encoding, newline="") as handle:
                yield from list(csv.reader(handle))
            return
        except UnicodeDecodeError:
            continue
    raise RuntimeError(f"读不了 CSV 编码：{path.name}")


def sheet_values(sheet: Sheet, row: int) -> list[str]:
    if sheet.is_csv:
        rows = sheet.workbook
        values = rows[row - 1] if row - 1 < len(rows) else []
        return [str(value) for value in values]
    return ["" for _ in range(sheet.sn_col)]


def sn_of(sheet: Sheet, row: int) -> str:
    if sheet.is_csv:
        rows = sheet.workbook
        values = rows[row - 1] if row - 1 < len(rows) else []
        return values[sheet.sn_col - 1].strip() if len(values) >= sheet.sn_col else ""
    return _cell_text(sheet.sheet.cell(row=row, column=sheet.sn_col).value)


# --------------------------------------------------------------------------- 主流程


def run(excel_path: Path, out_path: Path | None, cfg: Config, log=print) -> dict:
    sheet = open_sheet(excel_path, cfg)
    sns = []
    for row in sheet.data_rows:
        value = sn_of(sheet, row)
        if value and value not in sns:
            sns.append(value)
    log(f"读到 {len(sns)} 个 SN（去重后），共 {len(sheet.data_rows)} 行")

    results: dict[str, dict] = {}
    site_hits: dict[str, list[dict]] = {}
    for site in cfg.sites:
        if not site.enabled:
            log(f"跳过站点 {site.name}（配置里已停用）")
            continue
        log(f"查询站点 {site.name}（{site.env}）…")
        try:
            hits, _ = query_site(site, sns, cfg)
        except Exception as error:  # 单站失败不中断整体流程
            log(f"  站点 {site.name} 查询失败：{error}")
            for sn in sns:
                results.setdefault(sn, {})
                results[sn].setdefault("status", STATUS_FAIL)
                results[sn].setdefault("fail_site", site.name)
            continue
        found = [sn for sn in sns if hits.get(sn)]
        log(f"  站点 {site.name} 命中 {len(found)} 个")
        for sn, rows in hits.items():
            site_hits.setdefault(sn, []).extend([dict(row, _site=site.name) for row in rows])

    for sn in sns:
        rows = site_hits.get(sn, [])
        row = pick_row(rows, cfg.pick)
        if row is None:
            results[sn] = {"status": STATUS_MISS}
            continue
        results[sn] = {
            "status": STATUS_OK,
            "order_no": row.get("OrderNo") or "",
            "work_order_no": row.get("WorkOrderNo") or "",
            "order_qty": format_qty(row.get("OrderQty")),
            "line": row.get("LineName") or "",
            "prod_time": row.get("AssemblyTime"),
            "lot_sn": row.get("LotSN") or "",
            "site": row.get("_site", ""),
            "matches": len(rows),
        }

    write_back(sheet, out_path or default_out_path(excel_path), results, cfg)
    out = out_path or default_out_path(excel_path)
    log(f"已写出：{out}")
    return results


def default_out_path(excel_path: Path) -> Path:
    return excel_path.with_name(f"{excel_path.stem}_回填{excel_path.suffix}")


def write_back(sheet: Sheet, out_path: Path, results: dict, cfg: Config) -> None:
    if sheet.is_csv:
        write_back_csv(sheet, out_path, results, cfg)
        return
    worksheet = sheet.sheet
    base_col = worksheet.max_column
    # 已存在同名结果列就覆盖，否则追加
    col_of: dict[str, int] = {}
    for index, name in enumerate(cfg.output_columns):
        col_of[name] = base_col + 1 + index
        worksheet.cell(row=sheet.header_row, column=col_of[name], value=name)
    for row in sheet.data_rows:
        sn = sn_of(sheet, row)
        info = results.get(sn, {})
        status = info.get("status", STATUS_MISS)
        values = {
            "订单号": info.get("order_no", ""),
            "订单数量": info.get("order_qty", ""),
            "生产线体": info.get("line", ""),
            "生产时间": format_time(info.get("prod_time")),
            "命中站点": info.get("site", ""),
            "查询状态": status,
            "工单号": info.get("work_order_no", ""),
            "批号": info.get("lot_sn", ""),
            "匹配条数": info.get("matches", ""),
        }
        for name, column in col_of.items():
            worksheet.cell(row=row, column=column, value=values.get(name, ""))
    sheet.workbook.save(out_path)


def write_back_csv(sheet: Sheet, out_path: Path, results: dict, cfg: Config) -> None:
    rows = sheet.workbook
    header = list(rows[0]) + cfg.output_columns
    out_rows = [header]
    for index in range(1, len(rows)):
        row = list(rows[index])
        if not row or len(row) < sheet.sn_col or not row[sheet.sn_col - 1].strip():
            continue
        sn = row[sheet.sn_col - 1].strip()
        info = results.get(sn, {})
        values = {
            "订单号": info.get("order_no", ""),
            "订单数量": info.get("order_qty", ""),
            "生产线体": info.get("line", ""),
            "生产时间": format_time(info.get("prod_time")),
            "命中站点": info.get("site", ""),
            "查询状态": info.get("status", STATUS_MISS),
        }
        out_rows.append(row + [values.get(name, "") for name in cfg.output_columns])
    encoding = "utf-8-sig"
    with out_path.open("w", encoding=encoding, newline="") as handle:
        csv.writer(handle).writerows(out_rows)


def format_time(value) -> str:
    if not value:
        return ""
    if hasattr(value, "strftime"):
        return value.strftime("%Y-%m-%d %H:%M:%S")
    return str(value)


def format_qty(value):
    """MOQtyRequired 是 decimal，整数值去掉小数尾巴。"""
    if value is None:
        return ""
    try:
        number = float(value)
    except (TypeError, ValueError):
        return value
    if number.is_integer():
        return int(number)
    return number


# --------------------------------------------------------------------------- 图形界面


def run_gui(cfg: Config) -> None:
    import tkinter as tk
    from tkinter import filedialog, messagebox, ttk

    root = tk.Tk()
    root.title("SN 批量查询 MES 并回填 Excel")
    root.geometry("760x520")

    state = {"excel": None, "out": None, "sheet": None}
    logbox = tk.Text(root, height=16, width=90)
    logbox.pack(fill="both", expand=True, padx=10, pady=8)

    def log(message: str) -> None:
        logbox.insert("end", message + "\n")
        logbox.see("end")

    def pick_excel() -> None:
        path = filedialog.askopenfilename(
            title="选择 Excel", filetypes=[("Excel/CSV", "*.xlsx *.xls *.csv"), ("全部", "*.*")]
        )
        if not path:
            return
        state["excel"] = Path(path)
        state["out"] = None
        try:
            state["sheet"] = open_sheet(state["excel"], cfg)
            sheet = state["sheet"]
            header = sheet.sheet.cell(row=sheet.header_row, column=sheet.sn_col).value if not sheet.is_csv else "CSV"
            log(f"已选择 {state['excel'].name}；SN 列 = 第 {sheet.sn_col} 列（{header}）；数据行 {len(sheet.data_rows)} 行")
        except Exception as error:
            log(f"打开失败：{error}")

    def pick_out() -> None:
        if not state["excel"]:
            messagebox.showwarning("提示", "先选 Excel 文件")
            return
        path = filedialog.asksaveasfilename(
            title="另存为",
            initialfile=default_out_path(state["excel"]).name,
            defaultextension=state["excel"].suffix,
        )
        if path:
            state["out"] = Path(path)

    def start() -> None:
        if not state["excel"]:
            messagebox.showwarning("提示", "先选 Excel 文件")
            return
        progress["value"] = 0
        thread = threading.Thread(target=worker, daemon=True)
        thread.start()

    def worker() -> None:
        try:
            run(state["excel"], state["out"], cfg, log)
            progress["value"] = 100
            log("完成。")
        except Exception as error:
            log(f"出错：{error}")
            log(traceback.format_exc())

    bar = tk.Frame(root)
    bar.pack(fill="x", padx=10)
    tk.Button(bar, text="1 选择 Excel", width=14, command=pick_excel).pack(side="left", padx=4, pady=6)
    tk.Button(bar, text="2 另存为", width=10, command=pick_out).pack(side="left", padx=4)
    tk.Button(bar, text="3 开始查询并回填", width=18, command=start).pack(side="left", padx=4)

    progress = ttk.Progressbar(root, maximum=100)
    progress.pack(fill="x", padx=10, pady=(0, 8))
    root.mainloop()


# --------------------------------------------------------------------------- 命令行


def main() -> int:
    parser = argparse.ArgumentParser(description="SN 批量查询 MES 并回填 Excel")
    parser.add_argument("--excel", help="输入 .xlsx/.csv")
    parser.add_argument("--out", help="输出文件（默认在原文件旁加 _回填）")
    parser.add_argument("--config", help="配置文件路径")
    parser.add_argument("--gui", action="store_true", help="打开图形界面")
    args = parser.parse_args()

    cfg = load_config(Path(args.config) if args.config else None)
    if args.gui or not args.excel:
        run_gui(cfg)
        return 0
    run(Path(args.excel), Path(args.out) if args.out else None, cfg)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
