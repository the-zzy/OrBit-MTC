

-- ============================================================
-- 功能：SMT抛料记录 - 保存数据
-- ============================================================
CREATE PROCEDURE [dbo].[SMTDiscardRecordSaveData]
    -- 系统固定接口参数
    @I_ReturnMessage      NVARCHAR(MAX) = '' OUTPUT,
    @I_IsNewRow           BIT = 0 OUTPUT,
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT,
    @I_LanguageId         CHAR(1) = '1',
    @I_PlugInCommand      VARCHAR(5) = '',
    @I_OrBitUserId        CHAR(12) = '',
    @I_OrBitUserName      NVARCHAR(100) = '',
    @I_ResourceId         CHAR(12) = '',
    @I_ResourceName       NVARCHAR(100) = '',
    @I_PKId               CHAR(12) = '',
    @I_SourcePKId         CHAR(12) = '',
    @I_ParentPKId         CHAR(12) = '',
    @I_Parameter          NVARCHAR(100) = '',

    -- 业务字段参数
    @ReportDate           NVARCHAR(10) = '',     -- 报表日期
    @MOName               NVARCHAR(50) = '',      -- 工单号
    @WorkcenterName       NVARCHAR(50) = '',      -- 工作中心
    @ProductName          NVARCHAR(100) = '',     -- 产品名称
    @StationName          NVARCHAR(50) = '',      -- 工站名称
    @MaterialName         NVARCHAR(100) = '',     -- 物料名称
    @SuckQty              INT = 0,                -- 吸着数
    @MountQty             INT = 0,                -- 贴装数
    @MountRate            DECIMAL(5,2) = NULL,    -- 贴装率
    @DiscardRate          DECIMAL(5,2) = NULL,    -- 废弃率
    @BatchQty             INT = 0,                -- 批次数量
    @EquipmentModel       NVARCHAR(50) = '',      -- 设备型号
    @ImprovementMeasure   NVARCHAR(500) = '',     -- 改善措施
    @ImprovementPerson    NVARCHAR(50) = '',      -- 改善人
    @ConfirmPerson        NVARCHAR(50) = '',      -- 确认人
    @Remark               NVARCHAR(500) = '',     -- 备注
    @Operator             NVARCHAR(50) = '',      -- 操作员
    @CreateUserId         CHAR(12) = '',          -- 创建用户
    @ModelType            NVARCHAR(50) = ''       -- 型号类型
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        -- 初始化
        SET @I_ReturnMessage = '';
        SET @I_IsNewRow = 0;
        SET @I_ExceptionFieldName = '';

        -- 修改历史记录变量
        DECLARE @ModifyObject NVARCHAR(50) = 'SMTDiscardRecord';
        DECLARE @ModifyType NVARCHAR(10);
        DECLARE @FieldsChanged NVARCHAR(MAX);
        DECLARE @FieldsValueOld NVARCHAR(MAX);
        DECLARE @FieldsValueNew NVARCHAR(MAX);

        -- 检查主键
        IF LTRIM(@I_PKId) = ''
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:未提供主键';
            RETURN -1;
        END;

        -- 判断新增还是更新
        IF NOT EXISTS (SELECT 1 FROM SMTDiscardRecord WHERE DiscardRecordId = @I_PKId)
        BEGIN
            -- 新增
            INSERT INTO SMTDiscardRecord (
                DiscardRecordId, ReportDate, MOName, WorkcenterName,
                ProductName, StationName, MaterialName, SuckQty,
                MountQty, MountRate, DiscardRate, BatchQty,
                EquipmentModel, ImprovementMeasure, ImprovementPerson,
                ConfirmPerson, Remark, Operator, CreateDate,
                CreateUserId, ModelType
            )
            VALUES (
                @I_PKId, @ReportDate, @MOName, @WorkcenterName,
                @ProductName, @StationName, @MaterialName, @SuckQty,
                @MountQty, @MountRate, @DiscardRate, @BatchQty,
                @EquipmentModel, @ImprovementMeasure, @ImprovementPerson,
                @ConfirmPerson, @Remark, @Operator, GETDATE(),
                @I_OrBitUserId, @ModelType
            );

            SET @I_IsNewRow = 1;
            SET @ModifyType = 'Insert';

            -- 获取新增后的字段值
            EXEC SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsChanged OUTPUT;
        END
        ELSE
        BEGIN
            -- 更新前获取旧值
            EXEC SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueOld OUTPUT;

            -- 更新
            UPDATE SMTDiscardRecord SET
                ReportDate = @ReportDate,
                MOName = @MOName,
                WorkcenterName = @WorkcenterName,
                ProductName = @ProductName,
                StationName = @StationName,
                MaterialName = @MaterialName,
                SuckQty = @SuckQty,
                MountQty = @MountQty,
                MountRate = @MountRate,
                DiscardRate = @DiscardRate,
                BatchQty = @BatchQty,
                EquipmentModel = @EquipmentModel,
                ImprovementMeasure = @ImprovementMeasure,
                ImprovementPerson = @ImprovementPerson,
                ConfirmPerson = @ConfirmPerson,
                Remark = @Remark,
                Operator = @Operator,
                CreateUserId = @CreateUserId,
                ModelType = @ModelType
            WHERE DiscardRecordId = @I_PKId;

            SET @ModifyType = 'Update';

            -- 更新后获取新值
            EXEC SysGetTableFieldsCombine @ModifyObject, @I_PKId, @FieldsValueNew OUTPUT;

            -- 对比差异
            EXEC SysGetTableFieldsCompare @FieldsValueOld, @FieldsValueNew, @FieldsChanged OUTPUT;
        END;

        -- 写入修改历史（只有变化时才写入）
        IF @FieldsChanged <> ''
        BEGIN
            EXEC [dbo].[SysWriteInModifyHistory]
                @ObjectName = @ModifyObject,
                @TablePKId = @I_PKId,
                @ModifyType = @ModifyType,
                @UserName = @I_OrBitUserName,
                @ModifyHistory = @FieldsChanged;
        END;

        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum INT = ERROR_NUMBER();
        DECLARE @ErrLine INT = ERROR_LINE();
        DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

        INSERT INTO dbo.SqlProcedureIssueLog (
            ProcName, IssueType, StepCode, Message,
            ErrNumber, ErrLine, ErrMessage, OrBitUserId
        )
        VALUES (
            'SMTDiscardRecordSaveData', N'SQL_EXCEPTION', N'CATCH',
            N'SMT抛料记录保存异常', @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId
        );

        SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH
END;


