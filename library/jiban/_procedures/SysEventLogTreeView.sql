

-- =============================================
-- Author:		<OBit Team >
-- Create date: <2008.8.8>
-- Description:	<获取事件日志SysEventLog导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[SysEventLogTreeView]  
@I_PlugInCommand varchar(5)='',			--插件命令
@I_OrBitUserId char(12)='',				--用户ID
@I_OrBitUserName nvarchar(100)='',		--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',		--资源名
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_PKId char(12)='',					--主键
@I_ParentPKId char(12)='',				--用于过滤的上级主键
@I_Parameter nvarchar(100)=''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

if ltrim(@I_FiltCondition)=''
begin
	SELECT     SysEventLog.EventLogId, SysParameter.ParameterDescription AS EventType, SysEventLog.CreateDate, SysEventLog.SysApplicationName, 
						  SysEventLog.EventObject, SysEventLog.WindowsUser, SysEventLog.OrBitUser, SysEventLog.Computer, SysEventLog.IPAddress 
	FROM         SysEventLog INNER JOIN
						  SysParameter ON SysEventLog.EventType = SysParameter.ParameterValue
	WHERE     (SysParameter.ParameterName = '[Event Type]')
	return 0
end


		--开始处理分页模式,所有的分页实现必须基于PKID
		--@I_FiltCondition传回的分页数据格式为 @PageMode + @TopId +@EndId


		declare @PageMode char(1) --翻页模式 0-首次执行,1-下翻一页,2-上翻一页,3-刷新当前页,4-针对子导航树的处理，5-末页
		declare @TopId char(12)   --由前台返回的首行PKID
		declare @EndId char(12)   --由前台反回的末行PKID

		set @PageMode=substring(@I_FiltCondition,1,1)
		set @TopId=substring(@I_FiltCondition,2,12)
		set @EndId=substring(@I_FiltCondition,14,12)


		--首次执行
		if @PageMode='0'
		begin
			select Top 1000 SysEventLog.EventLogId, SysParameter.ParameterDescription AS EventType, SysEventLog.CreateDate, SysEventLog.SysApplicationName, 
						  SysEventLog.EventObject, SysEventLog.WindowsUser, SysEventLog.OrBitUser, SysEventLog.Computer, SysEventLog.IPAddress   
			FROM         SysEventLog INNER JOIN
									  SysParameter ON SysEventLog.EventType = SysParameter.ParameterValue
				WHERE     (SysParameter.ParameterName = '[Event Type]')
			return 0
		end


		----下一页
		if @PageMode='1'
		begin
			if exists(Select top 1 EventLogId from SysEventLog
						where EventLogId>@EndId)
			begin
				SELECT top 1000 SysEventLog.EventLogId, SysParameter.ParameterDescription AS EventType, SysEventLog.CreateDate, SysEventLog.SysApplicationName, 
						  SysEventLog.EventObject, SysEventLog.WindowsUser, SysEventLog.OrBitUser, SysEventLog.Computer, SysEventLog.IPAddress 
				FROM   SysEventLog INNER JOIN
									  SysParameter ON SysEventLog.EventType = SysParameter.ParameterValue
				where  EventLogId>@EndId and (SysParameter.ParameterName = '[Event Type]')	
				return 0
			end
		end

		--上一页
		if @PageMode='2'
		begin
			if exists(Select top 1 EventLogId from SysEventLog
						where EventLogId<@TopId)
			begin 
				select * from (
					SELECT top 1000 SysEventLog.EventLogId, SysParameter.ParameterDescription AS EventType, SysEventLog.CreateDate, SysEventLog.SysApplicationName, 
						  SysEventLog.EventObject, SysEventLog.WindowsUser, SysEventLog.OrBitUser, SysEventLog.Computer, SysEventLog.IPAddress 
					FROM         SysEventLog INNER JOIN
									  SysParameter ON SysEventLog.EventType = SysParameter.ParameterValue
					where EventLogId<@TopId and (SysParameter.ParameterName = '[Event Type]')
					ORDER BY EventLogId desc
					) as xTable 
					Order by EventLogId
					return 0
			end
		end

	    --最末一页
		if @PageMode='5'
		begin
				select * from (
					SELECT top 1000 SysEventLog.EventLogId, SysParameter.ParameterDescription AS EventType, SysEventLog.CreateDate, SysEventLog.SysApplicationName, 
						  SysEventLog.EventObject, SysEventLog.WindowsUser, SysEventLog.OrBitUser, SysEventLog.Computer, SysEventLog.IPAddress 
					FROM         SysEventLog INNER JOIN
									  SysParameter ON SysEventLog.EventType = SysParameter.ParameterValue
					where (SysParameter.ParameterName = '[Event Type]')
					ORDER BY EventLogId desc
					) as xTable 
					Order by EventLogId
					return 0
		end


		--刷新相当页
		SELECT top 1000 SysEventLog.EventLogId, SysParameter.ParameterDescription AS EventType, SysEventLog.CreateDate, SysEventLog.SysApplicationName, 
						  SysEventLog.EventObject, SysEventLog.WindowsUser, SysEventLog.OrBitUser, SysEventLog.Computer, SysEventLog.IPAddress 
		FROM         SysEventLog  INNER JOIN
									  SysParameter ON SysEventLog.EventType = SysParameter.ParameterValue
		where EventLogId >= @TopId and (SysParameter.ParameterName = '[Event Type]')
		return 0




END


