 
-- =============================================
-- Author:		<administrator>
-- Create date: <05 11 2010 10:51AM>
-- Description:	为Equipment创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EquipmentMainView]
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
	  
	 SET @NetSalvageRate=''
	 SET @YearlyDepreciation=''
	 SET @MonthDepreciation=''
	 SET @SinglePieceDepreciation=''
	 SET @MonthlyDepreciation=''
     END     
	 ELSE
     BEGIN
	 ----预计净残值率=预计净残值/原始价值*100%
	 SET @NetSalvageRate= (@PrenetSalvage/@BuyPrice) * 100
	---年折旧率=（l-预计净残值率）／预计使用寿命（年）  月折旧率=年折旧率/12
	 
	SET @YearlyDepreciation= @NetSalvageRate/@ExpectedServiceLife
	----月折旧率=年折旧率/12
	SET @MonthDepreciation=CONVERT(NVARCHAR(30),@YearlyDepreciation/12)
	 
	--------甲公司的一台机器设备原价为680000元，
	--------预计生产产品产量为2000000件，预计净残值率为3 ％，
	--------本月生产产品34000件。则该台机器设备的月折旧额计算如下：
	---例如单件折旧额=680000元×（1-3％）/2000000件  =0．3298（元／件）  
	IF @ExpectedTotalProduction IS NULL OR @ExpectedTotalProduction=0
	begin
	SET @SinglePieceDepreciation=''
	end
	ELSE
    BEGIN
    SET @SinglePieceDepreciation=(@BuyPrice * @NetSalvageRate)/@ExpectedTotalProduction
	end
	IF @ProductionThismonth IS NULL OR @ProductionThismonth=0
	begin
	SET @MonthlyDepreciation=''
	END
	ELSE
    BEGIN
	----月折旧额=34000×0．3298=11213．2（元） 
	SET @MonthlyDepreciation=(@ProductionThismonth * @NetSalvageRate) /100
    END    
    
     END


SELECT   Equipment.EquipmentId,Product.ProductId AS EquipmentNOId, ProductRoot.ProductName AS EquipmentNOCode, Product.ProductDescription AS EquipmentName, 
                Product.ProductDescription_1 AS EquipmentTypeNO,Product.ProductDescription_2 AS EquipmentCfg,Product.manufacturerInfor ,Equipment.ManufacturingNumber, Equipment.FixedAssetNumber, Equipment.EquipmentNumber, 
                UserCode.UserCodeName AS EquipmentStatus, Equipment.EquipmentStatusId, Equipment.EquipmentTypeId, 
				 ProductFamily.ProductFamilyName AS classification,
                UserCode_1.UserCodeName AS EquipmentType, Equipment.WorkshopId, Equipment.EquipmentLocation,Equipment.InstallDate, 
                Workshop.WorkshopNM AS workshopname, Equipment.BuyPrice, Equipment.PurchaseDate, Equipment.Vendor, 
                Equipment.WarrantyEndDate, Equipment.ResponsibilityUser, Equipment.Note, 
                Equipment.EquipmentPictrue ,PrenetSalvage,@NetSalvageRate AS NetSalvageRate,
				ExpectedServiceLife,CONVERT(NVARCHAR(10),@YearlyDepreciation) AS YearlyDepreciation, @MonthDepreciation AS MonthDepreciation,
				 ExpectedTotalProduction,@SinglePieceDepreciation AS SinglePieceDepreciation ,ProductionThismonth,
				 @MonthlyDepreciation AS MonthlyDepreciation
FROM      UserCode RIGHT OUTER JOIN
                Equipment INNER JOIN
                ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId ON 
                Equipment.EquipmentNOId = Product.ProductId INNER JOIN
                ProductFamily ON ProductRoot.ProductFamilyId = ProductFamily.ProductFamilyId LEFT OUTER JOIN
                REGEquipment ON Equipment.REGEquipmentId = REGEquipment.REGEquipmentId LEFT OUTER JOIN
                Workshop ON Equipment.WorkshopId = Workshop.WorkshopId ON 
                UserCode.UserCodeId = Equipment.EquipmentStatusId LEFT OUTER JOIN
                UserCode AS UserCode_1 ON Equipment.EquipmentTypeId = UserCode_1.UserCodeId
			where EquipmentId=@I_PKId
			
			return 0

END
