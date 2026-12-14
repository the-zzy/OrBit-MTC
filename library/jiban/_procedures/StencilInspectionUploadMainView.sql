-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.10.15>
-- Description:       钢网检测上传 MainView，字段与《报告字段对照.md》及 SaveData 三一致
-- =============================================
CREATE  PROCEDURE [dbo].[StencilInspectionUploadMainView]
    @I_PKId CHAR(12) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    SELECT
        a.StencilInspectionUploadId, a.BillStatus, a.MeshCode,a.SubmitInspectorCode, a.InspectTime,a.VendorName,b.Manufacturer AS  VendorCode, 
        a.FinalResult,  a.SubmitDate,
        a.ReviewerCode, a.ReviewerName, a.ReviewDate, a.ReviewRemark, a.ReturnReason,  a.CreateDate,
		a.FrameSize, a.SteelThickness,a.StencilType,
        a.StencilSurfaceJudge,  a.FlatnessJudge,a.PadsPosJudge,a.PadsShapeJudge, 
        a.Chip01005LMin, a.Chip01005LMax, a.Chip01005WMin, a.Chip01005WMax,a.Chip01005L, a.Chip01005W, a.Chip01005Judge,
		a.Chip0201LMin, a.Chip0201LMax, a.Chip0201WMin, a.Chip0201WMax,a.Chip0201L, a.Chip0201W, a.Chip0201Judge,
        a.Bga04Min, a.Bga04Max, a.Bga04Value, a.Bga04Judge,
        a.Bga05Min, a.Bga05Max, a.Bga05Value, a.Bga05Judge,
        a.Ic04Min, a.Ic04Max, a.Ic04Value, a.Ic04Judge,
        a.Ic05Min, a.Ic05Max, a.Ic05Value, a.Ic05Judge, 
        a.AspectRatio, a.AreaRatio, a.MinComponentJudge, a.MarkPointJudge, 
        a.Tension1, a.Tension2, a.Tension3, a.Tension4, a.Tension5,
        a.TensionMinLimit, a.TensionMaxLimit, a.TensionJudge 
    FROM dbo.StencilInspectionUpload a WITH (NOLOCK)
	INNER JOIN dbo.ToolManage b ON b.ToolNumber = a.MeshCode
    WHERE a.StencilInspectionUploadId = @I_PKId;

    RETURN 0;
END;
