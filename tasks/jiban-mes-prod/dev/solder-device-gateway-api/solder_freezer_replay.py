"""入库分支（Rev4.1）回放脚本 —— 基板测试库 jiban-mes-test。

用法：.venv/Scripts/python.exe -I -X utf8 tasks/jiban-mes-prod/dev/solder-device-gateway-api/solder_freezer_replay.py

覆盖用例：首次入库(A) / 5 分钟内重复上报(幂等) / 超窗再次入库(B) /
          条码不存在 / 未知 action / 条码为空
跑完打印每条的返回码、文案，以及两张辅料表的落库核对结果。
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, "scripts")
from secret_env import load_env  # noqa: E402
import pymssql  # noqa: E402

ROOT = Path(__file__).resolve().parents[3]
SRC = "jiban-mes-test"


def connect():
    cfg = load_env(SRC)
    cat = {}
    for line in (ROOT / "db" / "catalog" / SRC).read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if line and not line.startswith("#") and "=" in line:
            k, v = line.split("=", 1)
            cat[k.strip()] = v.strip()
    return pymssql.connect(
        server=cfg.get("DB_HOST") or cat.get("HOST", ""),
        port=int(cfg.get("DB_PORT") or 1433),
        user=cfg.get("DB_USER", ""),
        password=cfg.get("DB_PASSWORD", ""),
        database=cat.get("DB", ""),
        login_timeout=10,
        timeout=120,
        autocommit=True,
        as_dict=True,
    )


def upload(cur, payload):
    cur.execute(
        "DECLARE @p NVARCHAR(MAX) = %s;"
        "DECLARE @m NVARCHAR(MAX) = N'';"
        "DECLARE @r INT;"
        "EXEC @r = dbo.API_UploadSolderData @I_ReturnMessage = @m OUTPUT, @InputParParameter = @p;"
        "SELECT @r AS rc, @m AS msg;",
        (payload,),
    )
    row = cur.fetchone() or {}
    return row.get("rc"), row.get("msg")


def build(action, sn, request_time=0, user="2111872", extra=None):
    data = {"location": "TT01", "sn": sn, "stage": "A1", "station": "F138",
            "systemId": "1", "userId": user}
    if extra:
        data.update(extra)
    return json.dumps({"action": action, "data": data, "language": 2,
                       "requestTime": request_time, "userId": user},
                      ensure_ascii=False)


# A 分支用的条码（测试库 WW_RMInventory 里有登记）
SN_A = "RAFYX030000000003"
SN_B = "RAFYX030000000005"


def main() -> int:
    conn = connect()
    try:
        cur = conn.cursor()

        # 清理上一轮残留，保证从干净状态起跑
        cur.execute("DELETE FROM dbo.AccessoryInRefrigerator WHERE AccessoryBarcodeScan IN (%s, %s)", (SN_A, SN_B))
        cur.execute("DELETE FROM dbo.AccessoryOutRefrigerator WHERE AccessoryBarcodeScan IN (%s, %s)", (SN_A, SN_B))

        print("== 1 首次入库（A 分支）==")
        print(upload(cur, build("FreezerSolder", SN_A)))

        print("== 2 5 分钟内重复上报（幂等，应只增 1 行）==")
        print(upload(cur, build("FreezerSolder", SN_A)))

        print("== 3 把 CreateDate 推到 10 分钟前，模拟超窗 ==")
        cur.execute(
            "UPDATE dbo.AccessoryInRefrigerator SET CreateDate = DATEADD(MINUTE, -10, GETDATE())"
            " WHERE AccessoryBarcodeScan = %s AND IsCancel = 0", (SN_A,))
        print(upload(cur, build("FreezerSolder", SN_A)))

        print("== 4 条码不存在 ==")
        print(upload(cur, build("FreezerSolder", "RAFYX_NOT_EXIST_001")))

        print("== 5 未知 action ==")
        print(upload(cur, build("UnknownAction", SN_A)))

        print("== 6 条码为空 ==")
        print(upload(cur, build("FreezerSolder", "")))

        print("---- 落库核对 ----")
        cur.execute(
            "SELECT AccessoryBarcodeScan, ProductId, ScanOperator, UserId, IsOut, IsCancel, CreateDate"
            " FROM dbo.AccessoryInRefrigerator WHERE AccessoryBarcodeScan IN (%s, %s) ORDER BY CreateDate",
            (SN_A, SN_B))
        for row in cur.fetchall():
            print("IN:", {k: v for k, v in row.items()})
        cur.execute(
            "SELECT AccessoryBarcodeScan, ProductId, IsUsed, IsCancel, CreateDate"
            " FROM dbo.AccessoryOutRefrigerator WHERE AccessoryBarcodeScan IN (%s, %s) ORDER BY CreateDate",
            (SN_A, SN_B))
        for row in cur.fetchall():
            print("OUT:", {k: v for k, v in row.items()})
        cur.execute(
            "SELECT Action, AccessoryBarcodeScan, IsSuccess, ErrorCode, TargetTable, TargetPKId"
            " FROM dbo.SolderDeviceApiLog ORDER BY CreateDate DESC")
        for row in cur.fetchall()[:8]:
            print("LOG:", {k: v for k, v in row.items()})
    finally:
        conn.close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
