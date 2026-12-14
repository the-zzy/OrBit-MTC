
-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.09.20>
-- Description:       验收单删除：仅创建人且草稿/退回
-- =============================================
CREATE PROCEDURE [dbo].[InspectBillDeleteData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,
    @I_LanguageId CHAR(1) = '1',
    @I_PlugInCommand VARCHAR(5) = '',
    @I_OrBitUserId CHAR(12) = '',
    @I_OrBitUserName NVARCHAR(100) = '',
    @I_ResourceId CHAR(12) = '',
    @I_ResourceName NVARCHAR(100) = '',
    @I_PKId CHAR(12) = '',
    @I_ParentPKId CHAR(12) = '',
    @I_Parameter NVARCHAR(100) = ''
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
        SET @I_ReturnMessage = N'';

        DECLARE @BillStatus VARCHAR(20);
        DECLARE @CreateUser CHAR(12);

        IF LTRIM(@I_PKId) = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:未提供主键';
            RETURN -1;
        END;

        SELECT @BillStatus = BillStatus, @CreateUser = CreateUser
        FROM dbo.InspectBill WITH (NOLOCK)
        WHERE InspectBillId = @I_PKId AND IsCancel = 0;

        IF @BillStatus IS NULL
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:记录不存在或已删除';
            RETURN -1;
        END;

        IF @BillStatus NOT IN (N'Draft', N'Returned')
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:仅草稿或退回状态可删除';
            RETURN -1;
        END;

        IF @CreateUser <> @I_OrBitUserId
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:只能删除自己创建的验收单';
            RETURN -1;
        END;

        DECLARE @FieldsChanged NVARCHAR(MAX);
        EXEC dbo.SysGetTableFieldsCombine N'InspectBill', @I_PKId, @FieldsChanged OUTPUT;

        UPDATE dbo.InspectBill SET IsCancel = 1, ModifyDate = GETDATE() WHERE InspectBillId = @I_PKId;
        UPDATE dbo.InspectBillItem SET IsCancel = 1, ModifyDate = GETDATE() WHERE InspectBillId = @I_PKId AND IsCancel = 0;

        EXEC dbo.SysWriteInModifyHistory @ObjectName = N'InspectBill', @TablePKId = @I_PKId,
            @ModifyType = N'Delete', @UserName = @I_OrBitUserName, @ModifyHistory = @FieldsChanged;

        SET @I_ReturnMessage = N'ServerMessage:操作成功';
        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();
        INSERT INTO dbo.SqlProcedureIssueLog (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId)
        VALUES (N'InspectBillDeleteData', N'SQL_EXCEPTION', N'CATCH', N'验收单删除异常', @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId);
        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;
