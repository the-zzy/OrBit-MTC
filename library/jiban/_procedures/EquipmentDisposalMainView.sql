
-- =============================================
-- Author:		<administrator>
-- Create date: <12 21 2015  1:07PM>
-- Description:	为EquipmentDisposal创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EquipmentDisposalMainView]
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
	DECLARE @equipmentid CHAR(12)
	SELECT @equipmentid=EquipmentId  FROM dbo.EquipmentDisposal WHERE EquipmentDisposalId =@I_PKId 
    SELECT @PrenetSalvage=PrenetSalvage,@ExpectedServiceLife=ExpectedServiceLife,
	@ExpectedTotalProduction=ExpectedTotalProduction,
	@ProductionThismonth=ProductionThismonth,
	@BuyPrice=BuyPrice FROM dbo.Equipment WHERE EquipmentId =@equipmentid 
	 
	 IF (@PrenetSalvage IS NULL OR @PrenetSalvage=0) and (@ExpectedServiceLife IS NULL OR @ExpectedServiceLife=0) AND (@BuyPrice IS NULL OR @BuyPrice=0)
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

 


			SELECT   EquipmentDisposal.EquipmentId, EquipmentDisposal.EquipmentDisposalSN, 
                ProductRoot.ProductName AS equipmentCode, Product.ProductDescription AS equipmentName, 
                Product.ProductDescription_1 AS equipmentSpc, Equipment.EquipmentNumber AS equipmentNumber, 
                Equipment.FixedAssetNumber AS equipmentFixNumber, EquipmentDisposal.EquipmentDisposalContens, 
                Equipment.PurchaseDate, Equipment.BuyPrice , Workshop.WorkshopNM AS userworkshop, Equipment.EquipmentLocation AS installLocal, 
				EquipmentDisposal.SellOff AS preSellOff,PrenetSalvage,@NetSalvageRate AS NetSalvageRate,
				ExpectedServiceLife,CONVERT(NVARCHAR(10),@YearlyDepreciation) AS YearlyDepreciation, @MonthDepreciation AS MonthDepreciation,
				 ExpectedTotalProduction,@SinglePieceDepreciation AS SinglePieceDepreciation ,ProductionThismonth,
				 @MonthlyDepreciation AS MonthlyDepreciation
FROM      Product INNER JOIN
                ProductRoot ON Product.ProductRootId = ProductRoot.ProductRootId INNER JOIN
                EquipmentDisposal INNER JOIN
                Equipment ON EquipmentDisposal.EquipmentId = Equipment.EquipmentId ON 
                Product.ProductId = Equipment.EquipmentNOId INNER JOIN
                Workshop ON Equipment.WorkshopId = Workshop.WorkshopId
			where EquipmentDisposalId=@I_PKId
			return 0

END