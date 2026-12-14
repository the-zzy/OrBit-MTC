
-- =============================================
-- Author:		<HUALEI02>
-- Create date: <06  6 2020 10:25AM>
-- Description:	为MaterialIssuanceItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductCIssueItemTreeView]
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

	--获取登陆用户的工厂和部门
	declare @UFactoryId char(12)
	declare @UDivisionId char(12)
	Select @UFactoryId=FactoryId,@UDivisionId=DivisionId from SysUser  where UserId=@I_OrBitUserId
	
	IF 	@I_ParentPKId<>''
	BEGIN
		declare @ProductIssueId char(12)
		Select @ProductIssueId=ProductIssueId from ProductChange where FactoryId=@UFactoryId and  ProductChangeId=@I_ParentPKId

		SELECT 
			   MaterialIssuanceItemID ,
			   MI.MOId ,
			   right(MO.MOName ,10) as MOName,
			   MI.ProductId ,
			   Product.ProductTypeStdId,
			   ProductTypeSTD.ProductTypeName,
			   ProductRoot.ProductName ,
			   Product.ProductDescription ,
			   Convert (float, MI.ItemIssuedQty)                                as ItemIssuedQty ,
			   Convert (float, MI.ProductAllotQty)                              as ProductAllotQty ,
			   ProductAllot.ProductAllotName ,
			   MI.UOMId ,
			   UOM.UOMName ,
			   MI.WareHouseId                                                   as WareHouseId ,
			   isNull (WorkcenterName, '') + ISNULL (WorkcenterDescription, '') as WarehouseName ,
			   MI.IsOK ,
			   MI.BillNumber ,
			   MI.ProveNumber ,
			   MI.ProveYear ,
			   MI.UpLoadDate ,
			   MI.IsCompete ,
			   MI.OperatorId
		FROM
			MaterialIssuanceItem MI
		left join MO on MO.MOId = MI.MOId
		INNER JOIN Product on Product.ProductId = MI.ProductId
		INNER JOIN ProductRoot on ProductRoot.ProductRootId = Product.ProductRootId
		left join ProductTypeSTD on ProductTypeSTD.ProductTypeSTDID = Product.ProductTypeSTDID
		left join Workcenter on Workcenter.WorkcenterId = MI.WareHouseId
		left join UOM on UOM.UOMId = Product.UsageUOMId
		left join ProductAllot on ProductAllot.ProductAllotId = MI.ProductAllotId
		WHERE			
			MaterialIssuanceID = @ProductIssueId
	 
	END

		return 0
	
END


