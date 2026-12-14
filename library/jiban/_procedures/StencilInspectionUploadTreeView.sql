-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.10.15>
-- Description:       钢网检测上传 TreeView（ToolManage 子页，MeshCode=ToolNumber）
-- =============================================
CREATE  PROCEDURE [dbo].[StencilInspectionUploadTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,
    @I_LanguageId CHAR(1) = '1',
    @I_PlugInCommand VARCHAR(5) = '',
    @I_FiltCondition NVARCHAR(MAX) = '',
    @I_OrBitUserId CHAR(12) = '',
    @I_OrBitUserName NVARCHAR(100) = '',
    @I_ResourceId CHAR(12) = '',
    @I_ResourceName NVARCHAR(100) = '',
    @I_PKId CHAR(12) = '',
    @I_ParentPKId CHAR(12) = '',
    @I_Parameter NVARCHAR(100) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    IF LTRIM(RTRIM(ISNULL(@I_PKId, N''))) <> N''
    BEGIN
        EXEC dbo.StencilInspectionUploadMainView @I_PKId = @I_PKId;
        RETURN 0;
    END;

    SELECT
        a.StencilInspectionUploadId, a.MeshCode, a.BillStatus, a.TensionJudge, a.FinalResult,
        a.InspectTime, a.VendorName, a.CreateDate
    FROM dbo.StencilInspectionUpload a WITH (NOLOCK)
    INNER JOIN dbo.ToolManage b WITH (NOLOCK) ON b.ToolNumber = a.MeshCode
    WHERE (@I_ParentPKId = N'' OR b.ToolManageId = @I_ParentPKId)
    ORDER BY a.CreateDate DESC;

    RETURN 0;
END;
