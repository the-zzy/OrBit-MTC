-- =============================================
-- Author:		<1001815>
-- Create date: <01  7 2019  2:53PM>
-- Description:	为CustomerMateriel创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE dbo.CustomerMaterielTreeView @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT, --返回的信息,支持多语言
                                             @I_LanguageId CHAR(1) = '1',                --客户端传入的语言ID
                                             @I_PlugInCommand VARCHAR(5) = '',           --插件命令
                                             @I_FiltCondition NVARCHAR(MAX) = '',        --过滤条件表达式
                                             @I_OrBitUserId CHAR(12) = '',               --用户ID
                                             @I_OrBitUserName NVARCHAR(100) = '',        --用户名
                                             @I_ResourceId CHAR(12) = '',                --资源ID(如果资源不在资源清单中，那么它将是空的)
                                             @I_ResourceName NVARCHAR(100) = '',         --资源名
                                             @I_PKId CHAR(12) = '',                      --主键
                                             @I_ParentPKId CHAR(12) = '',                --父级主键
                                             @I_Parameter NVARCHAR(100) = ''             --插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
    -- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    --执行TreeView,注意：以下过程必须根据业务的需求进行调整
    --如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

    IF @I_PKId <> '' --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT
            CustomerMaterielId,
            b.CustomerAbbr,
			a.FirstProject,
            project,
            ProductName,
            CustomerProductName,
            Sku
        FROM CustomerMateriel a
        LEFT JOIN Customer b ON b.CustomerId = a.CustomerId
        WHERE CustomerMaterielId = @I_PKId
            AND IsCancel = 0
        ORDER BY a.CreateDate DESC;
        RETURN 0;
    END;
    ----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可			
    --向前台返回所有的数据时执行
    SELECT
        CustomerMaterielId,
        b.CustomerAbbr,
		a.FirstProject,
        project,
        ProductName,
        CustomerProductName,
        Sku
    FROM CustomerMateriel a (NOLOCK)
    LEFT JOIN Customer b (NOLOCK)  ON b.CustomerId = a.CustomerId
    WHERE a.IsCancel = 0
    ORDER BY a.CreateDate DESC;
    RETURN 0;
END;


