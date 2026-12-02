-- 总装正式 OrBitXIZC · QMS_GetLineMatReturnData_remote（墨西哥转发壳）部署后核对
-- 走 src/tvverify.sh（只读 + 事务回滚）
SET NOCOUNT ON;

-- ① 对象状态：修改时间 / 正文长度 / 特征串
SELECT o.name,
       CONVERT(VARCHAR(23), o.modify_date, 121) AS modify_date,
       LEN(m.definition) AS deflen,
       CHARINDEX('BEGIN TRY', m.definition) AS pos_try,                -- 期望 > 0
       CHARINDEX('RETURN -1', m.definition) AS pos_ret_neg1,          -- 期望 > 0
       CHARINDEX('EXEC @rc =', m.definition) AS pos_exec_rc,          -- 期望 > 0（判远程返回码）
       CHARINDEX('@I_ReturnMessage = @msg OUTPUT', m.definition) AS pos_out_msg -- 期望 0（不跨库传 OUTPUT）
FROM sys.objects o
JOIN sys.sql_modules m ON m.object_id = o.object_id
WHERE o.name = 'QMS_GetLineMatReturnData_remote';

-- ② 正常区间：期望 rc=0、消息 ServerMessage:操作成功，并返回报表网格
DECLARE @msg NVARCHAR(MAX);
DECLARE @rc  INT;

EXEC @rc = dbo.QMS_GetLineMatReturnData_remote
     @I_ReturnMessage = @msg OUTPUT,
     @StartDate = '2026-01-01',
     @EndDate   = '2027-01-01';

SELECT @rc AS return_code, @msg AS return_message;

-- ③ 参数非法（开始 > 结束）：期望 rc=-1
DECLARE @msg2 NVARCHAR(MAX);
DECLARE @rc2  INT;

EXEC @rc2 = dbo.QMS_GetLineMatReturnData_remote
     @I_ReturnMessage = @msg2 OUTPUT,
     @StartDate = '2027-01-01',
     @EndDate   = '2026-01-01';

SELECT @rc2 AS return_code_bad_range, @msg2 AS return_message_bad_range;

-- ④ 日期不给：期望 rc=-1（旧版这里会继续跑远程并静默返回 0）
DECLARE @msg3 NVARCHAR(MAX);
DECLARE @rc3  INT;

EXEC @rc3 = dbo.QMS_GetLineMatReturnData_remote
     @I_ReturnMessage = @msg3 OUTPUT;

SELECT @rc3 AS return_code_no_date, @msg3 AS return_message_no_date;

-- ⑤ 异常日志：本过程不应有 CATCH 记录
SELECT TOP 20 SqlProcedureIssueLogId, ProcName, IssueType, StepCode, ErrNumber, ErrLine, ErrMessage, CreateDate
FROM dbo.SqlProcedureIssueLog
WHERE ProcName = N'QMS_GetLineMatReturnData_remote'
ORDER BY SqlProcedureIssueLogId DESC;
