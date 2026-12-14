-- =============================================
-- 需求：值班/早班排班维护页（基板正式库 jiban-mes-prod）
-- 修复：ObjectScript 换行统一成 CRLF
--
-- 背景（2026-12-14 实证）：
--   库里所有既有 ObjectScript 都是 CRLF；本对象此前写入的是 LF-only，
--   客户端按 Windows 换行解析脚本，LF 版脚本静默不执行
--   → 现场表现为底部一行日志都没有、脚本加的「编辑」列不出现。
--
-- 为什么用 REPLACE 而不是直接写 CRLF 字面量：
--   publish_sql 走文件传输会把 \r 吃掉，写进去还是 LF。
--   这里只对库内已有的 LF 做转换，与文件换行无关。
--
-- 幂等：可重跑（先把 CRLF 归一成 LF，再统一转 CRLF）
-- =============================================

SET NOCOUNT ON;

UPDATE dbo.MESTxnObject
SET    ObjectScript = REPLACE(REPLACE(ObjectScript, NCHAR(13), N''), NCHAR(10), NCHAR(13) + NCHAR(10))
WHERE  MESTxnObjectName = N'DutySchedule'
  AND  LEN(ISNULL(ObjectScript, N'')) > 0;

SELECT RTRIM(MESTxnObjectName) AS ObjectName,
       LEN(ObjectScript)                                  AS TotalLen,
       LEN(REPLACE(ObjectScript, NCHAR(13), N''))         AS NoCR_Len,
       CASE WHEN ObjectScript LIKE N'%' + NCHAR(13) + N'%' THEN N'CRLF' ELSE N'LF_only' END AS LineEnding
FROM   dbo.MESTxnObject WITH(NOLOCK)
WHERE  MESTxnObjectName = N'DutySchedule';
GO
