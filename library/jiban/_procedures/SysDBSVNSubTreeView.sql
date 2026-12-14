
-- =============================================
-- Author:		<HH0102>
-- Create date: <12 03 2020 10:00AM>
-- Description:	为SysDBSVN创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SysDBSVNSubTreeView]
@I_ReturnMessage NVARCHAR(MAX)='' OUTPUT,  --返回的信息,支持多语言
@I_LanguageId CHAR(1)='1',				--客户端传入的语言ID
@I_PlugInCommand VARCHAR(5)='',		--插件命令
@I_FiltCondition	NVARCHAR(MAX)='',	--过滤条件表达式
@I_OrBitUserId CHAR(12)='',			--用户ID
@I_OrBitUserName NVARCHAR(100)='',	--用户名
@I_ResourceId	CHAR(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName NVARCHAR(100)='',	--资源名
@I_PKId CHAR(12) ='',				--主键
@I_ParentPKId CHAR(12)='',			--父级主键
@I_Parameter NVARCHAR(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	IF @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	BEGIN
		SELECT SysDBSVN.SysDBSVNID,
			   SysDBSVN.EventType,
			   SysDBSVN.ObjectName AS SysObjectName,
			   SysDBSVN.ObjectType AS SysObjectType,
			   CONVERT(VARCHAR(20), SysDBSVN.EventDate, 120) AS EventDate,
			   SysDBSVN.DevUser+' '+ISNULL(SysUser2.UserDescription,'') AS DevUser,
			   SysDBSVN.LoginName,
			   SysDBSVN.IP,
			   SysDBSVN.HostName,
			   SysDBSVN.DBName,
			   SysDBSVN.ApplicationProgram
		FROM dbo.SysDBSVN
		LEFT JOIN dbo.SysUser SysUser2 ON SysDBSVN.DevUser=SysUser2.UserName
		WHERE SysDBSVN.SysDBSVNID=@I_PKId 
		RETURN 0
	END


	DECLARE @ObjectName VARCHAR(256)=''
	DECLARE @ObjectType VARCHAR(25)=''

	SELECT 
		@ObjectType=SysDBSVN.ObjectType,
		@ObjectName=SysDBSVN.ObjectName
	FROM dbo.SysDBSVN
	WHERE SysDBSVN.SysDBSVNID=@I_ParentPKId

	--向前台返回所有的数据时执行
	SELECT  SysDBSVN.SysDBSVNID,
			ROW_NUMBER() OVER(ORDER BY SysDBSVN.EventDate) AS ReversionNO,
			SysDBSVN.EventType,
			SysDBSVN.ObjectName AS SysObjectName,
			SysDBSVN.ObjectType AS SysObjectType,
			CONVERT(VARCHAR(20), SysDBSVN.EventDate, 120) AS EventDate,
			SysDBSVN.DevUser+' '+ISNULL(SysUser2.UserDescription,'') AS DevUser,
			SysDBSVN.LoginName,
			SysDBSVN.IP,
			SysDBSVN.HostName,
			SysDBSVN.DBName,
			SysDBSVN.ApplicationProgram
	FROM dbo.SysDBSVN
	LEFT JOIN dbo.SysUser SysUser2 ON SysDBSVN.DevUser=SysUser2.UserName
	WHERE SysDBSVN.ObjectName=@ObjectName AND SysDBSVN.ObjectType=@ObjectType
	ORDER BY ReversionNO DESC

	RETURN 0
END





