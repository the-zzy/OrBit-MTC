
-- =============================================
-- Author:		<1001942>
-- Create date: <08 15 2023 11:15AM>
-- Description:	为KDCraftMOIngredients创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[KDCraftMOSettingTreeView]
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

    DECLARE @TempKDCraftMOItem TABLE
        (
          KDCraftMOSettingId CHAR(12)
        );

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
		
        INSERT  INTO @TempKDCraftMOItem ( KDCraftMOSettingId )
                SELECT  DISTINCT
                        a.KDCraftMOSettingId
                FROM    dbo.KDCraftMOSetting a
                INNER JOIN dbo.KDCraftMOItem b ON b.KDCraftMOSettingId = a.KDCraftMOSettingId
                WHERE   a.KDCraftMOSettingId = @I_PKId;

        SELECT  a.KDCraftMOSettingId, CASE WHEN a.IsUpload = 1 THEN '上传成功'
                                           WHEN a.GCCheckUserId = '' THEN '待工程审核'
                                           WHEN a.PMCCheckUserId = '' THEN '待PMC审核'
                                           WHEN a.UpLoadDesc <> '' THEN '上传失败'
                                           ELSE '待上传'
                                      END '辅料状态', CASE WHEN a.IsUpload = 0 THEN '未同步'
                                                       WHEN a.IsUpload = 1 AND f.KDCraftMOSettingId IS NULL THEN '待同步'
                                                       ELSE '已同步'
                                                  END AS '清单拆分状态', a.SOName, c.prdname AS ProductName, b.MOName,
            			b.MOERPStatus, a.Area, a.Model, e.CustomerName, a.UpLoadDate,
                CASE WHEN IsUpload = 1 THEN '[辅料状态:XFY0Z]'
                     WHEN a.GCCheckUserId = '' THEN '[辅料状态:XCY0Z]'
                     WHEN a.PMCCheckUserId = '' THEN '[辅料状态:XIY0Z]'
                     WHEN a.UpLoadDesc = '' THEN '[辅料状态:X6Y0Z]'
                     WHEN a.UpLoadDesc <> '' THEN '[辅料状态:X4Y0Z]'
                END + ',' + CASE WHEN a.IsUpload = 0 THEN '[清单拆分状态:XCY0Z]'
                                 WHEN a.IsUpload = 1 AND f.KDCraftMOSettingId IS NULL THEN '[清单拆分状态:XIY0Z]'
                                 ELSE '[清单拆分状态:XFY0Z]'
                            END + IIF(a.GCCheckUserId = '' AND DATEDIFF(DAY, a.CreateDate, GETDATE()) >= 7, ',[RowColor:Y4Z]', '')
                AS ColorControlId
        FROM    dbo.KDCraftMOSetting a
        LEFT JOIN dbo.MO b ON b.MOId = a.MOId
        LEFT JOIN dbo.Product c ON c.ProductId = a.ProductId
        LEFT JOIN dbo.SO d ON b.SOName = d.SOName
        --LEFT JOIN dbo.KDCraftPrdSetting d ON d.ProductId = a.ProductId
        LEFT JOIN dbo.Customer e ON e.CustomerId = d.CustomerId
        LEFT JOIN @TempKDCraftMOItem f ON f.KDCraftMOSettingId = a.KDCraftMOSettingId
        WHERE   a.KDCraftMOSettingId = @I_PKId; 
        RETURN 0;
    END;

    INSERT  INTO @TempKDCraftMOItem ( KDCraftMOSettingId )
            SELECT  DISTINCT
                    a.KDCraftMOSettingId
            FROM    dbo.KDCraftMOSetting a
            INNER JOIN dbo.KDCraftMOItem b ON b.KDCraftMOSettingId = a.KDCraftMOSettingId;

	--向前台返回所有的数据时执行
    SELECT  a.KDCraftMOSettingId, CASE WHEN a.IsUpload = 1 THEN '上传成功'
                                       WHEN a.GCCheckUserId = '' THEN '待工程审核'
                                       WHEN a.PMCCheckUserId = '' THEN '待PMC审核'
                                       WHEN a.UpLoadDesc <> '' THEN '上传失败'
                                       ELSE '待上传'
                                  END '辅料状态', CASE WHEN a.IsUpload = 0 THEN '未同步'
                                                   WHEN a.IsUpload = 1 AND f.KDCraftMOSettingId IS NULL THEN '待同步'
                                                   ELSE '已同步'
                                              END AS '清单拆分状态', a.SOName, c.prdname AS ProductName, b.MOName,
            b.MOERPStatus, a.Area, a.Model, e.CustomerName, a.UpLoadDate,
            CASE WHEN IsUpload = 1 THEN '[辅料状态:XFY0Z]'
                 WHEN a.GCCheckUserId = '' THEN '[辅料状态:XCY0Z]'
                 WHEN a.PMCCheckUserId = '' THEN '[辅料状态:XIY0Z]'
                 WHEN a.UpLoadDesc = '' THEN '[辅料状态:X6Y0Z]'
                 WHEN a.UpLoadDesc <> '' THEN '[辅料状态:X4Y0Z]'
            END + ',' + CASE WHEN a.IsUpload = 0 THEN '[清单拆分状态:XCY0Z]'
                             WHEN a.IsUpload = 1 AND f.KDCraftMOSettingId IS NULL THEN '[清单拆分状态:XIY0Z]'
                             ELSE '[清单拆分状态:XFY0Z]'
                        END + IIF(a.GCCheckUserId = '' AND DATEDIFF(DAY, a.CreateDate, GETDATE()) >= 7, ',[RowColor:Y4Z]', '')
            AS ColorControlId
    FROM    dbo.KDCraftMOSetting a
    LEFT JOIN dbo.MO b ON b.MOId = a.MOId
    LEFT JOIN dbo.Product c ON c.ProductId = a.ProductId
    LEFT JOIN dbo.SO d ON b.SOName = d.SOName
    --LEFT JOIN dbo.KDCraftPrdSetting d ON d.ProductId = a.ProductId
    LEFT JOIN dbo.Customer e ON e.CustomerId = d.CustomerId
    LEFT JOIN @TempKDCraftMOItem f ON f.KDCraftMOSettingId = a.KDCraftMOSettingId;

    RETURN 0;
END;




