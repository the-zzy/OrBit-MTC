-- =====================================================================
-- 基板 TPDD 温湿度设备台账 · 回滚：TemperatureDeviceSaveData 恢复为发布前定义
-- 目标库：基板 MES 正式 OrBitXIZC（jiban-mes-prod / 172.16.9.111）
-- 来源：2026-12-10 procedure_pull 拉到的现网原文，只把 CREATE 改成 ALTER。
-- =====================================================================
ALTER PROCEDURE [dbo].[TemperatureDeviceSaveData]
    @I_ReturnMessage      NVARCHAR(MAX) = '' OUTPUT,
    @I_IsNewRow           BIT           = 0  OUTPUT,
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT,
    @I_LanguageId         CHAR(1)       = '1',
    @I_PlugInCommand      VARCHAR(5)    = '',
    @I_OrBitUserId        CHAR(12)      = '',
    @I_OrBitUserName      NVARCHAR(100) = '',
    @I_ResourceId         CHAR(12)      = '',
    @I_ResourceName       NVARCHAR(100) = '',
    @I_PKId               CHAR(12)      = '',
    @I_SourcePKId         CHAR(12)      = '',
    @I_ParentPKId         CHAR(12)      = '',
    @I_Parameter          NVARCHAR(100) = '',
    -- 业务字段参数（必须与元字段一一对应）
    @SN                  CHAR(12)       = '',   -- 设备序列号（主键，只读）
    @DeviceName          NVARCHAR(100)  = N'',  -- 设备名称
    @DeviceShortName     NVARCHAR(100)  = N'',  -- 设备简称
    @Floor               NVARCHAR(10)   = N'',  -- 楼层
    @LocationNo          NVARCHAR(10)   = N'',  -- 仓库位置（数字编号）
    @WarehouseLocationName NVARCHAR(200) = N'', -- 仓库位置名称（落库到 Location 列）
    @SupplierDeviceType  NVARCHAR(100)  = N''   -- 供应商设备类型（下拉，UserCode）
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @ModifyObject    NVARCHAR(50) = N'TemperatureDevice';
    DECLARE @ModifyType      NVARCHAR(10);
    DECLARE @FieldsValueOld  NVARCHAR(MAX);
    DECLARE @FieldsValueNew  NVARCHAR(MAX);
    DECLARE @FieldsChanged   NVARCHAR(MAX);

    DECLARE @vFloor      INT;
    DECLARE @sFloor      NVARCHAR(20);
    DECLARE @vLocationNo INT;
    DECLARE @sLocationNo NVARCHAR(20);
    DECLARE @sLocName    NVARCHAR(200);

    BEGIN TRY
        SET @I_ReturnMessage      = '';
        SET @I_IsNewRow           = 0;
        SET @I_ExceptionFieldName = '';
        SET @ModifyType           = '';

        IF LTRIM(RTRIM(@I_PKId)) = ''
        BEGIN
            SET @I_ReturnMessage      = N'ServerMessage:No PKId applied';
            SET @I_ExceptionFieldName = N'SN';
            RETURN -1;
        END

        IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice t WITH (NOLOCK) WHERE t.SN = @I_PKId)
        BEGIN
            SET @I_ReturnMessage      = N'ServerMessage:设备台账无此 SN，本页只允许维护已登记设备，不支持新增';
            SET @I_ExceptionFieldName = N'SN';
            RETURN -1;
        END

        IF LTRIM(RTRIM(@SN)) <> '' AND LTRIM(RTRIM(@SN)) <> LTRIM(RTRIM(@I_PKId))
        BEGIN
            SET @I_ReturnMessage      = N'ServerMessage:SN 是台账主键，不允许修改';
            SET @I_ExceptionFieldName = N'SN';
            RETURN -1;
        END

        SET @sFloor = NULLIF(LTRIM(RTRIM(@Floor)), N'');
        SET @vFloor = TRY_CONVERT(INT, @sFloor);

        /* 楼层：基板温湿度设备只维护 2 层；外厂设备留空 */
        IF @sFloor IS NOT NULL AND @vFloor IS NULL
        BEGIN
            SET @I_ReturnMessage      = N'ServerMessage:楼层必须填写数字';
            SET @I_ExceptionFieldName = N'Floor';
            RETURN -1;
        END
        IF @vFloor IS NOT NULL AND @vFloor <> 2
        BEGIN
            SET @I_ReturnMessage      = N'ServerMessage:基板温湿度设备只维护 2 层数据，楼层只能填 2（外厂设备留空）';
            SET @I_ExceptionFieldName = N'Floor';
            RETURN -1;
        END

        SET @sLocationNo = NULLIF(LTRIM(RTRIM(@LocationNo)), N'');
        SET @vLocationNo = TRY_CONVERT(INT, @sLocationNo);
        IF @sLocationNo IS NOT NULL AND (@vLocationNo IS NULL OR @vLocationNo < 0 OR @vLocationNo > 999)
        BEGIN
            SET @I_ReturnMessage      = N'ServerMessage:仓库位置必须填数字编号（0-999 的整数），未定编号请留空';
            SET @I_ExceptionFieldName = N'LocationNo';
            RETURN -1;
        END

        /* 供应商设备类型：必须是 UserCode 值列表里的值 */
        IF LTRIM(RTRIM(ISNULL(@SupplierDeviceType, N''))) <> N''
           AND NOT EXISTS (
                SELECT 1 FROM dbo.UserCode u WITH (NOLOCK)
                WHERE u.ParentUserCodeId =
                      (SELECT ParameterValue FROM dbo.SysParameter WITH (NOLOCK)
                       WHERE ParameterName = N'[UCOD:Supplier Device Type]')
                  AND u.UserCodeName = LTRIM(RTRIM(@SupplierDeviceType)))
        BEGIN
            SET @I_ReturnMessage      = N'ServerMessage:供应商设备类型不在值列表内，请从下拉中选择';
            SET @I_ExceptionFieldName = N'SupplierDeviceType';
            RETURN -1;
        END

        /* 仓库位置名称：空值不覆盖原值，防止旧客户端不传参时清空历史 */
        SET @sLocName = NULLIF(LTRIM(RTRIM(@WarehouseLocationName)), N'');

        EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueOld OUTPUT;

        UPDATE dbo.TemperatureDevice
        SET DeviceName         = ISNULL(@DeviceName, N''),
            DeviceShortName    = ISNULL(@DeviceShortName, N''),
            Floor              = @vFloor,
            LocationNo         = @vLocationNo,
            Location           = ISNULL(@sLocName, Location),
            SupplierDeviceType = ISNULL(@SupplierDeviceType, N''),
            ModifyDate         = GETDATE()
        WHERE SN = @I_PKId;

        SET @ModifyType = 'Update';

        EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueNew OUTPUT;
        EXEC dbo.SysGetTableFieldsCompare @FieldsValueOld, @FieldsValueNew, @FieldsChanged OUTPUT;

        IF @FieldsChanged IS NOT NULL AND @FieldsChanged <> ''
        BEGIN
            EXEC [dbo].[SysWriteInModifyHistory]
                @ObjectName    = @ModifyObject,
                @TablePKId     = @I_PKId,
                @ModifyType    = @ModifyType,
                @UserName      = @I_OrBitUserName,
                @I_ResourceId  = @I_ResourceId,
                @ModifyHistory = @FieldsChanged;
        END

        SET @I_ReturnMessage = N'ServerMessage:操作成功';
        RETURN 0;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.SqlProcedureIssueLog
              (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId)
        VALUES (N'TemperatureDeviceSaveData', N'SQL_EXCEPTION', N'CATCH', N'温湿度设备台账保存异常',
                ERROR_NUMBER(), ERROR_LINE(), ERROR_MESSAGE(), @I_OrBitUserId);

        SET @I_ReturnMessage      = N'ServerMessage:' + ERROR_MESSAGE();
        SET @I_ExceptionFieldName = N'SN';
        RETURN -1;
    END CATCH
END
