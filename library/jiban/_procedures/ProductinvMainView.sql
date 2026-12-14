-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取Product主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[ProductinvMainView] @I_PKId CHAR(12) = ''					--主键
 --@I_OrBitUserId CHAR(12) = ''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @factoryid CHAR(12)= '';

	--SELECT @factoryid=FactoryId FROM dbo.SysUser WHERE UserId=@I_OrBitUserId
	
    SELECT   
		--Product.ProductId,
            ProductRoot.ProductName AS ProductName,
		--ProductRoot.ProductRootId, 
            Product.ProductRevision, Product.IsDefaultProduct, Product.IsActivity, 	
		--product.workcenterid,
            Workcenter.WorkcenterName AS WorkcenterName,product.ToolGroupid,k.GroupName AS ToolGroupname ,
		---product.locationid,
            Location.LocationName, Product.ProductFIFO AS ProductFIFOId, CASE Product.ProductFIFO
                                                                           WHEN '0' THEN '不管控'
                                                                           WHEN '1' THEN '一个月'
                                                                           WHEN '2' THEN '强制'
																		   WHEN '3' THEN '三个月'
																		   WHEN '4' THEN '半年'
                                                                         END AS ProductFIFO, Product.AgeTestTime,
            Product.SafeStorageTime, Product.WaitStayCyCle, Product.MaterialType, Product.PlanType,
            CASE WHEN Product.MaterialType = 0 THEN '一般材料'
                 WHEN Product.MaterialType = 9 THEN '辅助材料'
            END AS MaterialtypeName, dbo.Product.ComponentFlag, Product.Grade, Product.EngDesc, Product.EngVendorAddr,
            Product.EngVendorname, Product.EngModel, Product.ProductTypeSTDID, ProductTypeName, WHPerson,
            PersonInfo.PersonName AS WHPersonname, PWHPerson, z.PersonName AS PWHPersonname, Product.FactoryID, Factory.FactoryName, ProductTypeDescription,
            ArrivalTerm, LGORT, Product.IsAgvCell, Product.ProductDescription,product.CellType, product.ProductUsageAddress,IsBigTray,BigTrayDeposit
    FROM    Product (NOLOCK)
    LEFT JOIN ProductRoot (NOLOCK) ON ProductRoot.ProductRootId = Product.ProductRootId
    LEFT JOIN ProductTypeSTD (NOLOCK) ON Product.ProductTypeSTDID = ProductTypeSTD.ProductTypeSTDID
    LEFT JOIN Workcenter (NOLOCK) ON ( Workcenter.WorkcenterId = Product.WorkCenterId )
    LEFT JOIN Location  (NOLOCK) ON ( Location.LocationId = Product.LocationId )
    LEFT JOIN dbo.Product_LGORT (NOLOCK) ON Product_LGORT.ProductId = Product.ProductId AND Product_LGORT.FactoryId = Product.FactoryID
    LEFT JOIN dbo.Factory (NOLOCK) ON Factory.FactoryId = dbo.Product.FactoryID
    LEFT JOIN dbo.PersonInfo (NOLOCK) ON PersonInfo.PersonNumber = WHPerson
	LEFT JOIN dbo.PersonInfo z (NOLOCK) ON z.PersonNumber = PWHPerson
	LEFT JOIN dbo.ToolGroup k ON k.ToolGroupId = product.ToolGroupid
    WHERE   ( Product.ProductId = @I_PKId ); --AND Product_LGORT.FactoryId=@factoryid

    RETURN 0;
END;



