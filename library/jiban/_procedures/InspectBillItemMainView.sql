
-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.09.20>
-- Description:       验收明细 MainView
-- =============================================
CREATE PROCEDURE [dbo].[InspectBillItemMainView]
    @I_PKId CHAR(12) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

 --   SELECT
 --       InspectBillItemId, InspectBillId, InspectTemplateItemId, Seq, GroupName, ItemCode,
 --       ItemName, ItemHint, InputType, SelectOptions, MinValue, MaxValue, MinValue2, MaxValue2,
 --       Unit, IsRequired, HasOkNg, IsForceBillNG, SkipRangeCheck,
 --       ValueText, ValueNum, ValueNum2, SelectValue, ItemResult,
 --       CreateDate, ModifyDate, IsCancel
 --   FROM dbo.InspectBillItem WITH (NOLOCK)
 --   WHERE InspectBillItemId = @I_PKId;
	--RETURN 
	 
	 
	--SELECT d.ItemCode ,  d.ValueText
	--	FROM dbo.InspectBill a 
	--	LEFT JOIN dbo.InspectBillItem d
	--		ON d.InspectBillId = a.InspectBillId  
	--	WHERE a.InspectBillId = 'IBIL000000RS'

	SELECT
		@I_PKId AS InspectBillItemId,
		MAX(CASE WHEN d.ItemCode = N'VendorName' THEN d.ValueText END) AS VendorName,
		MAX(CASE WHEN d.ItemCode = N'VendorCode' THEN d.ValueText END) AS VendorCode,
		MAX(CASE WHEN d.ItemCode = N'AcceptDept' THEN d.ValueText END) AS AcceptDept,
		MAX(CASE WHEN d.ItemCode = N'JigName' THEN d.ValueText END) AS JigName,
		MAX(CASE WHEN d.ItemCode = N'ProductModel' THEN d.ValueText END) AS ProductModel,
		MAX(CASE WHEN d.ItemCode = N'AcceptQty' THEN d.ValueText END) AS AcceptQty,
		MAX(CASE WHEN d.ItemCode = N'HeatVent' THEN d.ValueText END) AS HeatVent,
		MAX(CASE WHEN d.ItemCode = N'SupportPad' THEN d.ValueText END) AS SupportPad,
		MAX(CASE WHEN d.ItemCode = N'SupportGap' THEN d.ValueText END) AS SupportGap,
		MAX(CASE WHEN d.ItemCode = N'Handle' THEN d.ValueText END) AS Handle,
		MAX(CASE WHEN d.ItemCode = N'FoolProof' THEN d.ValueText END) AS FoolProof,
		MAX(CASE WHEN d.ItemCode = N'PcbProtrude' THEN d.ValueText END) AS PcbProtrude,
		MAX(CASE WHEN d.ItemCode = N'PcbSlot' THEN d.ValueText END) AS PcbSlot,
		MAX(CASE WHEN d.ItemCode = N'LocPin' THEN d.ValueText END) AS LocPin,
		MAX(CASE WHEN d.ItemCode = N'EsdMeasure' THEN d.ValueText END) AS EsdMeasure,
		MAX(CASE WHEN d.ItemCode = N'SurfaceBurr' THEN d.ValueText END) AS SurfaceBurr,
		MAX(CASE WHEN d.ItemCode = N'SurfaceAnodize' THEN d.ValueText END) AS SurfaceAnodize,
		MAX(CASE WHEN d.ItemCode = N'SurfaceMark' THEN d.ValueText END) AS SurfaceMark,
		MAX(CASE WHEN d.ItemCode = N'FactoryNo' THEN d.ValueText END) AS FactoryNo,
		MAX(CASE WHEN d.ItemCode = N'FilmAlign' THEN d.ValueText END) AS FilmAlign,
		MAX(CASE WHEN d.ItemCode = N'FrameSize' THEN d.ValueText END) AS FrameSize,
		MAX(CASE WHEN d.ItemCode = N'AluSpec' THEN d.ValueText END) AS AluSpec,
		MAX(CASE WHEN d.ItemCode = N'SteelThick' THEN d.ValueText END) AS SteelThick,
		MAX(CASE WHEN d.ItemCode = N'StencilType' THEN d.ValueText END) AS StencilType,
		MAX(CASE WHEN d.ItemCode = N'StencilSurface' THEN d.ValueText END) AS StencilSurface,
		MAX(CASE WHEN d.ItemCode = N'Flatness' THEN d.ValueText END) AS Flatness,
		MAX(CASE WHEN d.ItemCode = N'PadsPos' THEN d.ValueText END) AS PadsPos,
		MAX(CASE WHEN d.ItemCode = N'PadsShape' THEN d.ValueText END) AS PadsShape,
		MAX(CASE WHEN d.ItemCode = N'Chip01005' THEN d.ValueText END) AS Chip01005,
		MAX(CASE WHEN d.ItemCode = N'Chip0201' THEN d.ValueText END) AS Chip0201,
		MAX(CASE WHEN d.ItemCode = N'Bga04' THEN d.ValueText END) AS Bga04,
		MAX(CASE WHEN d.ItemCode = N'Bga05' THEN d.ValueText END) AS Bga05,
		MAX(CASE WHEN d.ItemCode = N'Ic04' THEN d.ValueText END) AS Ic04,
		MAX(CASE WHEN d.ItemCode = N'Ic05' THEN d.ValueText END) AS Ic05,
		MAX(CASE WHEN d.ItemCode = N'AperRatio' THEN d.ValueText END) AS AperRatio,
		MAX(CASE WHEN d.ItemCode = N'AperArea' THEN d.ValueText END) AS AperArea,
		MAX(CASE WHEN d.ItemCode = N'MarkPoint' THEN d.ValueText END) AS MarkPoint,
		MAX(CASE WHEN d.ItemCode = N'Tension1' THEN d.ValueText END) AS Tension1,
		MAX(CASE WHEN d.ItemCode = N'Tension2' THEN d.ValueText END) AS Tension2,
		MAX(CASE WHEN d.ItemCode = N'Tension3' THEN d.ValueText END) AS Tension3,
		MAX(CASE WHEN d.ItemCode = N'Tension4' THEN d.ValueText END) AS Tension4,
		MAX(CASE WHEN d.ItemCode = N'TensionC' THEN d.ValueText END) AS TensionC,
		MAX(CASE WHEN d.ItemCode = N'TensionResult' THEN d.ValueText END) AS TensionResult
	FROM dbo.InspectBill a 
	LEFT JOIN dbo.InspectBillItem d ON d.InspectBillId = a.InspectBillId  
	WHERE a.InspectBillId =@I_PKId;



    RETURN 0;
END;
