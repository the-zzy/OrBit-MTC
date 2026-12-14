
-- =============================================
-- Author:      <HH0102>
-- Create date: <12 02 2020 10:00AM>
-- Description: 为SysDBSVN创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SysDBSVNTreeView]
@I_ReturnMessage NVARCHAR(MAX)='' OUTPUT,  --返回的信息,支持多语言
@I_LanguageId CHAR(1)='1',                 --客户端传入的语言ID
@I_PlugInCommand VARCHAR(5)='',            --插件命令
@I_FiltCondition NVARCHAR(MAX)='',         --过滤条件表达式
@I_OrBitUserId CHAR(12)='',                --用户ID
@I_OrBitUserName NVARCHAR(100)='',         --用户名
@I_ResourceId CHAR(12)='',                 --资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName NVARCHAR(100)='',          --资源名
@I_PKId CHAR(12) ='',                      --主键
@I_ParentPKId CHAR(12)='',                 --父级主键
@I_Parameter NVARCHAR(100)='',             --插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.

@I_IsDBSerch bit =0,--是否进行数据库级参数过滤， 1执行数据库查找， 0不执行.
@DevUser NVARCHAR(50)='',
@LoginName NVARCHAR(256)='',
@HostName NVARCHAR(100)=''

AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	DECLARE @CurDate VARCHAR(20)=CONVERT(varchar(20), GETDATE(), 111)


	IF @I_IsDBSerch=1
	BEGIN
		DECLARE @QueryTable TABLE(
			ObjectType NVARCHAR(50),
			ObjectName NVARCHAR(256) PRIMARY KEY
		)

		IF ISNULL(@DevUser,'')<>''
		BEGIN
			INSERT INTO @QueryTable
			     (
			         ObjectType,
			         ObjectName
			     )
			SELECT ObjectType,A.ObjectName
			FROM
			(
				SELECT ROW_NUMBER() OVER(PARTITION BY ObjectType,ObjectName ORDER BY ObjectName) AS PartNO,
					   ObjectType,
					   ObjectName
				FROM dbo.SysDBSVN
				WHERE DevUser LIKE '%'+@DevUser+'%' --多用户开发
			)A WHERE A.PartNO=1  AND NOT EXISTS(SELECT 1 FROM @QueryTable B WHERE B.ObjectName=A.ObjectName AND B.ObjectType=A.ObjectType)
			
		END

		IF ISNULL(@LoginName,'')<>''
		BEGIN
			INSERT INTO @QueryTable
			     (
			         ObjectType,
			         ObjectName
			     )
			SELECT ObjectType,A.ObjectName
			FROM
			(
				SELECT ROW_NUMBER() OVER(PARTITION BY ObjectType,ObjectName ORDER BY ObjectName) AS PartNO,
					   ObjectType,
					   ObjectName
				FROM dbo.SysDBSVN
				WHERE LoginName=@LoginName
			)A WHERE A.PartNO=1  AND NOT EXISTS(SELECT 1 FROM @QueryTable B WHERE B.ObjectName=A.ObjectName AND B.ObjectType=A.ObjectType)
			
		END

		IF ISNULL(@HostName,'')<>''
		BEGIN 
			INSERT INTO @QueryTable
			     (
			         ObjectType,
			         ObjectName
			     )
			SELECT ObjectType,A.ObjectName
			FROM
			(
				SELECT ROW_NUMBER() OVER(PARTITION BY ObjectType,ObjectName ORDER BY ObjectName) AS PartNO,
					   ObjectType,
					   ObjectName
				FROM dbo.SysDBSVN
				WHERE HostName=@HostName
			)A WHERE A.PartNO=1 AND NOT EXISTS(SELECT 1 FROM @QueryTable B WHERE B.ObjectName=A.ObjectName AND B.ObjectType=A.ObjectType)
		END

		SELECT 
			SysDBSVN.SysDBSVNID,
			SysDBSVN.ObjectName AS SysObjectName,
			SysDBSVN.ObjectType AS SysObjectType,
			CONVERT(varchar(20), SysDBSVN.ModifyDate, 111) AS ModifyDate,
			CONVERT(varchar(8), SysDBSVN.ModifyDate, 24) AS ModifyTime,
			SysDBSVN.ModifyHost,
			IIF(CONVERT(varchar(20), SysDBSVN.ModifyDate, 111)=@CurDate,
				'[RowColor:XFZ]',''
			) AS ColorControlId
		FROM @QueryTable A
		INNER JOIN dbo.SysDBSVN ON A.ObjectName = SysDBSVN.ObjectName AND A.ObjectType = SysDBSVN.ObjectType
		WHERE SysDBSVN.IsParentLevel=1

		RETURN 0
	END


	IF @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	BEGIN
		SELECT 
			SysDBSVN.SysDBSVNID,
			SysDBSVN.ObjectName AS SysObjectName,
			SysDBSVN.ObjectType AS SysObjectType,
			CONVERT(varchar(20), SysDBSVN.ModifyDate, 111) AS ModifyDate,
			CONVERT(varchar(8), SysDBSVN.ModifyDate, 24) AS ModifyTime,
			SysDBSVN.ModifyHost,
			IIF(CONVERT(varchar(20), SysDBSVN.ModifyDate, 111)=@CurDate,
				'[RowColor:XFZ]',''
			) AS ColorControlId
		FROM dbo.SysDBSVN
		WHERE SysDBSVN.SysDBSVNID=@I_PKId 
		RETURN 0
	END

	--向前台返回所有的数据时执行
	SELECT 
		SysDBSVN.SysDBSVNID,
		SysDBSVN.ObjectName AS SysObjectName,
		SysDBSVN.ObjectType AS SysObjectType,
		CONVERT(varchar(20), SysDBSVN.ModifyDate, 111) AS ModifyDate,
		CONVERT(varchar(8), SysDBSVN.ModifyDate, 24) AS ModifyTime,
		SysDBSVN.ModifyHost,
		IIF(CONVERT(varchar(20), SysDBSVN.ModifyDate, 111)=@CurDate,
			'[RowColor:XFZ]',''
		) AS ColorControlId
	FROM dbo.SysDBSVN
	WHERE SysDBSVN.IsParentLevel=1

	RETURN 0
END




