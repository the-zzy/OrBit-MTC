

-- =============================================
-- Author:		<OrBit Team Andraw>
-- Create date: <2016.11.22>
-- Description:	<获取EMR 数据链列表>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[CommodityInspectionWIPQuery_ViewListPK]
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,			--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键ID
    @I_ParentPKId CHAR(12) = '' ,			--父元对象主键ID
    @QueryParameter NVARCHAR(100) = '' 
--以上个变量为系统服务固定接口参数，必须在每一个ViewListEx过程中实现.>
AS
    BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;



        SELECT  UserCodeId, UserCodeName AS 数据链, UserCodeDescription AS 描述
        FROM    UserCode(NOLOCK)
        WHERE   ParentUserCodeId = 'URC10000011I';

        RETURN 0;

    END;


