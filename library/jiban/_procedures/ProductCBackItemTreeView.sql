-- =============================================
-- Author:		<Alick>
-- Create date: <2020-06-05>
-- Description:	为ProductBackItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductCBackItemTreeView]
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

	declare @ProductBackId char(12)
	Select @ProductBackId=ProductBackId from ProductChange where FactoryId=@UFactoryId and  ProductChangeId=@I_ParentPKId

	
	if @I_ParentPKId <> ''
	begin
		SELECT
			PBI.ProductBackItemId ,
			PBI.MOID ,
			MOName ,
			ProductTypeSTD.ProductTypeName ,
			PBI.ProductId ,
			PR.ProductName ,
			P.ProductDescription ,
			PBI.ItemIssuedQty ,
			PBI.BackItemQty ,
			BackQty AS '实际退料数量' ,
			Workcenter.WorkcenterId as WareHouseID ,
			WorkcenterName ,
			P.WHPerson,
			IsOK ,
			BillNumber ,
			ProveNumber ,
			ProveYear ,
			UpLoadDate ,
			IsCompete ,
			Operator
		FROM ProductBackItem as PBI (Nolock)
		LEFT JOIN MO (Nolock) ON MO.MOId = PBI.MOID
							  and PBI.ProductId <> MO.ProductId
		inner join Product as P (Nolock) on P.ProductId = PBI.ProductId
		inner join ProductRoot as PR (Nolock) on PR.ProductRootId = P.ProductRootId
		LEFT JOIN Workcenter ON PBI.WareHouseId = Workcenter.WorkcenterId
		LEFT JOIN ProductTypeSTD ON P.ProductTypeSTDID = ProductTypeSTD.ProductTypeSTDID
		where
			PBI.ProductBackId = @ProductBackId
		return 0

	end
	
	if @I_PKId<>''
	begin
			SELECT     
			   a.ProductBackItemId,
			   a.ProductBackId,
			   A.MOID,
			   MOName,
			   dbo.ProductTypeSTD.ProductTypeName,
			   a.ProductId,
			   c.ProductName,
			   b.ProductDescription,
			   ItemIssuedQty,
			   a.BackItemQty,
			     BackQty  AS '实际退料数量',
				--(SELECT sum( qty)from  dbo.ProductBackItemLot where TestOK = 1 and ProductBackItemId = @I_PKId) as IQCOKQty,
				--(SELECT sum( qty)from  dbo.ProductBackItemLot where TestNG = 1 and ProductBackItemId = @I_PKId) as IQCNGQty,
				workcenter.workcenterID as WareHouseID,
				workcenterName ,
				b.WHPerson
			FROM        ProductBackItem as A
			--left join MOitem on a.MOid =  MOitem.MOID
			LEFT JOIN  MO ON A.moid = MO.MOID
			left join Product as b on a.ProductId = b.ProductId 
			left join ProductRoot as c on b.ProductId = c.DefaultProductId
			LEFT JOIN workcenter ON 	A.WareHouseID =  workcenter.workcenterID
			LEFT JOIN ProductTypeSTD ON b.ProductTypeSTDID = ProductTypeSTD.ProductTypeSTDID
			where ProductBackItemId=@I_PKId
			
			return 0

	end


			SELECT     
			   a.ProductBackItemId,
			   a.ProductBackId,
			   A.MOID,
			   MOName,
			   dbo.ProductTypeSTD.ProductTypeName,
			   a.ProductId,
			   c.ProductName,
			   b.ProductDescription,
			   ItemIssuedQty,
			   a.BackItemQty,
			    BackQty AS '实际退料数量',
			   --(SELECT sum( qty)from  dbo.ProductBackItemLot where TestOK = 1 and ProductBackItemId = @I_PKId) as IQCOKQty,
			   -- (SELECT sum( qty)from  dbo.ProductBackItemLot where TestNG = 1 and ProductBackItemId = @I_PKId) as IQCNGQty,
				workcenter.workcenterID as WareHouseID,
				workcenterName ,
				b.WHPerson
			FROM        ProductBackItem as A
			--left join MOitem on a.MOid =  MOitem.MOID
			LEFT JOIN  MO ON A.moid = MO.MOID
			left join Product as b on a.ProductId = b.ProductId 
			left join ProductRoot as c on b.ProductId = c.DefaultProductId
			LEFT JOIN workcenter ON 	A.WareHouseID =  workcenter.workcenterID
			LEFT JOIN ProductTypeSTD ON b.ProductTypeSTDID = ProductTypeSTD.ProductTypeSTDID

			return 0

			

END

