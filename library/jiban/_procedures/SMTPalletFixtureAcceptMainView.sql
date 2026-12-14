
-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.10.17>
-- Description:       SMT托盘治具验收单 MainView
-- =============================================
CREATE PROCEDURE [dbo].[SMTPalletFixtureAcceptMainView]
    @I_PKId CHAR(12) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED; 
     
    SELECT
        a.SMTPalletFixtureAcceptId,
        a.VendorName, a.AcceptDept, a.AcceptDate,
        a.FixtureName, a.ProductModel, a.AcceptQty,
        a.HeatSpreadJudge,
        a.StructuralSupportStrengthJudge, a.StructuralSupportGapJudge,
        a.LoadUnloadDesignJudge, a.FoolProofDesignJudge,
        a.PcbSlotProtrudeJudge, a.PcbSlotSizeJudge, a.LocatingPinJudge,
        a.EsdRequirementDesc, a.EsdSurfaceResistMin, a.EsdSurfaceResistMax, a.EsdFrictionVoltageMax,
        a.SurfaceResistValue, a.FrictionVoltageValue, a.EsdProtectionJudge,
        a.SurfaceTreatmentNoDamageJudge, a.SurfaceTreatmentAnodizeJudge, a.SurfaceTreatmentMarkingJudge,
        a.FinalResult,
        CASE a.FinalResult
            WHEN N'Pass' THEN N'合格'
            WHEN N'Fail' THEN N'不合格'
            ELSE N''
        END AS FinalResultName,
        a.AcceptInspectorCode, a.AcceptInspectorName,
        a.ModifyDate
    FROM dbo.SMTPalletFixtureAccept a WITH (NOLOCK)
    WHERE a.SMTPalletFixtureAcceptId = @I_PKId;

    RETURN 0;
END;
