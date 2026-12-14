
-- =============================================
-- Author:		<HH0102>
-- Create date: <06  4 2021  4:01PM>
-- Description:	为OrBitUserDialog创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrBitUserDialogTreeView]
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

	DECLARE @DialogCode NVARCHAR(50)=''

	DECLARE @TempTableA1 TABLE(
		MetadataName NVARCHAR(100),
		DialogCode NVARCHAR(100)
	)

	DECLARE @TempTableA2 TABLE(
		MetadataName VARCHAR(MAX),
		DialogCode NVARCHAR(100)
	)

	DECLARE @TempTableB1 TABLE(
		MESTxnObjectName NVARCHAR(100),
		DialogCode NVARCHAR(100)
	)

	DECLARE @TempTableB2 TABLE(
		MESTxnObjectName VARCHAR(MAX),
		DialogCode NVARCHAR(100)
	)


	IF @I_PKId<>'' 
	BEGIN
		SELECT @DialogCode=ISNULL(OrBitUserDialog.DialogCode,'') FROM dbo.OrBitUserDialog WHERE OrBitUserDialog.OrBitUserDialogId=@I_PKId
	END


	--SysMetadataMethod
	INSERT INTO @TempTableA1
	     (
	         MetadataName,
	         DialogCode
	     )
	SELECT DISTINCT SysMetadata.MetadataName,SysMetadataMethod.UDialogParameter
	FROM  dbo.SysMetadataMethod
	INNER JOIN dbo.SysMetadataFieldGroup ON SysMetadataMethod.MetadataFieldGroupId = SysMetadataFieldGroup.MetadataFieldGroupId
	INNER JOIN dbo.SysMetadata ON SysMetadataFieldGroup.MetadataId = SysMetadata.MetadataId
	WHERE (@DialogCode='' OR SysMetadataMethod.UDialogParameter=@DialogCode) AND ISNULL( SysMetadataMethod.UDialogParameter,'')<>''

	INSERT INTO @TempTableA2
			(
				MetadataName,
				DialogCode
			)
	SELECT LEFT(TA.MetadataName,LEN(TA.MetadataName) -1) AS MetadataName, TA.DialogCode
	FROM (
	SELECT TA.DialogCode ,STUFF((SELECT TB.MetadataName +'、' FROM   @TempTableA1 AS TB WHERE TA.DialogCode = TB.DialogCode
					FOR XML PATH('')),1,0,'') AS MetadataName
	FROM @TempTableA1 AS TA
	GROUP BY TA.DialogCode
	) AS TA


	--MESTxnObjectMethod
	INSERT INTO @TempTableB1
	     (
	         MESTxnObjectName,
	         DialogCode
	     )
	SELECT DISTINCT MESTxnObject.MESTxnObjectName,MESTxnObjectMethod.UDialogParameter
	FROM  dbo.MESTxnObjectMethod
	INNER JOIN dbo.MESTxnObject ON MESTxnObjectMethod.MESTxnObjectId = MESTxnObject.MESTxnObjectId
	WHERE (@DialogCode='' OR MESTxnObjectMethod.UDialogParameter=@DialogCode) AND ISNULL( MESTxnObjectMethod.UDialogParameter,'')<>''

	INSERT INTO @TempTableB2
			(
				MESTxnObjectName,
				DialogCode
			)
	SELECT LEFT(TA.MESTxnObjectName,LEN(TA.MESTxnObjectName) -1) AS MESTxnObjectName, TA.DialogCode
	FROM (
	SELECT TA.DialogCode ,STUFF((SELECT TB.MESTxnObjectName +'、' FROM   @TempTableB1 AS TB WHERE TA.DialogCode = TB.DialogCode
					FOR XML PATH('')),1,0,'') AS MESTxnObjectName
	FROM @TempTableB1 AS TA
	GROUP BY TA.DialogCode
	) AS TA




	--return page
	IF @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	BEGIN
		SELECT  OrBitUserDialog.OrBitUserDialogId,
				CASE OrBitUserDialog.PluginType WHEN '1' THEN '元对象'
					 WHEN '2' THEN 'MES事务对象'
					 ELSE '' END AS PluginType,
				OrBitUserDialog.DialogCode,
				OrBitUserDialog.DialogName,
				A.MetadataName,
				B.MESTxnObjectName,
				OrBitUserDialog.CreateDate,
				OrBitUserDialog.CreateUserName,
				CASE OrBitUserDialog.PluginType WHEN '1' THEN '[PluginType:X(0,238,118)Z]'
					WHEN '2' THEN '[PluginType:X(0,229,238)Z]'
					ELSE '' END AS ColorControlId
		FROM        dbo.OrBitUserDialog
		LEFT JOIN @TempTableA2  A ON OrBitUserDialog.DialogCode = A.DialogCode
		LEFT JOIN @TempTableB2 B ON OrBitUserDialog.DialogCode = B.DialogCode
		WHERE OrBitUserDialog.OrBitUserDialogId=@I_PKId 
		RETURN 0
	END
		

	--向前台返回所有的数据时执行
	SELECT  OrBitUserDialog.OrBitUserDialogId,
			CASE OrBitUserDialog.PluginType WHEN '1' THEN '元对象'
					 WHEN '2' THEN 'MES事务对象'
					 ELSE '' END AS PluginType,
			OrBitUserDialog.DialogCode,
			OrBitUserDialog.DialogName, 
			A.MetadataName,
			B.MESTxnObjectName,
			OrBitUserDialog.CreateDate,
			OrBitUserDialog.CreateUserName,
			CASE OrBitUserDialog.PluginType WHEN '1' THEN '[PluginType:X(0,238,118)Z]'
				 WHEN '2' THEN '[PluginType:X(0,229,238)Z]'
				 ELSE '' END AS ColorControlId
	FROM        dbo.OrBitUserDialog
	LEFT JOIN @TempTableA2  A ON OrBitUserDialog.DialogCode = A.DialogCode
	LEFT JOIN @TempTableB2 B ON OrBitUserDialog.DialogCode = B.DialogCode
	ORDER BY OrBitUserDialog.PluginType ASC,OrBitUserDialog.OrBitUserDialogId
	RETURN 0
END




