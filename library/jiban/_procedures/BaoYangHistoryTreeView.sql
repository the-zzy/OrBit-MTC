 
CREATE PROCEDURE [dbo].[BaoYangHistoryTreeView]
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

SELECT   MaintenanceWorkHistoryId, ITEM AS '项目', MPOSIT AS '保养位置', Base AS '基准', MaintenanceRecord AS '维护记录', 
                Result AS '判断结果', RecordNM AS '记录人',CONVERT(NVARCHAR(20),MaintenanceWorkHistory.CreateDate,120) AS '记录时间'
FROM      MaintenanceWorkHistory
				WHERE  MaintenanceWorkHistory.EquipmentId=@I_ParentPKId  
			 
			 
	 
		RETURN 0	
			 
			
		 
END

