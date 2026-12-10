-- =============================================
-- 需求：值班/早班排班维护页（基板正式库 jiban-mes-prod）
-- 客户端脚本入库（MESTxnObject.ObjectScript）
-- ⚠️ 参数化写入，不要做 Replace("'", "''")：客户端读到 ''0'' 会报 CS1011
-- 用法：把 ObjectScript.cs 的内容整段复制进下面的 @Script 变量再执行
--      或用 apply_object_script.py（参照 tooling-auto-replenish/tools/）
-- =============================================

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @ObjectName NVARCHAR(200) = N'DutySchedule';
DECLARE @Script NVARCHAR(MAX) = N'';

-- >>> 这里贴 ObjectScript.cs 的完整内容 <<<

IF @Script = N''
BEGIN
    RAISERROR(N'@Script 为空，请先贴入 ObjectScript.cs 的内容', 16, 1);
    RETURN;
END;

UPDATE dbo.MESTxnObject
SET    ObjectScript = @Script
WHERE  MESTxnObjectName = @ObjectName;

SELECT RTRIM(MESTxnObjectName) AS ObjectName, LEN(ISNULL(ObjectScript, N'')) AS ScriptLen
FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = @ObjectName;
GO
