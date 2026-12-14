-- =============================================
-- Author:		<terry>
-- Create date: <10 22 2013  4:20PM>
-- Description:	为KanBanItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[KanBanItem_DIP_Setting_TreeView]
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

	IF @I_ParentPKId<>''
	BEGIN
		SELECT a.KanBanItemId,
		   ItemType, 
		   ItemName,
		   CASE WHEN CHARINDEX('Demo',ItemName)>0 THEN '[ItemName:Y(0,0,139)]' 
				ELSE '[ItemName:Z]' END AS ColorControlId
		FROM  dbo.KanBanItem a
		INNER JOIN dbo.KanBan_KanBanItem b ON a.KanBanItemId = b.KanBanItemId
		WHERE b.KanBanId = @I_ParentPKId AND a.ItemName LIKE '%炉温曲线%'
		ORDER BY ItemType,ItemName

		RETURN 0
	END
	
	
	IF @I_PKId<>''
	BEGIN
		SELECT    
		   KanBanItemId,
		   ItemType, 
		   ItemName,
		    CASE WHEN CHARINDEX('Demo',ItemName)>0 THEN '[ItemName:Y(0,0,139)]' 
				ELSE '[ItemName:Z]' END AS ColorControlId
		FROM  dbo.KanBanItem
		WHERE KanBanItemId=@I_PKId AND ItemName LIKE '%炉温曲线%'

		RETURN 0
	END
	
	SELECT a.KanBanItemId,
		   ItemType, 
		   ItemName,
		   CASE WHEN CHARINDEX('Demo',ItemName)>0 THEN '[ItemName:Y(0,0,139)]' 
				ELSE '[ItemName:Z]' END AS ColorControlId
	FROM  dbo.KanBanItem a
	INNER JOIN dbo.KanBan_KanBanItem b ON a.KanBanItemId = b.KanBanItemId
	WHERE b.KanBanId = @I_ParentPKId AND a.ItemName LIKE '%炉温曲线%'
	ORDER BY ItemType,ItemName
	RETURN 0
END
