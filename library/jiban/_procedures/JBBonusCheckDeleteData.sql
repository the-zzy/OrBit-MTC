
-- =============================================
-- Author:		<1001570>
-- Create date: <06  1 2020  8:50AM>
-- Description:	删除JBBonusCheck表的数据
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[JBBonusCheckDeleteData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,			--插件命令
    @I_OrBitUserId CHAR(12) = '' ,				--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,		--用户名
    @I_ResourceId CHAR(12) = '' ,			--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,		--资源名
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_PKId CHAR(12) = '' ,					--主键
    @I_ParentPKId CHAR(12) = '' ,				--用于过滤的上级主键
    @I_Parameter NVARCHAR(100) = ''			--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行Delete
	--如果您不了解Delete过程如何编写，请参考我们提供的示例_SampleProjectDeleteData
	--获取删除前的记录	


    IF EXISTS ( SELECT  *
                FROM    dbo.JBBonusCheck
                WHERE   JBBonusCheckId = @I_PKId AND ISNULL(IsUpLoad, 0) = 1 )
    BEGIN 
        SET @I_ReturnMessage = '该单已审核，不能删除！';
        RETURN -1; 

    END; 


    DECLARE @FieldsChanged NVARCHAR(MAX);
    EXEC SysGetTableFieldsCombine
        'JBBonusCheck' ,
        @I_PKId ,
        @FieldsChanged OUTPUT;

    DELETE  JBBonusCheck
    WHERE   JBBonusCheckId = @I_PKId; 

	--将所做的删除写入修改历史中
    EXEC [dbo].[SysWriteInModifyHistory]
        @ObjectName = 'JBBonusCheck' ,
        @TablePKId = @I_PKId ,
        @ModifyType = 'Delete' ,
        @UserName = @I_OrBitUserName ,
        @ModifyHistory = @FieldsChanged;

END;
