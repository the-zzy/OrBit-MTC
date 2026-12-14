


-- =============================================
-- Author:		<MTC m.h.y>
-- Create date: <2008.8.8>
-- Description:	<获取ProductRoot导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[ProductBackCellTreeView] 
@I_PlugInCommand varchar(5)='',			--插件命令
@I_OrBitUserId char(12)='',				--用户ID
@I_OrBitUserName nvarchar(100)='',		--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',		--资源名
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_PKId char(12)='',					--主键
@I_ParentPKId char(12)='',				--用于过滤的上级主键
@I_Parameter nvarchar(100)=''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--获取登陆用户的工厂和部门
	declare @UFactoryId char(12)
	declare @UDivisionId char(12)
	Select @UFactoryId=FactoryId,@UDivisionId=DivisionId from SysUser  where UserId=@I_OrBitUserId

	if @I_PKId<>''
	begin
		SELECT
			Product.ProductId ,
			ProductRoot.ProductRootId ,
			ProductRoot.ProductName,
		Product.BackCellName
		FROM Product
		inner join ProductRoot on ProductRoot.ProductRootId = Product.ProductRootId
		inner join Product_LGORT on Product_LGORT.ProductId = Product.ProductId
		where
			Product.ProductId=@I_PKId
			return 0
	end

	
	SELECT
		Product.ProductId ,
		ProductRoot.ProductRootId ,
		ProductRoot.ProductName,
		Product.BackCellName
	FROM Product
	inner join ProductRoot on ProductRoot.ProductRootId = Product.ProductRootId
	inner join Product_LGORT on Product_LGORT.ProductId = Product.ProductId
	where Product.IsActivity=1
	and IsDefaultProduct=1
	And Product_LGORT.FactoryId = @UFactoryId AND ISNULL(BackCellName,'')<>''
	 
	return 0

END






