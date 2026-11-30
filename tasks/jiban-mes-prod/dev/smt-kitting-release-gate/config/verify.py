"""部署后自检：核对功能是否真的装上了。

用法：
    .venv/Scripts/python.exe config/verify.py <env> [功能,功能...]

只读，不改任何数据。输出每个检查项的 PASS / FAIL。
"""
import io
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
sys.path.insert(0, str(Path(__file__).resolve().parent))

OUT = ROOT / "var" / f"verify-{sys.argv[1] if len(sys.argv) > 1 else 'x'}.txt"
sys.stdout = io.TextIOWrapper(open(OUT, "wb"), encoding="utf-8", write_through=True)

from gen_config import connect  # noqa: E402

FEATURES = {
    "Table": [
        ("表 SMTKittingRelease", "SELECT COUNT(*) AS C FROM sys.tables WHERE name='SMTKittingRelease'", 1),
        ("表 SMTKittingReleaseItem", "SELECT COUNT(*) AS C FROM sys.tables WHERE name='SMTKittingReleaseItem'", 1),
        ("表 SMTKittingReleaseLog", "SELECT COUNT(*) AS C FROM sys.tables WHERE name='SMTKittingReleaseLog'", 1),
    ],
    "Core": [
        ("过程 PDA_SMTKittingAudit", "SELECT COUNT(*) AS C FROM sys.procedures WHERE name='PDA_SMTKittingAudit'", 1),
        ("过程 PDA_SMTKittingAbnormalListDoMethod", "SELECT COUNT(*) AS C FROM sys.procedures WHERE name='PDA_SMTKittingAbnormalListDoMethod'", 1),
        ("过程 PDA_SMTKittingGateCheck", "SELECT COUNT(*) AS C FROM sys.procedures WHERE name='PDA_SMTKittingGateCheck'", 1),
        ("过程 PDA_SMTKittingShiftPushDoMethod", "SELECT COUNT(*) AS C FROM sys.procedures WHERE name='PDA_SMTKittingShiftPushDoMethod'", 1),
        ("配置 SMTKittingGateEnabled", "SELECT COUNT(*) AS C FROM dbo.SysParameter WHERE ParameterName='SMTKittingGateEnabled'", 1),
        ("配置 SMTKittingGateResetTimes", "SELECT COUNT(*) AS C FROM dbo.SysParameter WHERE ParameterName='SMTKittingGateResetTimes'", 1),
        ("配置 SMTKittingGateAccessCode", "SELECT COUNT(*) AS C FROM dbo.SysParameter WHERE ParameterName='SMTKittingGateAccessCode'", 1),
    ],
    "Gate": [
        ("上料过程已插门禁 PDA_SMTCheckMLotInput",
         "SELECT COUNT(*) AS C FROM sys.sql_modules WHERE object_id=OBJECT_ID('PDA_SMTCheckMLotInput') AND definition LIKE '%PDA_SMTKittingGateCheck%'", 1),
        ("换料过程已插门禁 PDA_SMTCheckMLotInput2",
         "SELECT COUNT(*) AS C FROM sys.sql_modules WHERE object_id=OBJECT_ID('PDA_SMTCheckMLotInput2') AND definition LIKE '%PDA_SMTKittingGateCheck%'", 1),
    ],
    "UI": [
        ("移动事务 SMTKittingAudit", "SELECT COUNT(*) AS C FROM dbo.MobileObject WHERE MobileObjectName='SMTKittingAudit'", 1),
        ("方法 KittingScan 可见", "SELECT COUNT(*) AS C FROM dbo.MobileObjectMethod WHERE MobileObjectMethodName='KittingScan' AND IsHidden=0", 1),
        ("方法 KittingOK 可见", "SELECT COUNT(*) AS C FROM dbo.MobileObjectMethod WHERE MobileObjectMethodName='KittingOK' AND IsHidden=0", 1),
        ("方法 AbnormalList 可见", "SELECT COUNT(*) AS C FROM dbo.MobileObjectMethod WHERE MobileObjectMethodName='AbnormalList' AND IsHidden=0", 1),
        ("网格参数 KittingList", "SELECT COUNT(*) AS C FROM dbo.MobileObjectParameter WHERE MobileObjectParameterName='KittingList' AND IsGrid=1 AND IsHidden=0 AND ControlLine=10", 1),
        ("只读统计参数 6 个", "SELECT COUNT(*) AS C FROM dbo.MobileObjectParameter WHERE MobileObjectParameterName IN ('SlotTotal','SlotOK','AbnormalCount','SlotDataIssue','ReplaceCount','KittingResult') AND IsReadOnly=1", 6),
        ("PDA 挂载 OrDroid_MobileObject", "SELECT COUNT(*) AS C FROM dbo.OrDroid_MobileObject WHERE MobileObjectId=(SELECT TOP 1 MobileObjectId FROM dbo.MobileObject WHERE MobileObjectName='SMTKittingAudit')", 1),
        ("PC 挂载 SysParameter", "SELECT COUNT(*) AS C FROM dbo.SysParameter WHERE ParameterName='[MOBILETXN:上料缺漏查询PDA]' AND ParameterValue='SMTKittingAudit'", 1),
        ("按钮文案 核对", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='KittingScan' AND Text2=N'核对'", 1),
        ("按钮文案 OK放行", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='KittingOK' AND Text2=N'OK放行'", 1),
        ("按钮文案 异常清单", "SELECT COUNT(*) AS C FROM dbo.SysText WHERE TextOwner=N'[Public Text]' AND TextModule='AbnormalList' AND Text2=N'异常清单'", 1),
    ],
    "Report": [
        ("过程 PDA_SMTKittingLogQueryDoMethod", "SELECT COUNT(*) AS C FROM sys.procedures WHERE name='PDA_SMTKittingLogQueryDoMethod'", 1),
        ("过程 PDA_SMTKittingOpenNGQueryDoMethod", "SELECT COUNT(*) AS C FROM sys.procedures WHERE name='PDA_SMTKittingOpenNGQueryDoMethod'", 1),
        ("过程 PDA_SMTKittingShiftSummaryQueryDoMethod", "SELECT COUNT(*) AS C FROM sys.procedures WHERE name='PDA_SMTKittingShiftSummaryQueryDoMethod'", 1),
        ("报表元对象 SMTKittingAuditReport", "SELECT COUNT(*) AS C FROM dbo.SysMetadata WHERE MetadataName='SMTKittingAuditReport'", 1),
        ("元字段组 3 个", "SELECT COUNT(*) AS C FROM dbo.SysMetadataFieldGroup g JOIN dbo.SysMetadata m ON RTRIM(g.MetadataId)=RTRIM(m.MetadataId) WHERE m.MetadataName='SMTKittingAuditReport'", 3),
    ],
    "Push": [
        ("配置 SMTKittingPushEnabled", "SELECT COUNT(*) AS C FROM dbo.SysParameter WHERE ParameterName='SMTKittingPushEnabled'", 1),
        ("配置 SMTKittingPushWXKey", "SELECT COUNT(*) AS C FROM dbo.SysParameter WHERE ParameterName='SMTKittingPushWXKey'", 1),
        ("配置 SMTKittingPushWorkCodes", "SELECT COUNT(*) AS C FROM dbo.SysParameter WHERE ParameterName='SMTKittingPushWorkCodes'", 1),
    ],
}


def main():
    env = sys.argv[1]
    wanted = sys.argv[2].split(",") if len(sys.argv) > 2 else list(FEATURES.keys())

    conn = connect(env)
    cur = conn.cursor()
    cur.execute("SELECT DB_NAME() AS Db")
    print(f"=== verify {env} / {cur.fetchone()['Db']}")
    print(f"    检查功能: {wanted}")
    print()

    failed = 0
    total = 0
    for feat in wanted:
        if feat not in FEATURES:
            print(f"[{feat}] 未知功能，跳过")
            continue
        print(f"[{feat}]")
        for label, sql, expect in FEATURES[feat]:
            try:
                cur.execute(sql)
                got = cur.fetchone()["C"]
            except Exception as e:  # noqa: BLE001
                print(f"    FAIL  {label}  查询报错: {e}")
                failed += 1
                total += 1
                continue
            total += 1
            ok = int(got) >= expect
            if not ok:
                failed += 1
            print(f"    {'PASS ' if ok else 'FAIL '} {label}  (期望>={expect}, 实际 {got})")
        print()

    print(f"=== {total - failed}/{total} 通过")
    conn.close()
    if failed:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
