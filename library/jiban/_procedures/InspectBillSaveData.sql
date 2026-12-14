
-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.09.20>
-- Description:       SMT验收单保存：生成检验单号、复制模板项
-- =============================================
CREATE  PROCEDURE [dbo].[InspectBillSaveData]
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
   
    @InspectNo VARCHAR(30) = '',
    @InspectTemplateId CHAR(12) = '',
    @TemplateName NVARCHAR(100) = '',
    @BillStatus VARCHAR(20) = '',
    @BillStatusName NVARCHAR(20) = '',
    @FinalResult VARCHAR(10) = '', 
    @AcceptDate DATETIME = NULL,
    @InspectorCode NVARCHAR(100) = '',
    @InspectorName NVARCHAR(100) = '',  
    @CreateDate DATETIME = NULL,
    @ModifyDate DATETIME = NULL ,

	

	@ReturnReason NVARCHAR(500)='',
	@ReviewDate DATETIME=NULL,
	@ReviewerCode NVARCHAR(50)='',
	@ReviewerName NVARCHAR(50)='',
	@ReviewRemark NVARCHAR(500)=''
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = N'';
        SET @I_IsNewRow = 0;
        SET @I_ExceptionFieldName = N'';

        DECLARE @ModifyObject NVARCHAR(50) = N'InspectBill';
        DECLARE @ModifyType NVARCHAR(10);
        DECLARE @FieldsChanged NVARCHAR(MAX);
        DECLARE @FieldsValueOld NVARCHAR(MAX);
        DECLARE @FieldsValueNew NVARCHAR(MAX);
        DECLARE @NoPrefix VARCHAR(10);
        DECLARE @Today NVARCHAR(50);
        DECLARE @Seq INT;
        DECLARE @SNCounter INT;
        DECLARE @OldTemplateId CHAR(12);
        DECLARE @OldStatus VARCHAR(20); 


        IF LTRIM(@I_PKId) = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:未提供主键';
            RETURN -1;
        END;

        SET @InspectTemplateId = LTRIM(RTRIM(ISNULL(@InspectTemplateId, N'')));
        SET @InspectorCode = LTRIM(RTRIM(ISNULL(@InspectorCode, N'')));
        SET @FinalResult = LTRIM(RTRIM(ISNULL(@FinalResult, N'')));

        IF @InspectTemplateId = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:请选择验收模板';
            SET @I_ExceptionFieldName = N'InspectTemplateId';
            RETURN -1;
        END;

        IF NOT EXISTS (
            SELECT 1 FROM dbo.InspectTemplate WITH (NOLOCK)
            WHERE InspectTemplateId = @InspectTemplateId AND IsCancel = 0 AND IsActive = 1
        )
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:模板不存在或已停用';
            SET @I_ExceptionFieldName = N'InspectTemplateId';
            RETURN -1;
        END;

        IF @InspectorCode <> N''
        BEGIN
            IF NOT EXISTS (
                SELECT 1 FROM dbo.PersonInfo WITH (NOLOCK)
                WHERE PersonNumber = @InspectorCode AND IsActivity=1  
            )
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:检验员工号在'+ISNULL(@InspectorCode,'')+'中不存在或已停用';
                SET @I_ExceptionFieldName = N'InspectorCode';
                RETURN -1;
            END; 
        END;

        IF @FinalResult NOT IN (N'', N'Pass', N'Fail')
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:最后判定只能是空/Pass/Fail';
            SET @I_ExceptionFieldName = N'FinalResult';
            RETURN -1;
        END;

        IF NOT EXISTS (SELECT 1 FROM dbo.InspectBill WITH (NOLOCK) WHERE InspectBillId = @I_PKId)
        BEGIN
            SELECT @NoPrefix = NoPrefix
            FROM dbo.InspectTemplate WITH (NOLOCK)
            WHERE InspectTemplateId = @InspectTemplateId;

            SET @Today = ISNULL(@NoPrefix,'')+CONVERT(CHAR(8), GETDATE(), 112);

            EXEC dbo.TxnBase_GetSNCounter
                @SNCounterName = N'SMT验收检验单',
                @CounterType =@Today,
                @OwnerId = N'',
                @Year = N'',
                @Month = N'',
                @Week = N'',
                @Day = N'',
                @SNCounter = @SNCounter OUTPUT;

            IF @SNCounter IS NULL OR @SNCounter < 1 OR @SNCounter > 9999
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:当日检验单序号已超过四位流水上限';
                SET @I_ExceptionFieldName = N'InspectNo';
                RETURN -1;
            END;

            SET @Seq = @SNCounter;
            SET @InspectNo = @Today+ N'-' + RIGHT(N'0000' + CAST(@Seq AS VARCHAR(4)), 4);

            INSERT INTO dbo.InspectBill (
                InspectBillId, InspectNo, InspectTemplateId, BillStatus, FinalResult, AcceptDate,
                InspectorCode, ReviewerCode, ReviewDate, ReturnReason, 
                CreateDate, ModifyDate, IsCancel,CreateUser
            )
            VALUES (
                @I_PKId, @InspectNo, @InspectTemplateId, N'Draft', @FinalResult, GETDATE(),
                @InspectorCode,   N'', NULL , N'', 
                GETDATE(), GETDATE(), 0,@I_OrBitUserId
            );

            INSERT INTO dbo.InspectBillItem (
                InspectBillItemId, InspectBillId, InspectTemplateItemId, Seq, GroupName, ItemCode,
                ItemName, ItemHint, InputType, SelectOptions, MinValue, MaxValue, MinValue2, MaxValue2,
                Unit, IsRequired, HasOkNg, IsForceBillNG, SkipRangeCheck,
                ValueText, ValueNum, ValueNum2, SelectValue, ItemResult,
                CreateDate, ModifyDate, IsCancel
            )
            SELECT
                dbo.Fn_GetObjectPKId(12, 'InspectBillItem', NEXT VALUE FOR dbo.InspectBillItem_PK),
                @I_PKId, t.InspectTemplateItemId, t.Seq, t.GroupName, t.ItemCode,
                t.ItemName, t.ItemHint, t.InputType, t.SelectOptions, t.MinValue, t.MaxValue,
                t.MinValue2, t.MaxValue2, t.Unit, t.IsRequired, t.HasOkNg, t.IsForceBillNG, t.SkipRangeCheck,
                N'', 0, 0, N'', N'',
                GETDATE(), GETDATE(), 0
            FROM dbo.InspectTemplateItem t WITH (NOLOCK)
            WHERE t.InspectTemplateId = @InspectTemplateId AND t.IsCancel = 0;

            SET @I_IsNewRow = 1;
            SET @ModifyType = N'Insert';
            EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsChanged OUTPUT;
        END
        ELSE
        BEGIN
            SELECT
                @OldTemplateId = InspectTemplateId,
                @OldStatus = BillStatus 
            FROM dbo.InspectBill WITH (NOLOCK)
            WHERE InspectBillId = @I_PKId AND IsCancel = 0; 

       
            IF @OldStatus NOT IN (N'Draft', N'Returned')
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:仅草稿或退回状态可编辑';
                RETURN -1;
            END;

            IF @InspectTemplateId <> @OldTemplateId
            BEGIN
                SET @I_ReturnMessage = N'ServerMessage:已生成的单据不能更换模板';
                SET @I_ExceptionFieldName = N'InspectTemplateId';
                RETURN -1;
            END;

            EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueOld OUTPUT;

            UPDATE dbo.InspectBill
            SET FinalResult = @FinalResult,
                InspectorCode = @InspectorCode, 
                ModifyDate = GETDATE()
            WHERE InspectBillId = @I_PKId;

            SET @ModifyType = N'Update';
            EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueNew OUTPUT;
            EXEC dbo.SysGetTableFieldsCompare @FieldsValueOld, @FieldsValueNew, @FieldsChanged OUTPUT;
        END;

        --EXEC dbo.InspectBillSyncListFields @InspectBillId = @I_PKId;

        IF ISNULL(@FieldsChanged, N'') <> N''
            EXEC dbo.SysWriteInModifyHistory @ObjectName = @ModifyObject, @TablePKId = @I_PKId,
                @ModifyType = @ModifyType, @UserName = @I_OrBitUserName, @ModifyHistory = @FieldsChanged;

        SET @I_ReturnMessage = N'ServerMessage:操作成功';
        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();
        INSERT INTO dbo.SqlProcedureIssueLog (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId)
        VALUES (N'InspectBillSaveData', N'SQL_EXCEPTION', N'CATCH', N'验收单保存异常', @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId);
        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;
