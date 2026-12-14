SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @ObjectName NVARCHAR(200) = N'DutySchedule';
DECLARE @Script NVARCHAR(MAX) = N'using System;
using System.Windows.Forms;

namespace ScriptProj
{
    public class OrBitClass
    {
        public OrBitScript.OrBitAPI Scripter = new OrBitScript.OrBitAPI();

        public void ScriptLoad()
        {
            Scripter.ShowMessage("[DutySchedule最小脚本] ScriptLoad 已执行 OK", false);
        }

        public void TabActive()
        {
            Scripter.ShowMessage("[DutySchedule最小脚本] TabActive 已执行 OK", false);
        }

        public void ButtonClick(string ButtonName)
        {
            Scripter.ShowMessage("[DutySchedule最小脚本] ButtonClick=" + ButtonName, false);
        }

        public bool ButtonClickBefore(string ButtonName)
        {
            return true;
        }
    }
}
';

IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObject WITH(NOLOCK) WHERE MESTxnObjectName = @ObjectName)
BEGIN
    RAISERROR(N'找不到事务对象 %s，未写入脚本', 16, 1, @ObjectName);
    RETURN;
END;

UPDATE dbo.MESTxnObject
SET    ObjectScript = @Script
WHERE  MESTxnObjectName = @ObjectName;

SELECT RTRIM(MESTxnObjectName) AS ObjectName,
       LEN(ISNULL(ObjectScript, N'')) AS ScriptLen
FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = @ObjectName;
GO