

-- =============================================
-- Author:		<OBit Team  H.R.>
-- Create date: <2008.8.8>
-- Description:	<为元字段获取Product清单>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[Product_ViewWindow] 
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12)='',				--主键ID
@I_ParentPKId char(12)='',			--父元对象主键ID
@QueryParameter nvarchar(100)=''
--以上8个变量为系统服务固定接口参数，必须在每一个ViewWindow过程中实现.>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--获取登陆用户的工厂和部门
	declare @FactoryId char(12),@DivisionId char(12)
	Select @FactoryId=FactoryId,@DivisionId=DivisionId from SysUser  where UserId=@I_OrBitUserId

	IF @I_PlugInCommand='ISSQU'
	BEGIN
		SELECT TOP (100) PERCENT
			   Product.ProductId ,
			   prdname as ProductName ,
			   Product.ProductDescription
		FROM Product WITH (NOLOCK)
		WHERE
			Product.IsActivity = 1
		and LEFT(prdname, 1) IN ( '5', '7' )
		ORDER BY
			prdname
		RETURN 0
	END
    
IF @I_PlugInCommand = 'ESCO'
BEGIN


    SELECT TOP (100) PERCENT
           Product.ProductId,
           prdname AS ProductName,
           Product.ProductDescription,
           Product_LGORT.FactoryId
    FROM Product WITH (NOLOCK)
        --inner join ProductRoot (NOLOCK) on ProductRoot.ProductRootId = Product.ProductRootId
        INNER JOIN Product_LGORT (NOLOCK)
            ON Product_LGORT.ProductId = Product.ProductId
    WHERE Product.IsActivity = 1
          AND Product_LGORT.FactoryId = @FactoryId AND LEFT(prdname,2) <>'KG';
    RETURN 0;
END;

	SELECT TOP (100) PERCENT
		   Product.ProductId ,
		   prdname AS ProductName ,
		   Product.ProductDescription,Product_LGORT.FactoryId
	FROM Product with(NOLOCK)
	--inner join ProductRoot (NOLOCK) on ProductRoot.ProductRootId = Product.ProductRootId
	inner join Product_LGORT (NOLOCK) on Product_LGORT.ProductId = Product.ProductId
	where
		Product.IsActivity = 1 
	And Product_LGORT.FactoryId = @FactoryId
	RETURN 0
	
	

END



