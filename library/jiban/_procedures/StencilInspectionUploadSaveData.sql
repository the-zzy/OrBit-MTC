-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.10.15>
-- Description:       钢网检测 Draft/Returned 人工补录保存，保存后调用自动判定
-- [元字段三一致] 业务参名与 StencilInspectionUploadMainView SELECT 相同
-- =============================================
CREATE  PROCEDURE [dbo].[StencilInspectionUploadSaveData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,
    @I_IsNewRow BIT = 0 OUTPUT,
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT,
    @I_LanguageId CHAR(1) = '1',
    @I_PlugInCommand VARCHAR(5) = '',
    @I_OrBitUserId CHAR(12) = '',
    @I_OrBitUserName NVARCHAR(100) = '',
    @I_ResourceId CHAR(12) = '',
    @I_ResourceName NVARCHAR(100) = '',
    @I_PKId CHAR(12) = '',
    @I_SourcePKId CHAR(12) = '',
    @I_ParentPKId CHAR(12) = '',
    @I_Parameter NVARCHAR(100) = '',
    @StencilInspectionUploadId CHAR(12) = '',
    @BillStatus VARCHAR(20) = '',
    @MeshCode NVARCHAR(50) = '',
    @InspectTime DATETIME = NULL,
    @VendorName NVARCHAR(200) = '',
    @VendorCode NVARCHAR(200) = '',
    @StencilType NVARCHAR(100) = '',
    @FrameSize NVARCHAR(200) = '',
    @SteelThickness NVARCHAR(50) = '',
    @StencilSurfaceJudge NVARCHAR(10) = '',
    @FlatnessValue DECIMAL(18, 3) = 0,
    @FlatnessJudge NVARCHAR(10) = '',
    @PadsPosJudge NVARCHAR(10) = '',
    @PadsShapeJudge NVARCHAR(10) = '',
    @Chip01005LMin DECIMAL(18, 3) = 0,
    @Chip01005LMax DECIMAL(18, 3) = 0,
    @Chip01005WMin DECIMAL(18, 3) = 0,
    @Chip01005WMax DECIMAL(18, 3) = 0,
    @Chip01005L DECIMAL(18, 3) = 0,
    @Chip01005W DECIMAL(18, 3) = 0,
    @Chip01005Judge NVARCHAR(10) = '',
    @Chip0201LMin DECIMAL(18, 3) = 0,
    @Chip0201LMax DECIMAL(18, 3) = 0,
    @Chip0201WMin DECIMAL(18, 3) = 0,
    @Chip0201WMax DECIMAL(18, 3) = 0,
    @Chip0201L DECIMAL(18, 3) = 0,
    @Chip0201W DECIMAL(18, 3) = 0,
    @Chip0201Judge NVARCHAR(10) = '',
    @Bga04Min DECIMAL(18, 3) = 0,
    @Bga04Max DECIMAL(18, 3) = 0,
    @Bga04Value DECIMAL(18, 3) = 0,
    @Bga04Judge NVARCHAR(10) = '',
    @Bga05Min DECIMAL(18, 3) = 0,
    @Bga05Max DECIMAL(18, 3) = 0,
    @Bga05Value DECIMAL(18, 3) = 0,
    @Bga05Judge NVARCHAR(10) = '',
    @Ic04Min DECIMAL(18, 3) = 0,
    @Ic04Max DECIMAL(18, 3) = 0,
    @Ic04Value DECIMAL(18, 3) = 0,
    @Ic04Judge NVARCHAR(10) = '',
    @Ic05Min DECIMAL(18, 3) = 0,
    @Ic05Max DECIMAL(18, 3) = 0,
    @Ic05Value DECIMAL(18, 3) = 0,
    @Ic05Judge NVARCHAR(10) = '',
    @AspectRatio DECIMAL(18, 3) = 0,
    @AreaRatio DECIMAL(18, 3) = 0,
    @MinComponentJudge NVARCHAR(10) = '',
    @MarkPointJudge NVARCHAR(10) = '',
    @Tension1 FLOAT = 0,
    @Tension2 FLOAT = 0,
    @Tension3 FLOAT = 0,
    @Tension4 FLOAT = 0,
    @Tension5 FLOAT = 0,
    @TensionMinLimit FLOAT = 0,
    @TensionMaxLimit FLOAT = 0,
    @TensionJudge NVARCHAR(10) = '',
    @FinalResult VARCHAR(10) = '',
    @SubmitInspectorCode NVARCHAR(100) = '',
    @SubmitDate DATETIME = NULL,
    @ReviewerCode NVARCHAR(100) = '',
    @ReviewerName NVARCHAR(100) = '',
    @ReviewDate DATETIME = NULL,
    @ReviewRemark NVARCHAR(500) = '',
    @ReturnReason NVARCHAR(500) = '', 
    @CreateDate DATETIME = NULL
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = N'';
        SET @I_IsNewRow = 0;
        SET @I_ExceptionFieldName = N'';

        IF LTRIM(RTRIM(ISNULL(@StencilInspectionUploadId, N''))) = N''
            SET @StencilInspectionUploadId = LTRIM(RTRIM(ISNULL(@I_PKId, N'')));

        IF LTRIM(RTRIM(ISNULL(@StencilInspectionUploadId, N''))) = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:请选择记录；新数据仅由设备接口写入';
            RETURN -1;
        END;

        DECLARE @CurStatus VARCHAR(20);
        SELECT @CurStatus = BillStatus
        FROM dbo.StencilInspectionUpload WITH (NOLOCK)
        WHERE StencilInspectionUploadId = @StencilInspectionUploadId;

        IF @CurStatus IS NULL
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:记录不存在';
            RETURN -1;
        END;

        IF @CurStatus NOT IN (N'Draft', N'Returned')
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:待审核或已审核通过的单据不可修改';
            RETURN -1;
        END;

        UPDATE dbo.StencilInspectionUpload
        SET
            VendorName = @VendorName,
            VendorCode = @VendorCode,
            StencilType = @StencilType,
            StencilSurfaceJudge = @StencilSurfaceJudge,
            FlatnessValue = @FlatnessValue,
            FlatnessJudge = CASE WHEN @FlatnessJudge IN (N'OK', N'NG') THEN @FlatnessJudge ELSE FlatnessJudge END,
            Chip01005L = @Chip01005L,
            Chip01005W = @Chip01005W,
            Chip0201L = @Chip0201L,
            Chip0201W = @Chip0201W,
            Bga04Value = @Bga04Value,
            Bga05Value = @Bga05Value,
            Ic04Value = @Ic04Value,
            Ic05Value = @Ic05Value,
            MarkPointJudge = CASE WHEN @MarkPointJudge IN (N'OK', N'NG') THEN @MarkPointJudge ELSE MarkPointJudge END,
            SubmitInspectorCode = @SubmitInspectorCode
        WHERE StencilInspectionUploadId = @StencilInspectionUploadId;

        EXEC dbo.StencilInspectionUploadApplyAutoJudge @StencilInspectionUploadId = @StencilInspectionUploadId;


		
        DECLARE @FinalResultNow VARCHAR(10);
        DECLARE @VendorNameNow NVARCHAR(200), @VendorCodeNow NVARCHAR(200);
        DECLARE @StencilTypeNow NVARCHAR(100), @InspectorNow NVARCHAR(100);
        SELECT
            @FinalResultNow = FinalResult,
            @VendorNameNow = VendorName,
            @VendorCodeNow = VendorCode,
            @StencilTypeNow = StencilType,
            @InspectorNow = SubmitInspectorCode
        FROM dbo.StencilInspectionUpload WITH (NOLOCK)
        WHERE StencilInspectionUploadId = @StencilInspectionUploadId;

        IF @FinalResultNow = N'Pass'
           AND LTRIM(RTRIM(ISNULL(@VendorNameNow, N''))) <> N''
           AND LTRIM(RTRIM(ISNULL(@VendorCodeNow, N''))) <> N''
           AND LTRIM(RTRIM(ISNULL(@StencilTypeNow, N''))) <> N''
           AND LTRIM(RTRIM(ISNULL(@InspectorNow, N''))) <> N''
        BEGIN
            UPDATE dbo.StencilInspectionUpload
            SET BillStatus = N'Approved',
                SubmitDate = GETDATE(),
                ReviewerCode = LEFT(LTRIM(RTRIM(ISNULL(@I_OrBitUserName, N''))), 100),
                ReviewerName = N'自动审核',
                ReviewDate = GETDATE(),
                ReviewRemark = N'按已填写检验项自动审核通过',
                ReturnReason = N''
            WHERE StencilInspectionUploadId = @StencilInspectionUploadId;

            SET @I_ReturnMessage = N'ServerMessage:保存成功，检验总结果 Pass，已自动审核通过';
        END
        ELSE IF @FinalResultNow = N'Pass'
            SET @I_ReturnMessage = N'ServerMessage:已保存。检验总结果 Pass，但供应商、模板类型或检验员工号未填齐，未自动审核';
        ELSE IF @FinalResultNow = N'Fail'
            SET @I_ReturnMessage = N'ServerMessage:已保存。存在 NG 项，检验总结果 Fail，未审核通过';
        ELSE
            SET @I_ReturnMessage = N'ServerMessage:已保存。尚未填写检验项，未自动审核';



        SET @I_ReturnMessage = N'ServerMessage:保存成功';
        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog (
            ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId
        )
        VALUES (
            N'StencilInspectionUploadSaveData', N'SQL_EXCEPTION', N'CATCH',
            N'钢网检测补录保存异常', @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId
        );

        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;
