-- =============================================
-- Author:		深圳基板
-- Create date: 2026-08-19
-- Description: SMT抛料记录 - 树视图
-- Modify:      2026-08-19 WorkcenterName 线体列改为展示机器编码：
--              COALESCE(NULLIF(MachineNumber, ''), WorkcenterName)
--              - 新数据(PDA_SMTDiscardRecord 录入，机器编码存 MachineNumber 字段，如 S23_01)：显示机器编码
--              - 旧数据(MachineNumber 为空，仅存线体 WorkcenterName 如 S23)：回退显示线体
--              返回列名保持 WorkcenterName 不变，避免影响前端树绑定
-- 执行方式:    SSMS 手动执行（MCP 不支持 DDL）
-- =============================================
CREATE PROCEDURE [dbo].[SMTDiscardRecordTreeView]
    @I_ReturnMessage      NVARCHAR(MAX) = '' OUTPUT,
    @I_LanguageId         CHAR(1) = '1',
    @I_PlugInCommand      VARCHAR(5) = '',
    @I_FiltCondition      NVARCHAR(MAX) = '',
    @I_OrBitUserId        CHAR(12) = '',
    @I_OrBitUserName      NVARCHAR(100) = '',
    @I_ResourceId         CHAR(12) = '',
    @I_ResourceName       NVARCHAR(100) = '',
    @I_PKId               CHAR(12) = '',
    @I_ParentPKId         CHAR(12) = '',
    @I_Parameter          NVARCHAR(100) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    -- 当 SaveData 执行完成后刷新单行时执行
    IF @I_PKId <> ''
    BEGIN
        SELECT
            DiscardRecordId,
            ReportDate,
            MOName,
            COALESCE(NULLIF(MachineNumber, ''), WorkcenterName) AS WorkcenterName,
            ProductName,
            StationName,
            MaterialName,
            SuckQty,
            MountQty,
            MountRate,
            DiscardRate,
            BatchQty,
            EquipmentModel,
            ImprovementMeasure,
            ImprovementPerson,
            ConfirmPerson,
            Remark,
            Operator,
            CreateDate,
            CreateUserId,
            ModelType
        FROM SMTDiscardRecord WITH(NOLOCK)
        WHERE DiscardRecordId = @I_PKId;
        RETURN 0;
    END;

    -- 当子页面 SaveData 执行完成后刷新时执行（如果有子表）
    IF @I_ParentPKId <> ''
    BEGIN
        SELECT
            DiscardRecordId,
            ReportDate,
            MOName,
            COALESCE(NULLIF(MachineNumber, ''), WorkcenterName) AS WorkcenterName,
            ProductName,
            StationName,
            MaterialName,
            SuckQty,
            MountQty,
            MountRate,
            DiscardRate,
            BatchQty,
            EquipmentModel,
            ImprovementMeasure,
            ImprovementPerson,
            ConfirmPerson,
            Remark,
            Operator,
            CreateDate,
            CreateUserId,
            ModelType
        FROM SMTDiscardRecord WITH(NOLOCK)
        WHERE DiscardRecordId = @I_ParentPKId;
        RETURN 0;
    END;

    -- 返回所有数据
    SELECT
        DiscardRecordId,
        ReportDate,
        MOName,
        COALESCE(NULLIF(MachineNumber, ''), WorkcenterName) AS WorkcenterName,
        ProductName,
        StationName,
        MaterialName,
        SuckQty,
        MountQty,
        MountRate,
        DiscardRate,
        BatchQty,
        EquipmentModel,
        ImprovementMeasure,
        ImprovementPerson,
        ConfirmPerson,
        Remark,
        Operator,
        CreateDate,
        CreateUserId,
        ModelType
    FROM SMTDiscardRecord WITH(NOLOCK)
    ORDER BY CreateDate DESC;

    RETURN 0;
END;
