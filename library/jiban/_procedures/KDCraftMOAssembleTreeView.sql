
-- =============================================
-- Author:		<1001942>
-- Create date: <08 21 2023  3:37PM>
-- Description:	为KDCraftMOAssemble创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[KDCraftMOAssembleTreeView]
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

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  KDCraftMOAssembleId, AssembleProject, AssemblyRequirement, AssembleDescription
        FROM    dbo.KDCraftMOAssemble
        WHERE   KDCraftMOAssembleId = @I_PKId; 

        RETURN 0;
    END;

    IF @I_ParentPKId <> ''
    BEGIN
        SELECT  KDCraftMOAssembleId, AssembleProject, AssemblyRequirement, AssembleDescription
        FROM    dbo.KDCraftMOAssemble
        WHERE   KDCraftMOSettingId = @I_ParentPKId;

        RETURN 0;
    END;

			
	--向前台返回所有的数据时执行
    SELECT  *
    FROM    dbo.KDCraftMOAssemble;

    RETURN 0;
END;





