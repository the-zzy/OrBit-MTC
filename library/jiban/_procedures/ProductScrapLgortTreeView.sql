
-- =============================================
-- Author:		<yf1002>
-- Create date: <12  9 2020  5:13PM>
-- Description:	为ProductScrapLgort创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductScrapLgortTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	DECLARE @Productname VARCHAR(30)=''

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT a.ProductScrapLgortid,c.FactoryName,a.levels AS 优先级,b.prdname,a.minqty,maxqty,lgort,remark,b.ProductDescription  
			FROM        ProductScrapLgort a
			    INNER JOIN product b ON b.ProductId = a.productid
				INNER JOIN dbo.Factory c ON c.FactoryId = a.factoryid
			where ProductScrapLgortId=@I_PKId 
			return 0
	end
	IF @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	BEGIN
         SELECT @Productname = productname FROM dbo.ProductRoot WITH(NOLOCK) WHERE DefaultProductId = @I_ParentPKId
			SELECT a.ProductScrapLgortid,c.FactoryName,a.levels AS 优先级,b.prdname,a.minqty,maxqty,lgort,remark,b.ProductDescription  
			FROM        ProductScrapLgort a
			    INNER JOIN product b ON b.ProductId = a.productid
				INNER JOIN dbo.Factory c ON c.FactoryId = a.factoryid
			where a.ProductId=@I_ParentPKId 
			UNION ALL
            SELECT a.ProductScrapLgortid,c.FactoryName,a.levels AS 优先级,a.productname,a.minqty,maxqty,lgort,remark,b.ProductDescription 
			    FROM ProductScrapLgort a
				 left JOIN product b ON b.ProductId = a.productid
				left JOIN dbo.Factory c ON c.FactoryId = a.factoryid
				WHERE a.productname = LEFT(@Productname,convert(INT,ISNULL(a.levels,'0')) + 1) AND a.levels <> '0'

			return 0
	end	
   
			--向前台返回所有的数据时执行
		SELECT a.ProductScrapLgortid,c.FactoryName,a.levels AS 优先级,b.prdname,a.minqty,maxqty,lgort,remark,b.ProductDescription  
			FROM        ProductScrapLgort a
			    INNER JOIN product b ON b.ProductId = a.productid
				INNER JOIN dbo.Factory c ON c.FactoryId = a.factoryid
			return 0
END


--SELECT @Productname = productname FROM dbo.ProductRoot WITH(NOLOCK) WHERE DefaultProductId = @I_ParentPKId
--			SELECT a.ProductScrapLgortid,c.FactoryName,b.prdname,a.minqty,maxqty,lgort,remark,b.ProductDescription  
--			FROM        ProductScrapLgort a
--			    INNER JOIN product b ON b.ProductId = a.productid
--				INNER JOIN dbo.Factory c ON c.FactoryId = a.factoryid
--			where a.ProductId='PRD100006F8R' 
--			UNION ALL


-- SELECT a.ProductScrapLgortid,c.FactoryName,b.prdname,a.minqty,maxqty,lgort,remark,b.ProductDescription 
--			    FROM ProductScrapLgort a
--				 left JOIN product b ON b.ProductId = a.productid
--				left JOIN dbo.Factory c ON c.FactoryId = a.factoryid
--				WHERE a.productname ='303' AND a.levels <> '0'


--SELECT * FROM dbo.ProductRoot WHERE ProductName ='3035KO58F72'