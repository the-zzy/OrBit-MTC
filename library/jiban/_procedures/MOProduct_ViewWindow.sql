

-- =============================================
-- Author:		<OBit Team  H.R.>
-- Create date: <2012.3.21>
-- Description:	<为工单获取Product清单>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[MOProduct_ViewWindow] 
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
	
	--为工单只显示出自制件以及外协件
	SELECT TOP (100) PERCENT 
		dbo.Product.ProductId, 
		dbo.ProductRoot.ProductName + ' ' + dbo.Product.ProductRevision AS ProductName, 
		dbo.Product.ProductDescription, 
		dbo.Product.ProductTypeId
	FROM         dbo.Product 
	INNER JOIN dbo.ProductRoot ON dbo.Product.ProductRootId = dbo.ProductRoot.ProductRootId
	--WHERE     (dbo.Product.ProductTypeId = 'URC10000006Q') OR  (dbo.Product.ProductTypeId = 'URC10000006P')OR  (dbo.Product.ProductTypeId = 'URC10000006O')
	ORDER BY dbo.ProductRoot.ProductName

END
