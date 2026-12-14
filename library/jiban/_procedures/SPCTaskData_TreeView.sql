
-- =============================================
-- Author:		<bill>
-- Create date: <10 18 2012 11:21AM>
-- Description:	为SPCTask_User创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SPCTaskData_TreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键（在SPC浏览环境下，它为SPCTaskId）
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.

AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	declare @RunSQL nvarchar(max)
	Declare @SPCGetDataName nvarchar(50)
	------取得SPC数据获取存储过程
	select @SPCGetDataName=SPCGetDataName from SPCTask where SPCTaskId=@I_ParentPKId
	
	----以SQL字串方式执行此存储过程
	set @RunSQL='EXEC ['+ @SPCGetDataName +']		
		@I_LanguageId = N'''+@I_LanguageId+''',
		@I_PlugInCommand = N'''+@I_PlugInCommand+''',
		@I_OrBitUserId = N'''+@I_OrBitUserId+''',
		@I_OrBitUserName = N'''+@I_OrBitUserName+''',
		@I_ResourceId = N'''+@I_ResourceId+''',
		@I_ResourceName = N'''+@I_ResourceName+''',
		@SPCTaskId = N'''+ @I_ParentPKId +''''
	
	EXECUTE sp_executesql @RunSQL
	return 0
END