CREATE    PROCEDURE [dbo].[InspectBillItemSaveData]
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

    @InspectBillId CHAR(12) = '',
    @VendorName NVARCHAR(200) = N'',
    @VendorCode NVARCHAR(200) = N'',
    @AcceptDept NVARCHAR(200) = N'',
    @FactoryNo NVARCHAR(200) = N'',
    @JigName NVARCHAR(200) = N'',
    @ProductModel NVARCHAR(200) = N'',
    @AcceptQty DECIMAL(18,4) = 0,
    @FilmAlign NVARCHAR(200) = N'',
    @HeatVent NVARCHAR(200) = N'',
    @FrameSize NVARCHAR(200) = N'',
    @SupportPad NVARCHAR(200) = N'',
    @AluSpec NVARCHAR(200) = N'',
    @SupportGap NVARCHAR(200) = N'',
    @Handle NVARCHAR(200) = N'',
    @SteelThick DECIMAL(18,4) = 0,
    @FoolProof NVARCHAR(200) = N'',
    @StencilType NVARCHAR(200) = N'',
    @PcbProtrude NVARCHAR(200) = N'',
    @StencilSurface NVARCHAR(200) = N'',
    @Flatness NVARCHAR(200) = N'',
    @PcbSlot NVARCHAR(200) = N'',
    @LocPin NVARCHAR(200) = N'',
    @PadsPos NVARCHAR(200) = N'',
    @EsdMeasure NVARCHAR(200) = N'',
    @PadsShape NVARCHAR(200) = N'',
    @SurfaceBurr NVARCHAR(200) = N'',
    @Chip01005 NVARCHAR(200) = N'',
    @SurfaceAnodize NVARCHAR(200) = N'',
    @Chip0201 NVARCHAR(200) = N'',
    @SurfaceMark NVARCHAR(200) = N'',
    @Bga04 DECIMAL(18,4) = 0,
    @Bga05 DECIMAL(18,4) = 0,
    @Ic04 DECIMAL(18,4) = 0,
    @Ic05 DECIMAL(18,4) = 0,
    @AperRatio DECIMAL(18,4) = 0,
    @AperArea DECIMAL(18,4) = 0,
    @MarkPoint NVARCHAR(200) = N'',
    @Tension1 DECIMAL(18,4) = 0,
    @Tension2 DECIMAL(18,4) = 0,
    @Tension3 DECIMAL(18,4) = 0,
    @Tension4 DECIMAL(18,4) = 0,
    @TensionC DECIMAL(18,4) = 0,
    @TensionResult NVARCHAR(200) = N'',
    @ModifyDate DATETIME = NULL
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = N'';
        SET @I_IsNewRow = 0;
        SET @I_ExceptionFieldName = N'';

        DECLARE @BillId CHAR(12) = LTRIM(RTRIM(@I_PKId));  
        IF @BillId = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:未提供验收单主键';
            RETURN -1;
        END;

        IF NOT EXISTS (SELECT 1 FROM dbo.InspectBill WITH (NOLOCK) WHERE InspectBillId = @BillId AND IsCancel = 0)
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:验收单不存在';
            RETURN -1;
        END;

        DECLARE @BillStatus VARCHAR(20);
        SELECT @BillStatus = BillStatus
        FROM dbo.InspectBill WITH (NOLOCK)
        WHERE InspectBillId = @BillId AND IsCancel = 0;

        IF @BillStatus NOT IN (N'Draft', N'Returned')
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:仅草稿或退回状态可填写';
            RETURN -1;
        END;


		  SET @I_ReturnMessage = N'ServerMessage:仅草稿或退回状态可填写'+ISNULL(@VendorName,'')+ +@BillId 
            RETURN -1;

        DECLARE @rv INT;
		IF ISNULL(@VendorName,'')<>'' 
			UPDATE a SET a.ValueText=@VendorName
			FROM	dbo.InspectBillItem a WHERE InspectBillId=@BillId AND a.ItemCode='VendorName'  
	 

        SET @I_ReturnMessage = N'ServerMessage:操作成功';
        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();
        INSERT INTO dbo.SqlProcedureIssueLog (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId)
        VALUES (N'InspectBillItemSaveData', N'SQL_EXCEPTION', N'CATCH', N'验收明细宽表保存异常', @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId);
        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;
