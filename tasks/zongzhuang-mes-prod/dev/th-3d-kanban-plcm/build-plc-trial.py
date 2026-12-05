"""Build a read-only preview batch from the total assembly Flash procedure."""

import re
from pathlib import Path

directory = Path(__file__).resolve().parent
source_file = directory.parents[3] / "var/procs/zongzhuang-mes-prod/WebAPI_THKanbanFlash.sql"
source = source_file.read_text(encoding="utf-8")
body = source.split("\nAS\nBEGIN\n", 1)[1]
body, replacements = re.subn(
    r"    RETURN 0;\s*\nEND\s*$", "", body,
)
assert replacements == 1

slot_marker = "WHEN 3 THEN 4 WHEN 4 THEN 4 WHEN 5 THEN 4 WHEN 7 THEN 2 END\n            ) u"
assert body.count(slot_marker) == 1
body = body.replace(slot_marker, """WHEN 3 THEN 4 WHEN 4 THEN 4 WHEN 5 THEN 4 WHEN 7 THEN 2 END

        UNION ALL
        -- Temporary preview positions. Slot 3 remains assigned to the existing warehouse.
        SELECT p.sn, N'PLC ' + p.sn, p.floor, 'PLC', p.pos
        FROM (VALUES ('3007667', 3, 1), ('SZ4F1M', 4, 1), ('SZ4F8-1M', 4, 2),
                     ('SZ5F1M', 5, 1), ('SZ5F7M', 5, 2)) p(sn, floor, pos)
            ) u""")
read_marker = "WHERE m.src = 'TV' AND d3.SN = m.sn"
assert body.count(read_marker) == 1
body = body.replace(read_marker, read_marker + """
                UNION ALL
                SELECT t.ReadValue, h.ReadValue, NULL, NULL,
                       CASE WHEN t.UpdateTime <= h.UpdateTime THEN t.UpdateTime ELSE h.UpdateTime END
                FROM dbo.PLC_ReadAndWrite p
                CROSS APPLY (
                    SELECT TOP (1) i.ReadValue, i.UpdateTime
                    FROM dbo.PLC_ReadAndWriteItem i
                    WHERE i.PLC_ReadAndWriteId = p.PLC_ReadAndWriteId
                      AND i.AddressRW = N'D12' AND i.IsEnable = 1 AND i.IsCancel = 0
                    ORDER BY i.UpdateTime DESC, i.PLC_ReadAndWriteItemId
                ) t
                CROSS APPLY (
                    SELECT TOP (1) i.ReadValue, i.UpdateTime
                    FROM dbo.PLC_ReadAndWriteItem i
                    WHERE i.PLC_ReadAndWriteId = p.PLC_ReadAndWriteId
                      AND i.AddressRW = N'D14' AND i.IsEnable = 1 AND i.IsCancel = 0
                    ORDER BY i.UpdateTime DESC, i.PLC_ReadAndWriteItemId
                ) h
                WHERE m.src = 'PLC' AND p.EquipmentNumber = m.sn AND p.IsCancel = 0""")
header = """-- Read-only HTML preview derived from total assembly WebAPI_THKanbanFlash.
DECLARE @OrBitUserName NVARCHAR(100) = N'', @ResourceName NVARCHAR(100) = N'',
        @UserParameter NVARCHAR(MAX) = N'', @UserData NVARCHAR(MAX) = N'',
        @OfflineMin INT = 180, @Chunked BIT = 0;
"""
(directory / "test-production-plc.sql").write_text(header + body, encoding="utf-8")
