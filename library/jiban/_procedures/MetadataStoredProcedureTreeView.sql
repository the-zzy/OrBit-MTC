



-- =============================================
-- Author:		<Henry Huang>
-- Create date: <9 20 2010  5:31PM>
-- Description:	为MESTxnObject的存储过程创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MetadataStoredProcedureTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = ''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
    DECLARE @TreeView NVARCHAR(100);
    DECLARE @SubTreeView NVARCHAR(100);
    DECLARE @MainView NVARCHAR(100);
    DECLARE @MainSave NVARCHAR(100);
    DECLARE @MainDelete NVARCHAR(100);

    SELECT  @TreeView = TreeView, @SubTreeView = SubTreeView, @MainView = MainView, @MainSave = MainSave,
            @MainDelete = MainDelete
    FROM    SysMetadata
    WHERE   MetadataId = @I_ParentPKId;

    SELECT  @TreeView AS 'StoredProcedureId', 'TreeView' AS 'Controler', @TreeView AS 'StoredProcedure'
    UNION ALL
    SELECT  @SubTreeView AS 'StoredProcedureId', 'SubTreeView' AS 'Controler', @SubTreeView AS 'StoredProcedure'
    UNION ALL
    SELECT  @MainView AS 'StoredProcedureId', 'MainView' AS 'Controler', @MainView AS 'StoredProcedure'
    UNION ALL
    SELECT  @MainSave AS 'StoredProcedureId', 'MainSave' AS 'Controler', @MainSave AS 'StoredProcedure'
    UNION ALL
    SELECT  @MainDelete AS 'StoredProcedureId', 'MainDelete' AS 'Controler', @MainDelete AS 'StoredProcedure'; 


    RETURN 0;
END;



