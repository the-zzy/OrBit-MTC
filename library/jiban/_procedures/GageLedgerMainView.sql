
-- =============================================
-- Author:		<administrator>
-- Create date: <10 27 2014  4:28PM>
-- Description:	为GageLedger创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[GageLedgerMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
		DECLARE @PrenetSalvage FLOAT ,@ExpectedServiceLife INT,@ExpectedTotalProduction BIGINT,@ProductionThismonth INT,
	@NetSalvageRate FLOAT ,@YearlyDepreciation FLOAT ,@MonthDepreciation NVARCHAR( 20),
	@SinglePieceDepreciation NVARCHAR( 20),@MonthlyDepreciation NVARCHAR( 10),@BuyPrice FLOAT 
    SELECT @PrenetSalvage=PrenetSalvage,@ExpectedServiceLife=ExpectedServiceLife,
	@ExpectedTotalProduction=ExpectedTotalProduction,
	@ProductionThismonth=ProductionThismonth,
	@BuyPrice=BuyPrice FROM dbo.Equipment WHERE EquipmentId =@I_PKId 
	 
	 IF (@PrenetSalvage IS NULL OR @PrenetSalvage=0) or (@ExpectedServiceLife IS NULL OR @ExpectedServiceLife=0) or (@BuyPrice IS NULL OR @BuyPrice=0)
	 BEGIN
	  
	 SET @NetSalvageRate='0'
	 SET @YearlyDepreciation='0'
	 SET @MonthDepreciation='0'
	 SET @SinglePieceDepreciation='0'
	 SET @MonthlyDepreciation='0'
     END     
	 ELSE
     BEGIN
	 ----预计净残值率=预计净残值/原始价值*100%
	 SET @NetSalvageRate= (@PrenetSalvage/@BuyPrice) * 100
	---年折旧率=（l-预计净残值率）／预计使用寿命（年）  月折旧率=年折旧率/12
	 
	SET @YearlyDepreciation= @NetSalvageRate/@ExpectedServiceLife
	----月折旧率=年折旧率/12
	SET @MonthDepreciation=CONVERT(NVARCHAR(30),@YearlyDepreciation/12)
	 end
 
 


SELECT Equipment.EquipmentId,  product.ProductId AS GageTypeId , ProductRoot.ProductName AS typecode, Equipment.GageSerialNM, Equipment.AssetsType, 
               Equipment.ABCtype ,Equipment.ManufacturingNumber AS  LeaFaNum ,Equipment.Maker , Equipment.FixedAssetNumber AS AssetsNum, Equipment.EquipmentNumber AS GageCode, 
                ProductFamily.ProductFamilyName AS GageType, Product.ProductDescription AS GageName, 
                Product.ProductDescription_1 AS GageModel, UOM.UOMName AS unit, Equipment.BuyPrice AS Price, 
                Equipment.PurchaseDate AS BuyDate, UserCode.UserCodeName AS GageStatus, 
                Workcenter.WorkcenterName AS LibraryLocation, Equipment.UseReq,
				Equipment.LeadingPerson,Equipment.LentDate,Equipment.GageDisableReasons,Equipment.GageMaintenanceReasons ,Equipment.ScrapReason,Equipment.LostReason,Equipment.CaliUnit,Equipment.CheckCycle,
				Equipment.CheckDate,Equipment.CheckResults,Equipment.NextCheckDate AS NextSongJianDate,Equipment.EffectiveDate, Equipment.workcenterId AS LibraryLocationId, 
                Equipment.PrenetSalvage AS GagePrenetSalvage,Equipment.ExpectedServiceLife AS GageExpectedServiceLife,CONVERT(NVARCHAR(10), @NetSalvageRate) AS GageNetSalvageRate, 
               CONVERT(NVARCHAR(10), @YearlyDepreciation) AS gageYearlyDepreciation,CONVERT(NVARCHAR(10), @MonthDepreciation) AS gageMonthDepreciation
                
FROM      ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId INNER JOIN
                ProductFamily ON ProductRoot.ProductFamilyId = ProductFamily.ProductFamilyId INNER JOIN
                Equipment ON Product.ProductId = Equipment.EquipmentNOId LEFT OUTER JOIN
                Workcenter ON Equipment.workcenterId = Workcenter.WorkcenterId LEFT OUTER JOIN
                UOM ON Product.UsageUOMId = UOM.UOMId LEFT OUTER JOIN
                UserCode ON Equipment.GageStatusId = UserCode.UserCodeId
WHERE  Equipment.EquipmentId =@I_PKId 

			
			 
			return 0

END



