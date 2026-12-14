-- =============================================
-- Author:		<Zheng WB>
-- Create date: <2023.05.03>
-- Description:	<获取WorkCenterHoursFileItem导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[WorkCenterHoursFileItemTreeView]
@I_PlugInCommand varchar(5)='',			--插件命令
@I_OrBitUserId char(12)='',				--用户ID
@I_OrBitUserName nvarchar(100)='',		--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',		--资源名
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_PKId char(12)='',					--主键
@I_ParentPKId char(12)='',				--用于过滤的上级主键
@I_Parameter nvarchar(100)=''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED



	if @I_PKId<>''
	begin
		SELECT b.Factory,b.WorkingSection,c.Station,c.EmployeeNum,b.IsEnable,b.Operator,b.CreateDate 
		FROM WorkCenterHoursFile a 
		INNER JOIN dbo.ProcessFileMaintenance b ON  b.ProcessFileMaintenanceId = a.ProcessFileMaintenanceId
		INNER JOIN dbo.ProcessFileMaintenanceItem c ON c.ProcessFileMaintenanceId = b.ProcessFileMaintenanceId
		WHERE a.WorkCenterHoursFileId = @I_PKId

		return 0
	end
		SELECT b.Factory,b.WorkingSection,c.Station,c.EmployeeNum,b.IsEnable,b.Operator,b.CreateDate 
		FROM WorkCenterHoursFile a 
		INNER JOIN dbo.ProcessFileMaintenance b ON  b.ProcessFileMaintenanceId = a.ProcessFileMaintenanceId
		INNER JOIN dbo.ProcessFileMaintenanceItem c ON c.ProcessFileMaintenanceId = b.ProcessFileMaintenanceId
		WHERE a.WorkCenterHoursFileId = @I_ParentPKId

		

	RETURN 0
END
