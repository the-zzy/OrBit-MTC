

-- ============================================================
-- 功能：SMT抛料记录 - 主视图
-- ============================================================
CREATE PROCEDURE [dbo].[SMTDiscardRecordMainView]
    @I_PKId CHAR(12) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    SELECT
        DiscardRecordId,
        ReportDate,
        MOName,
        WorkcenterName,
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


