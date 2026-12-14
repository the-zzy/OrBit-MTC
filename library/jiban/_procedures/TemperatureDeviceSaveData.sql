-- =====================================================================
-- 基板 TPDD 温湿度设备台账 · 03：SaveData 只允许改「设备名称 / 设备简称」
-- 目标库：基板 MES 正式 OrBitXIZC（jiban-mes-prod / 172.16.9.111）
--
-- 口径（用户确认）：本页只维护已登记设备，**不允许新增、不允许删除**，
--   且**只允许修改「设备名称」「设备简称」两个字段**。
--
-- 改动：
--   1) UPDATE 只写 DeviceName / DeviceShortName / ModifyDate 三列；
--      Floor / LocationNo / Location / SupplierDeviceType 一律保持库内原值
--      （客户端已设 IsReadOnly=1；这里再兜一层，旧客户端传值也不会改库）。
--   2) 去掉楼层 / 仓库位置 / 供应商设备类型的三段校验（这三列已不再更新）。
--   3) 保留：@I_PKId 必填、台账无此 SN 即拒绝（不允许新增）、SN 不允许修改。
--   4) 新增：设备名称、设备简称不允许清空。
--   5) 参数签名不变（客户端按元字段传参）；修改历史写法不变。
--
-- 回滚：rollback/03-TemperatureDeviceSaveData.sql（= 现网原文改 ALTER）
-- =====================================================================
CREATE PROCEDURE [dbo].[TemperatureDeviceSaveData]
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
    -- 业务字段参数（必须与元字段一一对应；只读字段仍会传值，本过程不改它们）
    @SN                  CHAR(12)       = '',   -- 设备序列号（主键，只读）
    @DeviceName          NVARCHAR(100)  = N'',  -- 设备名称（可改）
    @DeviceShortName     NVARCHAR(100)  = N'',  -- 设备简称（可改）
    @Floor               NVARCHAR(10)   = N'',  -- 楼层（只读，不更新）
    @LocationNo          NVARCHAR(10)   = N'',  -- 仓库位置（只读，不更新）
    @WarehouseLocationName NVARCHAR(200) = N'', -- 仓库名称（只读，不更新）
    @SupplierDeviceType  NVARCHAR(100)  = N''   -- 供应商设备类型（只读，不更新）
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @ModifyObject    NVARCHAR(50) = N'TemperatureDevice';
    DECLARE @ModifyType      NVARCHAR(10);
    DECLARE @FieldsValueOld  NVARCHAR(MAX);
    DECLARE @FieldsValueNew  NVARCHAR(MAX);
    DECLARE @FieldsChanged   NVARCHAR(MAX);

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

        /* 不允许新增：台账里没有这个 SN 直接拒绝 */
        IF NOT EXISTS (SELECT 1 FROM dbo.TemperatureDevice t WITH (NOLOCK) WHERE t.SN = @I_PKId)
        BEGIN
            SET @I_ReturnMessage      = N'ServerMessage:设备台账无此 SN，本页只允许维护已登记设备，不支持新增';
            SET @I_ExceptionFieldName = N'SN';
            RETURN -1;
        END

        /* SN 是主键，不允许改 */
        IF LTRIM(RTRIM(@SN)) <> '' AND LTRIM(RTRIM(@SN)) <> LTRIM(RTRIM(@I_PKId))
        BEGIN
            SET @I_ReturnMessage      = N'ServerMessage:SN 是台账主键，不允许修改';
            SET @I_ExceptionFieldName = N'SN';
            RETURN -1;
        END

        /* 只允许改的两个字段不允许清空 */
        IF LTRIM(RTRIM(ISNULL(@DeviceName, N''))) = N''
        BEGIN
            SET @I_ReturnMessage      = N'ServerMessage:设备名称不能为空';
            SET @I_ExceptionFieldName = N'DeviceName';
            RETURN -1;
        END

        IF LTRIM(RTRIM(ISNULL(@DeviceShortName, N''))) = N''
        BEGIN
            SET @I_ReturnMessage      = N'ServerMessage:设备简称不能为空';
            SET @I_ExceptionFieldName = N'DeviceShortName';
            RETURN -1;
        END

        EXEC dbo.SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueOld OUTPUT;

        /* 只更新允许修改的两列；楼层 / 仓库位置 / 仓库名称 / 供应商设备类型保持原值 */
        UPDATE dbo.TemperatureDevice
        SET DeviceName      = LTRIM(RTRIM(@DeviceName)),
            DeviceShortName = LTRIM(RTRIM(@DeviceShortName)),
            ModifyDate      = GETDATE()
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
