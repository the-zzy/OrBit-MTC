-- =============================================
-- Author:		<Alick>
-- Create date: <03 31 2012 11:39AM>
-- Description:	为ProductBackItemLot创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductBackItemLotTreeView]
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
	
	if @I_ParentPKId<>''
	begin
			 select 
			    ProductBackItemLotId,
				ProductBackItemId,
				ProductName,
				ProductDescription,
				ProductBackItemLot.LotSN,
				Qty,
				whetherIQCTest,
				IQCTestUser,
				TestOK,
				TestNG
			from ProductBackItemLot (nolock)
			LEFT JOIN 	 WW_RMInventory(nolock) ON ProductBackItemLot.LotSN = WW_RMInventory.LotSN
			LEFT JOIN Product(nolock) ON WW_RMInventory.productID = Product.Productid
			LEFT JOIN ProductRoot(nolock) ON 	Product.Productid =  DefaultProductId
			where ProductBackItemId=@I_ParentPKId
			return 0
	end
	if @I_PKId<>''
	begin
			  select 
			    ProductBackItemLotId,
				ProductBackItemId,
				ProductName,
				ProductDescription,
				ProductBackItemLot.LotSN,
				Qty,
				whetherIQCTest,
				IQCTestUser,
				TestOK,
				TestNG
			from ProductBackItemLot(nolock)
			LEFT JOIN 	 WW_RMInventory(nolock) ON ProductBackItemLot.LotSN = WW_RMInventory.LotSN
			LEFT JOIN Product(nolock) ON WW_RMInventory.productID = Product.Productid
			LEFT JOIN ProductRoot(nolock) ON 	Product.Productid =  DefaultProductId
			where ProductBackItemLotId=@I_PKId

			return 0
	end	   
	      select 
			    ProductBackItemLotId,
				ProductBackItemId,
				ProductName,
				ProductDescription,
				ProductBackItemLot.LotSN,
				Qty,
				whetherIQCTest,
				IQCTestUser,
				TestOK,
				TestNG
			from ProductBackItemLot(nolock)
			LEFT JOIN 	 WW_RMInventory(nolock) ON ProductBackItemLot.LotSN = WW_RMInventory.LotSN
			LEFT JOIN Product(nolock) ON WW_RMInventory.productID = Product.Productid
			LEFT JOIN ProductRoot(nolock) ON 	Product.Productid =  DefaultProductId
			return 0
END



