 
-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.09.20>
-- Description:       模板填写项保存
-- =============================================
CREATE  PROCEDURE [dbo].[InspectTemplateItemSaveData]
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
    @InspectTemplateItemId CHAR(12) = '',      -- 填写项主键
    @InspectTemplateId CHAR(12) = '',          -- 模板主键
    @Seq INT = 0,                              -- 序号
    @GroupName NVARCHAR(50) = '',              -- 分组
    @ItemCode NVARCHAR(50) = '',               -- 项目编码
    @ItemName NVARCHAR(100) = '',              -- 项目名称
    @ItemHint NVARCHAR(500) = '',              -- 检验要求
    @InputType VARCHAR(20) = '',               -- 输入类型
    @SelectOptions NVARCHAR(200) = '',         -- 选项
    @MinValue DECIMAL(18,4) = 0,               -- 下限1
    @MaxValue DECIMAL(18,4) = 0,               -- 上限1
    @MinValue2 DECIMAL(18,4) = 0,              -- 下限2
    @MaxValue2 DECIMAL(18,4) = 0,              -- 上限2
    @Unit NVARCHAR(20) = '',                   -- 单位
    @IsRequired BIT = 0,                       -- 必填
    @HasOkNg BIT = 0,                          -- 带OK/NG
    @IsForceBillNG BIT = 0,                    -- NG则整单NG
    @SkipRangeCheck BIT = 0,                   -- 不卡范围
    @CreateDate DATETIME = NULL,               -- 创建时间
    @ModifyDate DATETIME = NULL,               -- 修改时间
    @IsCancel BIT = 0                          -- 是否作废
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SET @I_ReturnMessage = N'';
        SET @I_IsNewRow = 0;
        SET @I_ExceptionFieldName = N'';

        DECLARE @ModifyObject NVARCHAR(50) = N'InspectTemplateItem';
        DECLARE @ModifyType NVARCHAR(10);
        DECLARE @FieldsChanged NVARCHAR(MAX);
        DECLARE @FieldsValueOld NVARCHAR(MAX);
        DECLARE @FieldsValueNew NVARCHAR(MAX);

        IF LTRIM(@I_PKId) = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:未提供主键';
            RETURN -1;
        END;

        IF LTRIM(RTRIM(ISNULL(@InspectTemplateId, N''))) = N''
            SET @InspectTemplateId = @I_ParentPKId;

        SET @ItemCode = LTRIM(RTRIM(ISNULL(@ItemCode, N'')));
        SET @ItemName = LTRIM(RTRIM(ISNULL(@ItemName, N'')));
        SET @InputType = LTRIM(RTRIM(ISNULL(@InputType, N'')));

        IF LTRIM(RTRIM(@InspectTemplateId)) = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:请先选择模板';
            SET @I_ExceptionFieldName = N'InspectTemplateId';
            RETURN -1;
        END;

        IF @ItemCode = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:项目编码不能为空';
            SET @I_ExceptionFieldName = N'ItemCode';
            RETURN -1;
        END;

        IF @ItemName = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:项目名称不能为空';
            SET @I_ExceptionFieldName = N'ItemName';
            RETURN -1;
        END;

        IF @InputType = N'OkNg'
            SET @InputType = N'Bit';

        IF NOT EXISTS (
            SELECT 1
            FROM dbo.UserCode p WITH (NOLOCK)
            INNER JOIN dbo.UserCode c WITH (NOLOCK) ON c.ParentUserCodeId = p.UserCodeId
            WHERE p.UserCodeName = N'验收填写项输入类型'
              AND c.UserCodeName = @InputType
        )
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:输入类型未在用户代码(UCOD)中维护';
            SET @I_ExceptionFieldName = N'InputType';
            RETURN -1;
        END;

        IF @InputType = N'Bit' AND LTRIM(RTRIM(ISNULL(@SelectOptions, N''))) = N''
            SET @SelectOptions = N'OK|NG';

        IF @HasOkNg = 1 AND @InputType NOT IN (N'Bit', N'Select') AND LTRIM(RTRIM(ISNULL(@SelectOptions, N''))) = N''
            SET @SelectOptions = N'OK|NG';

        IF @InputType IN (N'Select', N'Bit') AND LTRIM(RTRIM(ISNULL(@SelectOptions, N''))) = N''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:Select/Bit 类型必须填写 SelectOptions，用 | 分隔（Bit 默认 OK|NG）';
            SET @I_ExceptionFieldName = N'SelectOptions';
            RETURN -1;
        END;

        IF @InputType = N'Bit'
            SET @HasOkNg = 0;

        IF EXISTS (
            SELECT 1 FROM dbo.InspectTemplateItem WITH (NOLOCK)
            WHERE InspectTemplateId = @InspectTemplateId AND ItemCode = @ItemCode
              AND IsCancel = 0 AND InspectTemplateItemId <> @I_PKId
        )
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:同一模板下项目编码不能重复';
            SET @I_ExceptionFieldName = N'ItemCode';
            RETURN -1;
        END;

        IF NOT EXISTS (SELECT 1 FROM dbo.InspectTemplateItem WITH (NOLOCK) WHERE InspectTemplateItemId = @I_PKId)
        BEGIN
            INSERT INTO dbo.InspectTemplateItem (
                InspectTemplateItemId, InspectTemplateId, Seq, GroupName, ItemCode, ItemName, ItemHint,
                InputType, SelectOptions, MinValue, MaxValue, MinValue2, MaxValue2, Unit,
                IsRequired, HasOkNg, IsForceBillNG, SkipRangeCheck, CreateDate, ModifyDate, IsCancel
            )
            VALUES (
                @I_PKId, @InspectTemplateId, @Seq, @GroupName, @ItemCode, @ItemName, @ItemHint,
                @InputType, @SelectOptions, @MinValue, @MaxValue, @MinValue2, @MaxValue2, @Unit,
                @IsRequired, @HasOkNg, @IsForceBillNG, @SkipRangeCheck, GETDATE(), GETDATE(), 0
            );
            SET @I_IsNewRow = 1;
            SET @ModifyType = N'Insert';
            EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsChanged OUTPUT;
        END
        ELSE
        BEGIN
            EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueOld OUTPUT;
            UPDATE dbo.InspectTemplateItem
            SET Seq = @Seq, GroupName = @GroupName, ItemCode = @ItemCode, ItemName = @ItemName,
                ItemHint = @ItemHint, InputType = @InputType, SelectOptions = @SelectOptions,
                MinValue = @MinValue, MaxValue = @MaxValue, MinValue2 = @MinValue2, MaxValue2 = @MaxValue2,
                Unit = @Unit, IsRequired = @IsRequired, HasOkNg = @HasOkNg,
                IsForceBillNG = @IsForceBillNG, SkipRangeCheck = @SkipRangeCheck, ModifyDate = GETDATE()
            WHERE InspectTemplateItemId = @I_PKId;
            SET @ModifyType = N'Update';
            EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueNew OUTPUT;
            EXEC dbo.SysGetTableFieldsCompare @FieldsValueOld, @FieldsValueNew, @FieldsChanged OUTPUT;
        END;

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
        VALUES (N'InspectTemplateItemSaveData', N'SQL_EXCEPTION', N'CATCH', N'模板填写项保存异常', @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId);
        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;


