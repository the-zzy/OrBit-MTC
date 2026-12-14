-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取数据库在线用户主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[SysEventOnlineMainView]
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	SET NOCOUNT ON;

	-- cleanup
	if (object_id(N'tempdb..#snapshot_processinfo') is not null) 
	   exec(N'drop table #snapshot_processinfo')  
	if (object_id(N'tempdb..#snapshot_lockinfo' ) is not null)  
	   exec(N'drop table #snapshot_lockinfo' )  
	if (object_id(N'tempdb..#snapshot_processinfofltr') is not null)  
	   exec(N'drop table #snapshot_processinfofltr')  


	-- build snapshot containing info about processes #snapshot_processinfo
	select 
	   [Process ID]    = p.spid, 
	   [IsSystemProcess] = case when s.is_user_process = 1 then 0 else 1 end, 
	   [User]          = p.loginame,   [Database]      = ISNULL(db_name(p.dbid),N''), 
	   [Status]        = p.status, 
	   [Open Transactions] = p.open_tran, 
	   [Command]       = p.cmd, 
	   [Application]   = p.program_name, 
	   [Wait Time]     = p.waittime, 
	   [Wait Type]     = case when p.waittype = 0 
						 then N'' 
						 else p.lastwaittype 
						 end, 
	   [Wait Resource] = case when p.waittype = 0 
						 then N'' 
						 else p.waitresource 
						 end, 
	   [CPU]           = p.cpu, 
	   [Physical IO]   = p.physical_io, 
	   [Memory Usage]  = p.memusage, 
	   [Login Time]    = p.login_time, 
	   [Last Batch]    = p.last_batch, 
	   [Host]          = p.hostname, 
	   [Net Library]   = p.net_library, 
	   [Net Address]   = p.net_address, 
	   [Blocked By]    = p.blocked, 
	   [Blocking]      = 0, 
	   [Execution Context ID] = p.ecid, 
	   [ID] = IDENTITY(int, 1, 1), 
	   [ROW ID] = 0 
	into #snapshot_processinfo 
	from master.dbo.sysprocesses p, master.sys.dm_exec_sessions s 
	   with (NOLOCK) 
	   where p.spid = s.session_id 
	   order by p.spid 

	update #snapshot_processinfo 
	set [ROW ID] = [ID] 


	-- build snapshot containing info about locks (9.0 metadata) (#snapshot_lockinfo)
	select  
	   [Database]      = ISNULL(db_name(resource_database_id),N'(内部数据库)') ,  
	   [Schema]        = Convert(nvarchar(386),N'') ,  
	   [Object]        = Convert(nvarchar(400),N'(内部)') ,  
	*  
	into #snapshot_lockinfo 
	from sys.dm_tran_locks l 
	   with (NOLOCK) 
	   where resource_database_id not in    ( select resource_database_id from sys.dm_tran_locks        where resource_subtype = 'BULKOP_BACKUP_DB'      union select database_id from sys.databases where has_dbaccess(name)=0)   order by l.request_session_id 


	select [Process ID] as ProcessId,[User],[Host],[DataBase],[Status]
	[Application],[Net Address],[CPU],[Physical IO],[Memory Usage],
	[Login Time],[Last Batch],[Command] from #snapshot_processinfo 
	Where [Process ID]= @I_PKId  and IsSystemProcess=0



END
