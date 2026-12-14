-- =============================================
-- Author:		<HUALEI02>
-- Create date: <2021.01.18>
-- Description:	为MaterialIssuanceItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MConversion_MIssuanceItemTreeView]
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

	DECLARE @MaterialIssuanceID CHAR(12) = ''

	SELECT
		@MaterialIssuanceID = dbo.MConversion.MaterialIssuanceId
	FROM dbo.MConversion
	WHERE MConversionId = @I_ParentPKId
	 
	Select @UFactoryId=FactoryId,@UDivisionId=DivisionId from SysUser  where UserId=@I_OrBitUserId

	IF 	@MaterialIssuanceID<>''
	BEGIN
		SELECT
			MaterialIssuanceItemID ,
			MI.ProductId ,
			ProductTypeSTD.ProductTypeName ,
			PR.ProductName ,
			P.ProductDescription ,
			Convert (float, MI.ItemIssuedQty)  as ItemIssuedQty ,
			Convert (float, MI.AllotQty) as ProductAllotQty ,
			Convert (float, MI.DepositQty) as DepositQty ,
			Convert (float, MI.ItemIssuedQty)+Convert (float, MI.AllotQty) AS 合计发料数量,
			MI.UOMId ,
			UOM.UOMName ,
			WorkcenterName as WarehouseName,			
			P.WHPerson ,
			CONVERT(NVARCHAR(50),MI.CreateDate,120) AS CreateDate
		FROM	MaterialIssuanceItem MI (NOLOCK) 
		INNER JOIN Product P (NOLOCK) on P.ProductId = MI.ProductId
		INNER JOIN ProductRoot PR (NOLOCK) on PR.ProductRootId = P.ProductRootId
		inner join Product_LGORT PL (NOLOCK) on PL.ProductId = P.ProductId and PL.ProductId = MI.ProductId
		left join ProductTypeSTD (NOLOCK) on ProductTypeSTD.ProductTypeSTDID = P.ProductTypeSTDID
		left join Workcenter (NOLOCK) on Workcenter.WorkcenterId = MI.WareHouseId
		left join UOM (NOLOCK) on UOM.UOMId = P.UsageUOMId
		WHERE
			MI.MaterialIssuanceID = @MaterialIssuanceID
		And PL.FactoryId = @UFactoryId
			

		return 0
	END

		return 0
	
END



