"""Run the saved, one-statement aggregate queries against the Jiban read-only source."""

import argparse
from datetime import datetime, timedelta, timezone
import json
from pathlib import Path
import sys

import pymssql

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[4]
sys.path.insert(0, str(ROOT))
from db.mcp_server import read_env, validate_query

SOURCE = "jiban-mes-prod"
TABLES = {
    "AccessoryStir": "CreateDate",
    "AccessoryOutRefrigerator": "CreateDate",
    "AccessoryGetUse": "CreateDate",
    "AccessoryIssue": "CreateDate",
    "AgingCabinetLoadMaintLog": "CreateDate",
    "PcbSideCheck": "CheckTime",
    "AOIUploadData": "CreateDate",
    "DCBotMinScan": "CreateDate",
    "WorkflowDefect": "CreateDate",
    "VendorDeliveryRes": "CreateDate",
    "PickingListItemLot": "CreateDate",
    "ShipPallet": "CreateDate",
    "ShipBox": "CreateDate",
    "OQACheckItem": "CreateDate",
    "PredictInStorage": "CreateDate",
    "DIPFGLotQCConfirm": "CreateDate",
    "DIPFGLotLog": "CreateDate",
    "CKDPackingBox": "CreateDate",
    "DeliveryOrder": "AffirmDate",
    "DataChainInStorage": "CreateDate",
    "WW_FGInventory": "OutDate",
}


def prepare():
    base = (HERE / "window.sql.template").read_text(encoding="utf-8")
    for table, date in TABLES.items():
        query = base.replace("{table}", table).replace("{date}", date)
        (HERE / f"{table}.sql").write_text(query, encoding="utf-8")


def collect(names, run_label):
    catalog = read_env(ROOT / "db/catalog" / SOURCE)
    secrets = read_env(ROOT / "secrets" / (SOURCE + ".env"))
    config = {**catalog, **secrets}
    result = {"source": SOURCE, "captured_at": datetime.now(timezone(timedelta(hours=8))).isoformat(),
              "results": {}}
    requests = [(name, validate_query((HERE / f"{name}.sql").read_text(encoding="utf-8"))) for name in names]
    for name, query in requests:
        connection = pymssql.connect(
            server=config.get("DB_HOST") or config["HOST"],
            port=int(config.get("DB_PORT") or config.get("PORT") or 1433),
            user=config["DB_USER"], password=config["DB_PASSWORD"], database=catalog["DB"],
            charset="UTF-8", login_timeout=5, timeout=15, autocommit=True,
        )
        try:
            cursor = connection.cursor(as_dict=True)
            cursor.execute(query)
            rows = cursor.fetchall()
            result["results"][name] = {"status": "ok", "rows": rows}
        except pymssql.Error as error:
            result["results"][name] = {"status": "error", "message": str(error)[:300]}
        finally:
            connection.close()
    (HERE / f"{run_label}.json").write_text(json.dumps(result, ensure_ascii=False, indent=2, default=str) + "\n", encoding="utf-8")
    for name, value in result["results"].items():
        print(name, value["status"], len(value.get("rows", ())))


def main():
    cli = argparse.ArgumentParser()
    cli.add_argument("mode", choices=("prepare", "catalog", "measure", "followup", "refresh",
                                     "shipping-catalog", "shipping", "shipping-types"))
    cli.add_argument("tables", nargs="*", choices=list(TABLES))
    args = cli.parse_args()
    if args.mode == "prepare":
        prepare()
    elif args.mode == "catalog":
        collect(["table_access"], "table_access")
    elif args.mode == "followup":
        collect(["picking_daily", "picking_stockout", "accessory_issue_status"], "followup")
    elif args.mode == "refresh":
        collect(["refresh_20261214"], "refresh_20261214")
    elif args.mode == "shipping-catalog":
        collect(["shipping_access"], "shipping_access")
    elif args.mode == "shipping-types":
        collect(["shipping_dip_types"], "shipping_dip_types")
    elif args.tables:
        collect(args.tables, "shipping_counts" if args.mode == "shipping" else "counts")
    else:
        cli.error("measure requires explicit, reviewed table names")


if __name__ == "__main__":
    main()
