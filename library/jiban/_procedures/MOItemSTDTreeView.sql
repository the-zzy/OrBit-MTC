-- =============================================
-- Author:		<administrator>
-- Create date: <09  1 2009  8:04AM>
-- Description:	为MOItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MOItemSTDTreeView]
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

	--获取登陆用户的工厂和部门
	declare @UFactoryId char(12)
	declare @UDivisionId char(12)
	Select @UFactoryId=FactoryId,@UDivisionId=DivisionId from SysUser  where UserId=@I_OrBitUserId

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
    IF @I_ParentPKId <> '' AND LEFT(@I_ParentPKId, 3) = 'POD'
    BEGIN 
		DECLARE @ItemQtyRequired NUMERIC(18, 4);

        SELECT  @ItemQtyRequired = b.ItemQtyRequired
        FROM    dbo.PO a
        LEFT JOIN dbo.POItem b ON b.POId = a.POId
        WHERE   a.POId = @I_ParentPKId;

		--SET @ItemQtyRequired =9990.0000
        SELECT  MOItem.MOItemId, MOItem.MOId, MOItem.ProductId, MOItem.LineSequence,
                ProductRoot.ProductName AS ProductName, Product.ProductDescription,
                CONVERT(DECIMAL(18, 4), CEILING((MOItem.ItemQtyRequired*1.0/5010)*@ItemQtyRequired)) AS ItemQtyRequired,
				 CONVERT(FLOAT, MOItem.ItemQtyIssued) AS ItemQtyIssued,
				 CONVERT(FLOAT, MOItem.ItemQtyIssuedA) AS ItemQtyIssuedA,
                0 AS NonStartQty,
                CONVERT(DECIMAL(18, 4), MOItem.BOMQtyRequired) AS BOMQtyRequired, MOItem.ReplaceGroup, UOM.UOMName,
                MOItem.CreateDate
        FROM    BOMRoot
        INNER JOIN BOM ON BOMRoot.BOMRootId = BOM.BOMRootId
        RIGHT OUTER JOIN MOItem
        INNER JOIN Product ON MOItem.ProductId = Product.ProductId
        INNER JOIN ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId
        LEFT OUTER JOIN UserCode ON Product.ProductTypeId = UserCode.UserCodeId
        LEFT OUTER JOIN UOM ON Product.UsageUOMId = UOM.UOMId ON BOM.BOMId = MOItem.ParentBOMId
        WHERE   MOItem.MOId = 'MOD100005S0E' AND ISNULL(MOItem.DeleteFlag, '') <> 'X'
        ORDER BY dbo.MOItem.LineSequence
		return 0
    END

    IF @I_ParentPKId <> ''
    BEGIN
        SELECT  MOItem.MOItemId, 
			MOItem.MOId, 
			MOItem.ProductId, 
			MOItem.LineSequence,
            ProductRoot.ProductName AS ProductName,
			Product.ProductDescription,
			ProductTypeSTD.ProductTypeName,
            CONVERT(FLOAT,  IsNull(MOItem.ItemQtyRequired,0)) AS ItemQtyRequired,
			 CONVERT(FLOAT, IsNull(MOItem.ItemQtyIssued,0)) AS ItemIssuedQty,
			 CONVERT(FLOAT, MOItem.ItemQtyIssuedA) AS ItemQtyIssuedA,
            CONVERT(FLOAT, ( ItemQtyRequired - (
                                                    SELECT ISNULL(SUM(LotQty), 0) AS StartQty
                                                    FROM   MOItemLot
                                                    WHERE  MOItemLot.MOItemId = MOItem.MOItemId
                                                ) )) AS NonStartQty,
            CONVERT(DECIMAL(18, 4), MOItem.BOMQtyRequired) AS BOMQtyRequired,
			MOItem.ReplaceGroup, 
			UOM.UOMName,
            MOItem.CreateDate
        FROM    BOMRoot
        INNER JOIN BOM ON BOMRoot.BOMRootId = BOM.BOMRootId
        RIGHT OUTER JOIN MOItem
        INNER JOIN Product ON MOItem.ProductId = Product.ProductId
        INNER JOIN ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId
        LEFT JOIN UserCode ON Product.ProductTypeId = UserCode.UserCodeId
        LEFT JOIN UOM ON Product.UsageUOMId = UOM.UOMId ON BOM.BOMId = MOItem.ParentBOMId
		left join ProductTypeSTD on Product.ProductTypeSTDID=ProductTypeSTD.ProductTypeSTDID
        WHERE   MOItem.MOId =@I_ParentPKId --AND ISNULL(MOItem.DeleteFlag, '') <> 'X'
        ORDER BY dbo.MOItem.LineSequence
		
        return 0
    END;

    IF @I_PKId <> ''
    BEGIN
        SELECT  MOItem.MOItemId, MOItem.MOId, MOItem.ProductId, MOItem.LineSequence,
                ProductRoot.ProductName AS ProductName, Product.ProductDescription,
                CONVERT(FLOAT, MOItem.ItemQtyRequired) AS ItemQtyRequired,
			 CONVERT(FLOAT, MOItem.ItemQtyIssued) AS ItemQtyIssued,
			 CONVERT(FLOAT, MOItem.ItemQtyIssuedA) AS ItemQtyIssuedA,
                CONVERT(FLOAT, ( ItemQtyRequired - (
                                                     SELECT ISNULL(SUM(LotQty), 0) AS StartQty
                                                     FROM   MOItemLot
                                                     WHERE  MOItemLot.MOItemId = MOItem.MOItemId
                                                   ) )) AS NonStartQty,
                CONVERT(DECIMAL(18, 4), MOItem.BOMQtyRequired) AS BOMQtyRequired, MOItem.ReplaceGroup, UOM.UOMName,
                MOItem.CreateDate
        FROM    BOMRoot
        INNER JOIN BOM ON BOMRoot.BOMRootId = BOM.BOMRootId
        RIGHT OUTER JOIN MOItem
        INNER JOIN Product ON MOItem.ProductId = Product.ProductId
        INNER JOIN ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId
        LEFT OUTER JOIN UserCode ON Product.ProductTypeId = UserCode.UserCodeId
        LEFT OUTER JOIN UOM ON Product.UsageUOMId = UOM.UOMId ON BOM.BOMId = MOItem.ParentBOMId
        WHERE   MOItem.MOItemId = @I_PKId AND ISNULL(MOItem.DeleteFlag, '') <> 'X'
        ORDER BY dbo.MOItem.LineSequence
        return 0
    END
		
    return 0
END;





