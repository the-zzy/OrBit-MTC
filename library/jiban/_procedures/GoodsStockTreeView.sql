
-- =============================================
-- Author:		<billy>
-- Create date: <2019.12.12>
-- Description:	国外物料寄存表
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[GoodsStockTreeView]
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
        SELECT  *
        FROM    GoodsStock
        WHERE   GoodsStockId = @I_PKId; 
        RETURN 0;
    END;
		
	--向前台返回所有的数据时执行
    IF @I_ParentPKId <> ''
    BEGIN
        DECLARE @FactoryId CHAR(12)= '';
        DECLARE @CustomerId CHAR(12)= '';
        DECLARE @ProductId CHAR(12)= '';

        SELECT  @FactoryId = FactoryId, @CustomerId = CustomerId, @ProductId = ProductId
        FROM    GoodsRule
        WHERE   GoodsRuleId = @I_ParentPKId;

        SELECT  GoodsStock.ProductName, Product.ProductDescription, GoodsStock.LGORT, CurrStockQty '当前库存', SafeStockQty,
                ChangeDate AS 最近异动日期, b.UserName AS ModifyUser, GoodsStock.ModifyDate, a.UserName AS CreateUser,
                GoodsStock.CreateDate
        FROM    GoodsStock
        INNER JOIN Product ON Product.ProductId = GoodsStock.ProductId
        LEFT  JOIN SysUser a ON a.UserId = GoodsStock.CreateUserId
        LEFT  JOIN SysUser b ON b.UserId = GoodsStock.ModifyUserId
        WHERE   GoodsStock.FactoryId = @FactoryId AND GoodsStock.ProductId = @ProductId AND GoodsStock.CustomerId = @CustomerId AND GoodsStock.IsCancel = 0;

        RETURN 0;
    END;
   

    SELECT  GoodsStock.ProductName, Product.ProductDescription, GoodsStock.LGORT, CurrStockQty '当前库存', SafeStockQty,
            ChangeDate AS 最近异动日期, b.UserName AS ModifyUser, GoodsStock.ModifyDate, a.UserName AS CreateUser,
            GoodsStock.CreateDate
    FROM    GoodsStock
    INNER JOIN Product ON Product.ProductId = GoodsStock.ProductId
    LEFT  JOIN SysUser a ON a.UserId = GoodsStock.CreateUserId
    LEFT  JOIN SysUser b ON b.UserId = GoodsStock.ModifyUserId;

    RETURN 0;
END;
