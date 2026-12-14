-- =============================================
-- Author:		<Wang RT>
-- Create date: <2024-09-13>
-- Description:	删除_SampleProject表的数据
-- =============================================
CREATE PROCEDURE [dbo].[DataTransferDeleteData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKid CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = ''		--插件参数
--以上9个变量为系统服务固定接口参数，必须在每一个Delete过程中实现.>
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DELETE  FROM [172.16.9.166].MDB.DataSync.DataTransfer
    WHERE   MESDataTransferId = @I_PKid;

    RETURN 0;

END;




