
-- =============================================
-- Author:		<OBit Team Andraw>
-- Create date: <2016.09.28>
-- Description:	<获取选项值>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[CommodityConfigureAdOpOptionsName_ViewListEx]
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @QueryParameter NVARCHAR(100) = ''	--值列表级联时使用
--以上6个变量为系统服务固定接口参数，必须在每一个ViewListEx过程中实现.>
AS
    BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        DECLARE @PluginParameter NVARCHAR(100);
        DECLARE @MESTxnObjectDesc NVARCHAR(100);

        SELECT  @PluginParameter = PluginParameter
        FROM    SysPlugIn(NOLOCK)
        WHERE   PluginCommand = @I_PlugInCommand;

        IF CHARINDEX('维修', @PluginParameter) > 0
            BEGIN 
                SELECT  CommodityConfigureAdOpId, CommodityConfigureId, OptionsValues, OptionsName
                FROM    CommodityConfigureAdOp(NOLOCK)
                WHERE   OptionsName = '实际不良原因';
                RETURN 0;

            END;
        IF CHARINDEX('包装', @PluginParameter) > 0
            BEGIN 
                SELECT  CommodityConfigureAdOpId, CommodityConfigureId, OptionsValues, OptionsName
                FROM    CommodityConfigureAdOp(NOLOCK)
                WHERE   OptionsName = '欠料明细';
                RETURN 0;

            END;
        IF CHARINDEX('测试', @PluginParameter) > 0
            BEGIN 
                SELECT  CommodityConfigureAdOpId, CommodityConfigureId, OptionsValues, OptionsName
                FROM    CommodityConfigureAdOp(NOLOCK)
                WHERE   OptionsName = '测试情况';
                RETURN 0;

            END;
		   
        RETURN 0;


    END;


