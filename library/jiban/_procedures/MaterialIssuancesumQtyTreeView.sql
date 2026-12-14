-- =============================================
-- Author:		<andraw>
-- Create date: <07  6 2016  6:25PM>
-- Description:	为_Ls创建导航树视图
-- =============================================
CREATE PROCEDURE MaterialIssuanceSUMQtyTreeView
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
begin try
	--获取登陆用户的工厂和部门
	declare @UFactoryId char(12),@UDivisionId char(12)
	Select @UDivisionId=DivisionId from SysUser(nolock)  where UserId=@I_OrBitUserId

	 declare @ToWorkcenterId char(12)=''
	 SELECT @ToWorkcenterId=ToWorkcenterId,@UFactoryId=FactoryId FROM MaterialIssuance(nolock) where MaterialIssuanceID=@I_ParentPKId

	 declare @ProductTypeAId char(12)=''
	 SELECT @ProductTypeAId=ProductTypeSTDID FROM ProductTypeSTD where ProductTypeName='A类'
	 declare @ProductTypeCId char(12)=''
	 SELECT @ProductTypeCId=ProductTypeSTDID FROM ProductTypeSTD where ProductTypeName='C类'

	 declare @MO table
	 (
		MOId char(12),
		ProductId char(12),
		CreateDate datetime
	 )

	 declare @MOItem table
	 (
		MOItemId char(12) ,		
		MOId char(12),
		LineSequence nvarchar(50),
		ProductId char(12),
		WareHouseId char(12) ,           --仓库Id
		ItemRequiredQty decimal(18, 6) default 0,
		ItemIssuedQty decimal(18, 6) default 0,
		WHPerson nvarchar(50) ,
		CreateDate datetime
	)

	-- 发料单明细变量变
	Declare @MOItemSMT table
	(
		Id int identity(1,1) primary key,
		MOItemId char(12) ,
		LineSequence nvarchar(50),
		WareHouseId char(12) ,           --仓库Id
		MOId char(12) ,                  --工单Id
		ProductId char(12) ,             --物料Id
		ItemRequiredQty decimal(18, 6) , --工单明细需求量
		ItemIssuedQty decimal(18, 6) ,   --工单明细已发放数量
		IsCompete bit ,
		WHPerson nvarchar(50) ,
		CreateDate datetime,
		SMTMountItemId char(12), 
		SLotNO nvarchar(50), --料槽号
		SLotNORequesdQty decimal(18,6) default 0,
		SLotNOIssueQty decimal(18,6) default 0,
		IsOK bit  default 0
	)

	insert into @MO
	(
	    MOId ,
	    ProductId,
		CreateDate
	)
	SELECT distinct
	    MO.MOId ,
	    MO.ProductId,
		min(MaterialIssuanceMO.CreateDate)
	FROM MO (nolock)
	inner join MaterialIssuanceMO (nolock) on MO.MOId = MaterialIssuanceMO.MOId
	Where
		MO.FactoryId = @UFactoryId
	And MaterialIssuanceId = @I_ParentPKId
	group by
		MO. MOId ,
	    ProductId
		

	insert into @MOItem
	(
	    MOItemId ,
	    MOId ,
		LineSequence,
	    ProductId ,
	    WareHouseId ,
	    ItemRequiredQty ,
	    ItemIssuedQty ,
	    WHPerson ,
	    CreateDate
	)
	SELECT 
		MOItem.MOItemId,
		MOItem.MOId ,
		MOItem.LineSequence,
		MOItem.ProductId ,
		Workcenter.WorkcenterId,
		MOItem.ItemQtyRequired,
		MOItem.ItemQtyIssued,
		Product.WHPerson,
		MO.CreateDate
	FROM  MOItem(nolock)  
	inner join @MO MO on MOItem.MOId = MO.MOId and MOItem.ProductId <> MO.ProductId
	inner join Product(nolock) on MOItem.ProductId =Product.ProductId
	inner join ProductRoot(nolock) on Product.ProductRootId =ProductRoot.ProductRootId
	LEFT join Product_LGORT(nolock)  on Product_LGORT.ProductId = Product.ProductId and Product_LGORT.FactoryId=@UFactoryId
	left join Workcenter(nolock) on Workcenter.WorkcenterId = Product_LGORT.LGORT
	WHERE
		MOItem.DeleteFlag<>'X'
	and  ItemQtyRequired  > 0
	--And 

	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	begin

		--A类
		insert into @MOItemSMT
		(
			MOItemId,
			LineSequence,
			WareHouseId,
			MOId,
			ProductId,
			ItemRequiredQty,
			ItemIssuedQty,
			IsCompete,
			WHPerson,
			CreateDate,
			SMTMountItemId,
			SLotNO,
			SLotNORequesdQty
		)
		exec TxnBase_CheckProductIssueSMTMount
		    @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
		    @I_LanguageId = '' ,                         -- char(1)
		    @I_PlugInCommand = '' ,                      -- varchar(5)
		    @I_OrBitUserId = '' ,                        -- char(12)
		    @I_OrBitUserName = N'' ,                     -- nvarchar(100)
		    @I_ResourceId = '' ,                         -- char(12)
		    @I_ResourceName = N'' ,                      -- nvarchar(100)
		    @FactoryId = @UFactoryId ,                            -- char(12)
		    @ProductIssutId = @I_ParentPKId ,                       -- char(12)
		    @WorkCenterId = @ToWorkcenterId ,                         -- char(12)
		    @ProductTypeSTDId = @ProductTypeAId                       -- char(12)


		--C类
		insert into @MOItemSMT
		(
			MOItemId,
			LineSequence,
			WareHouseId,
			MOId,
			ProductId,
			ItemRequiredQty,
			ItemIssuedQty,
			IsCompete,
			WHPerson,
			CreateDate,
			SMTMountItemId,
			SLotNO,
			SLotNORequesdQty
		)
		exec TxnBase_CheckProductIssueSMTMount
		    @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
		    @I_LanguageId = '' ,                         -- char(1)
		    @I_PlugInCommand = '' ,                      -- varchar(5)
		    @I_OrBitUserId = '' ,                        -- char(12)
		    @I_OrBitUserName = N'' ,                     -- nvarchar(100)
		    @I_ResourceId = '' ,                         -- char(12)
		    @I_ResourceName = N'' ,                      -- nvarchar(100)
		    @FactoryId = @UFactoryId ,                            -- char(12)
		    @ProductIssutId = @I_ParentPKId ,                       -- char(12)
		    @WorkCenterId = @ToWorkcenterId ,                         -- char(12)
		    @ProductTypeSTDId = @ProductTypeCId                       -- char(12)

		declare @MOItemTable table
		(
			MOName nvarchar(50),
			MOItemId char(12),
			LineSequence nvarchar(50),
			ProductTypeName nvarchar(50),
			ProductName nvarchar(50),
			ProductDescription nvarchar(200),
			ItemRequiredQty float,
			ItemIssuedQty float,
			[剩余数量] float,
			LGORT nvarchar(50),
			WHPerson nvarchar(50),
			CreateDate datetime,
			SLotNO nvarchar(50),
			SLotNORequesdQty float
		)


		insert into @MOItemTable
		(
		    MOName ,
			MOItemId,
			LineSequence,
		    ProductTypeName ,
		    ProductName ,
		    ProductDescription ,
		    ItemRequiredQty ,
		    ItemIssuedQty ,
		    剩余数量 ,
		    LGORT ,
		    WHPerson ,
		    CreateDate ,
		    SLotNO ,
		    SLotNORequesdQty
		)
		--SELECT distinct
		--	MO.MOName,
		--	ProductTypeName ,
		--	ProductName ,
		--	ProductDescription ,
		--	cast(isnull (ItemQtyRequired, 0)as int) as  TotalQtyRequesd ,
		--	cast(isnull (ItemQtyIssued, 0) as int)as TotalQtyIssued ,
		--	cast(isnull (ItemQtyRequired, 0) - isnull (ItemQtyIssued, 0)as int) AS '剩余数量' , --RequiredQty ,
		--	Product_LGORT.LGORT,
		--	WHPerson,
		--	'' as CreateDate,
		--	--MaterialIssuanceMO.CreateDate,
		--	'' as SLotNO,
		--	0 as SLotNORequesdQty
		--FROM MaterialIssuanceMO (nolock)
		--INNER JOIN MO(nolock) ON MO.MOId =MaterialIssuanceMO.MOId
		--INNER JOIN  MOItem(nolock) on MOItem.MOItemId=MOItem.MOItemId
		--inner join Product(nolock) on MOItem.ProductId =Product.ProductId
		--inner join ProductRoot(nolock) on Product.ProductRootId =ProductRoot.ProductRootId
		--LEFT join Product_LGORT(nolock)  on Product_LGORT.ProductId = Product.ProductId and Product_LGORT.FactoryId=@UFactoryId
		--inner JOIN ProductTypeSTD(nolock) ON ProductTypeSTD.ProductTypeSTDID =Product.ProductTypeSTDID
		--WHERE
		--	MaterialIssuanceId = @I_ParentPKId
		--And MOItem.DeleteFlag<>'X'
		--and  ItemQtyRequired  > 0
		--And ProductTypeSTD.ProductTypeName in('B类')
		--group by
		--    MOName,
		--	ProductTypeName ,
		--	ProductName ,
		--	ProductDescription ,
		--	Product_LGORT.LGORT,
		--	WHPerson,
		--	MaterialIssuanceMO.CreateDate
	--union all
	SELECT
			MO.MOName,
			MI.MOItemId,
			MI.LineSequence,
			ProductTypeName ,
			ProductName ,
			ProductDescription ,
			cast(isnull (MI.ItemRequiredQty, 0) as int ) ,
			cast(isnull (MI.ItemIssuedQty, 0)as int) ,
			cast(isnull (MI.ItemRequiredQty, 0) - isnull (MI.ItemIssuedQty, 0)as int) AS '剩余数量' , --RequiredQty ,
			Product_LGORT.LGORT,--'','','',0
			isNull(MI.WHPerson,''),
			isNull(MI.CreateDate,''),
			isNull(SML.SLotNO,''),
			cast(isNull(SML.SLotNORequesdQty,0) as int) as SLotNORequesdQty
	FROM @MOItem MI
	Left join @MOItemSMT SML on  IsNull(SML.MOItemId,'') = MI.MOItemId
	inner join MO (nolock) on MO.MOId = MI.MOId
	inner join Product (nolock) on MI.ProductId = Product.ProductId
	inner join ProductRoot (nolock) on Product.ProductRootId = ProductRoot.ProductRootId
	LEFT join Product_LGORT(nolock)  on Product_LGORT.ProductId = Product.ProductId and Product_LGORT.FactoryId=@UFactoryId
	inner JOIN ProductTypeSTD (nolock) ON ProductTypeSTD.ProductTypeSTDID = Product.ProductTypeSTDID
	order by 
			ProductName

		select
	distinct
		ProductTypeName ,
		ProductName ,
		ProductDescription ,
		SUM(ItemRequiredQty) as MOBOMQty,
		SUM(ItemIssuedQty) AS 实际发料,
		SUM(剩余数量) AS 剩余数量,
		LGORT ,
		WHPerson 
		
	from @MOItemTable a
	group by

		ProductTypeName ,
		ProductName ,
		ProductDescription ,
		LGORT ,
		WHPerson 

	return 0
	 end

End TRY
begin CATCH

	Set @I_ReturnMessage='ServerMessage:'+cast(ERRor_line() as nvarchar(10))+','+ERROR_MESSAGE()
	return -1
End CATCH
   return 0
END







