DECLARE @SessionID INT = NULL;

SELECT
    SPID = er.session_id,
    KillID = 'KILL ' + CAST(er.session_id AS VARCHAR(100)),
    InputBufferCommand = 'DBCC INPUTBUFFER (' + CAST(er.session_id AS VARCHAR(100)) + ')',
    Status = ses.status,
    [Login] = ses.login_name,
    Host = ses.host_name,
    KKKill = CASE WHEN er.blocking_session_id > 0
                  THEN 'KILL ' + CAST(er.blocking_session_id AS VARCHAR(100)) END,
    BlkBy = er.blocking_session_id,
    DBName = DB_NAME(er.database_id),
    CommandType = er.command,
    SQLStatement = st.text,
    ObjectName = OBJECT_NAME(st.objectid, st.dbid),
    ElapsedMS = er.total_elapsed_time,
    CPUTime = er.cpu_time,
    IOReads = er.logical_reads + er.reads,
    IOWrites = er.writes,
    LastWaitType = er.last_wait_type,
    StartTime = er.start_time,
    Protocol = con.net_transport,
    ConnectionWrites = con.num_writes,
    ConnectionReads = con.num_reads,
    ClientAddress = con.client_net_address,
    Authentication = con.auth_scheme
FROM sys.dm_exec_requests AS er
OUTER APPLY sys.dm_exec_sql_text(er.sql_handle) AS st
LEFT JOIN sys.dm_exec_sessions AS ses ON ses.session_id = er.session_id
LEFT JOIN sys.dm_exec_connections AS con ON con.session_id = ses.session_id
WHERE ((er.session_id > 50 AND @SessionID IS NULL) OR er.session_id = @SessionID)
    AND DB_NAME(er.database_id) IN ('OrBitXICH', 'OrBitXIZC')
ORDER BY er.total_elapsed_time DESC, er.session_id;
