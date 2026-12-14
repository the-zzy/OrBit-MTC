-- =============================================
-- Author:		<Larry>
-- Create date: <2020.06.19>
-- Description:	基板盘点树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StocktakePlanTreeView]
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

	--获取登陆用户的工厂和部门
    DECLARE @UFactoryId CHAR(12) ,
        @UDivisionId CHAR(12);
    SELECT  @UFactoryId = FactoryId, @UDivisionId = DivisionId
    FROM    SysUser
    WHERE   UserId = @I_OrBitUserId;

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  InventoryCheckId, znum AS StocktakePlanNumber, werks AS Factory, lgort AS WarehouseName,
                CASE zstatu
                  WHEN '1' THEN '未完成'
                  WHEN '2' THEN '完成'
                  WHEN '3' THEN '已回传OA'
                  ELSE '未知状态'
                END AS StocktakePlanStatus, CheckType, CONVERT(VARCHAR(10), CreateDate, 120) AS createdate
        FROM    InventoryCheck
        WHERE   InventoryCheckId = @I_PKId
        ORDER BY createdate DESC;
        RETURN 0;
    END;
    
    IF @I_OrBitUserName IN( '1001942','2061399','1003153')
    BEGIN
        SELECT  InventoryCheckId, znum AS StocktakePlanNumber, dbo.Division.DivisionName, werks AS Factory,
                lgort AS WarehouseName, CASE zstatu
                                          WHEN '1' THEN '未完成'
                                          WHEN '2' THEN '完成'
                                          WHEN '3' THEN '已回传OA'
                                          ELSE '未知状态'
                                        END AS StocktakePlanStatus, CheckType, InventoryCheck.CreateDate
        FROM    InventoryCheck(NOLOCK)
        INNER JOIN Factory(NOLOCK) ON werks = FactoryName
        LEFT JOIN dbo.Division ON Division.DivisionId = InventoryCheck.Divisionid
        ORDER BY InventoryCheck.CreateDate DESC;

        RETURN 0;
    END;

    SELECT  InventoryCheckId, znum AS StocktakePlanNumber, dbo.Division.DivisionName, werks AS Factory,
            lgort AS WarehouseName, CASE zstatu
                                      WHEN '1' THEN '未完成'
                                      WHEN '2' THEN '完成'
                                      WHEN '3' THEN '已回传OA'
                                      ELSE '未知状态'
                                    END AS StocktakePlanStatus, CheckType, InventoryCheck.CreateDate
    FROM    InventoryCheck(NOLOCK)
    INNER JOIN Factory(NOLOCK) ON werks = FactoryName
    LEFT JOIN dbo.Division ON Division.DivisionId = InventoryCheck.Divisionid
    WHERE   Factory.FactoryId = @UFactoryId AND InventoryCheck.CreateDate > GETDATE() - 900 AND zuser = 'CK1072'
    ORDER BY InventoryCheck.CreateDate DESC;

    RETURN 0;

END

