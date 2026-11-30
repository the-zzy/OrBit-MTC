-- =============================================
-- Description:	SMT 套料检查报表 —— 测试数据（种子数据）
-- Remark:		给「SMTKittingAuditReport」三层报表造数据用。
--              只写 SMTKittingReleaseLog（流水）+ SMTKittingRelease（当前状态），
--              **不碰** MOLotOnRecord / SMTMountItem 等业务表，不影响生产数据。
--              幂等：重跑会先删掉上次造的 SEED 数据再插。
--              环境：jiban-mes-test
-- =============================================

------------------------------------------------------------
-- 0. 清掉上次造的种子数据
------------------------------------------------------------
DELETE FROM dbo.SMTKittingReleaseLog WHERE Remark LIKE N'SEED:%';
GO

------------------------------------------------------------
-- 1. 核对流水（覆盖各种结论 / 闭环状态 / 跨班遗留）
------------------------------------------------------------
INSERT INTO dbo.SMTKittingReleaseLog
(
    MOId, MachineNumber, Side, SMTMountId, ShiftDate, ShiftCode, RoundNo,
    ConfirmSource, ConfirmOperator, ConfirmTime, ResultStatus, StatusBeforeReset, ClosureStatus,
    SlotTotal, SlotOK, SlotMiss, SlotMismatch, SlotReplace, SlotDataIssue, AbnormalCount,
    DurationSec, Remark, CreateDate
)
VALUES
-- 11-23 D班：老遗留，点了 NG 再没人管（跨班仍未闭环）
('MOD10000JRGI', 'S29_06', 'B', 'SMT100001N4K', '2026-11-23', 'D', 1,
 'EMP', '2009595', '2026-11-23 09:10:00', 1, 0, 1,
 40, 32, 8, 0, 0, 0, 8,
 12, N'SEED:11-23 D班 老遗留未闭环', GETDATE()),

-- 11-24 D班：S29_01 是真实跑出来的 NG（不在这里重复造）
-- 11-24 D班：NG 之后又点了 OK → 已闭环
('MOD10000JRGI', 'S29_02', 'A', 'SMT100001N4K', '2026-11-24', 'D', 1,
 'EMP', '2009595', '2026-11-24 10:05:00', 1, 0, 2,
 40, 37, 3, 0, 0, 0, 3,
 9, N'SEED:11-24 D班 NG后已闭环', GETDATE()),

-- 11-24 D班：扫描无异常，等品质点 OK
('MOD10000JRGI', 'S29_03', 'A', 'SMT100001N4K', '2026-11-24', 'D', 1,
 'EMP', '2009595', '2026-11-24 11:20:00', 3, 0, 0,
 40, 40, 0, 0, 0, 0, 0,
 7, N'SEED:11-24 D班 待点OK', GETDATE()),

-- 11-24 D班：已点 OK 放行
('MOD10000JRGI', 'S29_04', 'B', 'SMT100001N4K', '2026-11-24', 'D', 1,
 'EMP', '2009595', '2026-11-24 14:40:00', 2, 0, 0,
 40, 40, 0, 0, 0, 0, 0,
 6, N'SEED:11-24 D班 已点OK放行', GETDATE()),

-- 11-24 N班：夜班又扫出 NG，未闭环
('MOD10000JRGI', 'S29_01', 'B', 'SMT100001N4K', '2026-11-24', 'N', 1,
 'EMP', '2009595', '2026-11-24 19:20:00', 1, 0, 1,
 40, 28, 12, 0, 0, 0, 12,
 15, N'SEED:11-24 N班 NG未闭环', GETDATE()),

-- 11-24 N班：班次重置标记（真实流程里是上料过程跨过重置点时补的）
--             它晚于 11-24 D班 的 NG，所以那一行在报表里显示「班次已重置=是」
('MOD10000JRGI', 'S29_01', 'B', 'SMT100001N4K', '2026-11-24', 'N', 0,
 'SYS_RESET', 'SYSTEM', '2026-11-24 18:31:00', 0, 1, 0,
 0, 0, 0, 0, 0, 0, 0,
 0, N'SEED:11-24 班次重置', GETDATE()),

-- 11-25 D班：今天的 NG，未闭环
('MOD10000JRGI', 'S29_05', 'A', 'SMT100001N4K', '2026-11-25', 'D', 1,
 'EMP', '2009595', '2026-11-25 08:05:00', 1, 0, 1,
 40, 35, 5, 0, 0, 0, 5,
 8, N'SEED:11-25 D班 NG未闭环', GETDATE());
GO

------------------------------------------------------------
-- 2. 当前放行状态（报表「门禁当前状态」列靠它）
------------------------------------------------------------
DECLARE @MOId CHAR(12) = 'MOD10000JRGI';
DECLARE @Machine NVARCHAR(50);
DECLARE @Side NVARCHAR(10);
DECLARE @Status INT;
DECLARE @Abnormal INT;
DECLARE @Id CHAR(12);

DECLARE Cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT * FROM (VALUES
        ('S29_02', 'A', 2, 0),
        ('S29_03', 'A', 0, 0),
        ('S29_04', 'B', 2, 0),
        ('S29_05', 'A', 1, 5),
        ('S29_06', 'B', 1, 8)
    ) AS T(Machine, Side, Status, Abnormal);

OPEN Cur;
FETCH NEXT FROM Cur INTO @Machine, @Side, @Status, @Abnormal;

WHILE @@FETCH_STATUS = 0
BEGIN
    -- 注意：SELECT TOP 1 查不到行时变量不会被置空，必须先重置，
    --       否则会拿上一轮的 @Id 去 UPDATE 别的机台
    SET @Id = '';

    SELECT TOP 1 @Id = SMTKittingReleaseId
    FROM    dbo.SMTKittingRelease
    WHERE   MOId = @MOId AND MachineNumber = @Machine AND Side = @Side;

    IF ISNULL(@Id, '') = ''
    BEGIN
        SET @Id = dbo.Fn_GetObjectPKId(12, N'SMTKittingRelease', NEXT VALUE FOR dbo.SMTKittingRelease_PK);
        INSERT INTO dbo.SMTKittingRelease
        (
            SMTKittingReleaseId, MOId, MachineNumber, Side, SMTMountId,
            ReleaseStatus, AbnormalCount, ScanOperator, ScanTime, OKTime, OKOperator,
            IsCancel, CreateDate, ModifyDate
        )
        VALUES
        (
            @Id, @MOId, @Machine, @Side, 'SMT100001N4K',
            @Status, @Abnormal, '2009595', GETDATE(), NULL, '',
            0, GETDATE(), GETDATE()
        );
    END
    ELSE
    BEGIN
        UPDATE dbo.SMTKittingRelease
        SET     ReleaseStatus = @Status,
                AbnormalCount = @Abnormal,
                IsCancel = 0,
                ModifyDate = GETDATE()
        WHERE   SMTKittingReleaseId = @Id;
    END;

    FETCH NEXT FROM Cur INTO @Machine, @Side, @Status, @Abnormal;
END;

CLOSE Cur;
DEALLOCATE Cur;
GO

------------------------------------------------------------
-- 3. 核对
------------------------------------------------------------
SELECT '流水' AS Kind, ShiftDate, ShiftCode, MachineNumber, Side, ConfirmSource, ConfirmOperator,
       ConfirmTime, ResultStatus, ClosureStatus, AbnormalCount, Remark
FROM   dbo.SMTKittingReleaseLog
WHERE  Remark LIKE N'SEED:%' OR (ConfirmSource = 'EMP' AND ShiftDate = '2026-11-24')
ORDER BY ShiftDate, ShiftCode, ConfirmTime;

SELECT '状态' AS Kind, MOId, MachineNumber, Side, ReleaseStatus, AbnormalCount, IsCancel
FROM   dbo.SMTKittingRelease
WHERE  IsCancel = 0
ORDER BY MachineNumber, Side;
GO
