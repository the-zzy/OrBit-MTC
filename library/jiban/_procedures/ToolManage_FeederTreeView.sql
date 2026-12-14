
-- =============================================
-- Author:		<Phoenix>
-- Create date: <03 28 2016  9:58AM>
-- Description:	为ToolManage_Feeder创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ToolManage_FeederTreeView]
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

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN

        SELECT  ToolManage.ToolManageId, ToolManage.ToolNumber, ToolManage.ToolDescription,
                CASE WHEN ToolManage.ToolStatus = '1' THEN '可用'
                     WHEN ToolManage.ToolStatus = '2' THEN '停用'
                     WHEN ToolManage.ToolStatus = '3' THEN '报废'
                     ELSE '未激活'
                END AS ToolStatus, UserCode.UserCodeName AS ToolType,
                CASE WHEN ToolManage.ToolStatus <> '1' THEN '[RowColor:X4]'
                     WHEN ISNULL(ToolManage.CanuseNumber, 0) > ISNULL(ToolManage.WarningNumber, 0) THEN '[RowColor:X7]'
                END AS ColorControlId
        FROM    ToolManage
        LEFT JOIN UserCode ON UserCode.UserCodeId = ToolManage.ToolTypeId
        WHERE   ToolManageId = @I_PKId AND ToolManage.ToolTypeId IN ( 'URC1000000OA' ) AND ParentUserCodeId = 'URC1000000O8' AND ISNULL(DeleteFlag,'') <> 'X'
        ORDER BY ToolManage.ToolNumber;	
        RETURN 0;
    END;
			
    SELECT  ToolManage.ToolManageId, ToolManage.ToolNumber, ToolManage.ToolDescription,
            CASE WHEN ToolManage.ToolStatus = '1' THEN '可用'
                 WHEN ToolManage.ToolStatus = '2' THEN '停用'
                 WHEN ToolManage.ToolStatus = '3' THEN '报废'
                 ELSE '未激活'
            END AS ToolStatus, UserCode.UserCodeName AS ToolType,
            CASE WHEN ToolManage.ToolStatus <> '1' THEN '[RowColor:X4]'
                 WHEN ISNULL(ToolManage.CanuseNumber, 0) > ISNULL(ToolManage.WarningNumber, 0) THEN '[RowColor:X7]'
            END AS ColorControlId
    FROM    ToolManage
    LEFT JOIN UserCode ON UserCode.UserCodeId = ToolManage.ToolTypeId
    WHERE   ToolManage.ToolTypeId IN ( 'URC1000000OA' ) AND ParentUserCodeId = 'URC1000000O8' AND ISNULL(DeleteFlag, '') <> 'X'
    ORDER BY ToolManage.ToolNumber;		
    RETURN 0;
END;
