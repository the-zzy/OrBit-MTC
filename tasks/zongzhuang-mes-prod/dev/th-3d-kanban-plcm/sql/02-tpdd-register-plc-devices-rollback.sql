-- =====================================================================
-- 回滚：撤销需求 2 第一批（仅 TPDD 台账侧三件套）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 2026-12-08 五轮审查后改（阻断项）——回滚只按「本次实际插入的键」回退：
--   1) 台账行：按发布脚本输出的 (SN + SysPKId) 成对匹配删除。
--      只按 SN 删会误删同 SN 的替换行（SysPKId 不同）；只按时间窗删不能证明行归属。
--   2) 插件明细/告警：只删「本次插入的 SN」。本批**没有**发布取数过程
--      （APIBP_PLCEnvPull 不在本批），因此明细与告警表里这 5 台的数据不是本批写的；
--      按设备关联删会超出本批写入范围 → 本批**不删**明细与告警，只删台账行。
--   3) 码表项：按本次实际插入的 UserCodeId 删（发布脚本第 02 号文件会输出该值）；
--      按「父节点 + 名称」删可能删掉发布时被幂等跳过的既有项 → 不按名称删。
--   4) 平台下拉：按发布前的旧定义逐字恢复（VALUES 去掉 (N'PLC')）。
--
-- ⚠ 执行前必须把 @InsertedKeys（台账主键）和 @InsertedUserCodeId（码表主键）填进来。
--   这两个值来自发布脚本的输出（见 SQL-REVIEW.md 与 SQL-REVIEW-INPUT.md 章节 D）。
--   填不了就不执行 —— 本脚本不提供按名称/时间窗的模糊回退，宁可不回滚也不误删既有数据。
--
-- 事务：脚本内不开事务（事务由执行器统一管理）。若执行器无外层事务，
--       各批次按顺序独立生效；回滚本身可重复执行（第二次影响 0 行）。
-- ⚠ 若看板已引用这 5 台，回滚后看板不再显示该设备。
-- =====================================================================
SET NOCOUNT ON;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

-- ↓↓↓ 执行前把发布脚本输出的本次插入台账主键填进来（SN + SysPKId 必须成对）↓↓↓
DECLARE @InsertedKeys TABLE (
    SN      CHAR(12) NOT NULL PRIMARY KEY,
    SysPKId CHAR(12) NOT NULL
);
-- INSERT INTO @InsertedKeys (SN, SysPKId) VALUES ('3007667', 'TEMP000000XX'), ...;

-- ↓↓↓ 执行前把发布脚本第 02 号文件输出的本次新增码表主键填进来 ↓↓↓
-- ↓↓↓ 留空表示「本次没有新增码表项」（即发布时型号已存在、被幂等跳过）↓↓↓
DECLARE @InsertedUserCodeIds TABLE (
    UserCodeId CHAR(12) NOT NULL PRIMARY KEY
);
-- INSERT INTO @InsertedUserCodeIds (UserCodeId) VALUES ('URC100000XXX');

-- 批次 0（只读）：核对回滚范围。
-- 2026-12-08 六轮审查后改（阻断项）：原来「台账键清单为空 → 直接中止」会连带阻断
--   「只需要恢复平台下拉或码表项」的部分发布回退。
-- 2026-12-08 八轮审查后改（阻断项）：仅「空清单就跳过台账删除」分不清两种情况：
--   ①发布时确认没有新增台账行（全部幂等跳过）→ 本就不该删台账；
--   ②发布时新增了但键记录没留下来 → 跳过会让新增行留在库里。
--   现在用 @ExpectNoNewRows 显式区分：
--     = 1 → 已人工确认本次未新增台账行，跳过台账删除，继续回退码表与平台；
--     = 0（默认）→ 键记录必须存在；缺失就报错中止，不猜、不误删、也不漏删。
DECLARE @ExpectNoNewRows BIT = 0;   -- ↓↓↓ 发布时若确认未新增台账行，改成 1 ↓↓↓

IF NOT EXISTS (SELECT 1 FROM @InsertedKeys)
BEGIN
    IF @ExpectNoNewRows = 1
        SELECT N'提示：@ExpectNoNewRows=1，已确认本次未新增台账行，跳过批次 1、2。' AS Notice;
    ELSE
    BEGIN
        RAISERROR(N'回滚中止：@InsertedKeys 为空。分不清「本次确认无新增」与「键记录缺失」两种情况。若已确认本次未新增台账行，请把 @ExpectNoNewRows 改为 1 后重跑；否则请把发布脚本输出的本次插入主键（SN + SysPKId）填进 @InsertedKeys。本脚本不做模糊回退，避免漏删新增行或误删既有数据。', 16, 1);
        RETURN;
    END;
END;

-- 批次 0（只读）：列出将被删除的台账行，以及不匹配主键、因而被保留的行
SELECT t.SN, t.SysPKId, t.DeviceName, t.Floor, t.LocationNo, t.Platform,
       t.CreateDate, t.ModifyDate,
       CASE WHEN EXISTS (SELECT 1 FROM @InsertedKeys k
                         WHERE  RTRIM(k.SN) = RTRIM(t.SN)
                            AND  RTRIM(k.SysPKId) = RTRIM(t.SysPKId))
            THEN N'本次插入（主键清单命中）→ 将删除'
            ELSE N'主键不匹配 → 保留（可能是发布前已存在、被幂等跳过的行）' END AS RollbackDecision
FROM   dbo.TemperatureDevice t WITH (NOLOCK)
WHERE  ISNULL(t.Platform, N'1weilian') = N'PLC'
  AND  RTRIM(t.SN) IN (SELECT RTRIM(SN) FROM @InsertedKeys)
ORDER BY t.SN;

-- 批次 1：删台账行（SN + SysPKId 必须成对命中；键清单为空则跳过）
-- 2026-12-08 六轮审查后改（阻断项）：预览限定了 Platform='PLC'，实际删除没限定，
--   两者范围可能不同。删除条件补上同样的 Platform='PLC' 限定，与预览完全一致。
IF EXISTS (SELECT 1 FROM @InsertedKeys)
BEGIN
    DELETE FROM dbo.TemperatureDevice
    WHERE  ISNULL(Platform, N'1weilian') = N'PLC'
      AND EXISTS (SELECT 1 FROM @InsertedKeys k
                  WHERE  RTRIM(k.SN) = RTRIM(dbo.TemperatureDevice.SN)
                     AND  RTRIM(k.SysPKId) = RTRIM(dbo.TemperatureDevice.SysPKId));
    SELECT @@ROWCOUNT AS DeletedDeviceRows;
END
ELSE
    SELECT 0 AS DeletedDeviceRows;

-- 批次 2：复核（这 5 台应已不在台账里；键清单为空则跳过）
IF EXISTS (SELECT 1 FROM @InsertedKeys)
    SELECT t.SN, t.SysPKId, t.Platform, t.Floor, t.LocationNo, t.CreateDate
    FROM   dbo.TemperatureDevice t WITH (NOLOCK)
    WHERE  RTRIM(t.SN) IN (SELECT RTRIM(SN) FROM @InsertedKeys)
    ORDER BY t.SN;

-- 批次 2b：残留校验 —— 预期删除的键若仍留在台账里 → 抛错中止。
--   2026-12-08 八轮审查后改（阻断项）：原来删除后只展示结果，
--   删不掉也继续往下走（继续回退码表与平台），等于半回滚。
--   现在：预期删除的键必须全部消失，否则中止，不继续回退后续对象。
IF EXISTS (SELECT 1 FROM @InsertedKeys)
   AND EXISTS (
        SELECT 1
        FROM   dbo.TemperatureDevice t
        WHERE  ISNULL(t.Platform, N'1weilian') = N'PLC'
          AND  EXISTS (SELECT 1 FROM @InsertedKeys k
                       WHERE  RTRIM(k.SN) = RTRIM(t.SN)
                          AND  RTRIM(k.SysPKId) = RTRIM(t.SysPKId)))
BEGIN
    RAISERROR(N'回滚中止：预期删除的台账行仍有残留，未继续回退码表与平台下拉，请人工核对后处理', 16, 1);
    RETURN;
END;

-- 批次 3：码表项回退（只删本次实际插入的 UserCodeId；既有 4 项与幂等跳过项都不动）
DELETE FROM dbo.UserCode
WHERE  EXISTS (SELECT 1 FROM @InsertedUserCodeIds u
               WHERE  RTRIM(u.UserCodeId) = RTRIM(dbo.UserCode.UserCodeId));
SELECT @@ROWCOUNT AS DeletedUserCodeRows;

-- 批次 4：复核码表（URC1000003T0 下应回到既有 4 项）
SELECT u.UserCodeId, u.UserCodeName, u.Protected, u.CreateDate
FROM   dbo.UserCode u WITH (NOLOCK)
WHERE  u.ParentUserCodeId = 'URC1000003T0'
ORDER BY u.UserCodeName;

-- 批次 5：平台下拉回退（把 'PLC' 从下拉里去掉，恢复到发布前旧定义，逐字一致）
EXEC (N'
ALTER PROCEDURE [dbo].[THPlatform_ViewList]
    @QueryParameter NVARCHAR(100) = ''''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    BEGIN TRY
        SELECT v.Platform
        FROM (VALUES (N''1weilian'')
                   , (N''quectel'')) v(Platform);

        RETURN 0;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.SqlProcedureIssueLog
              (ProcName, IssueType, StepCode, Message, ErrNumber, ErrLine, ErrMessage, OrBitUserId)
        VALUES (N''THPlatform_ViewList'', N''SQL_EXCEPTION'', N''CATCH'', N''数据来源平台值列表异常'',
                ERROR_NUMBER(), ERROR_LINE(), ERROR_MESSAGE(), NULL);

        RETURN -1;
    END CATCH
END
');

-- 批次 6：复核下拉已回到两项（并检查返回码）
DECLARE @Rc INT = 0;
EXEC @Rc = dbo.THPlatform_ViewList @QueryParameter = N'';
IF @Rc <> 0
    RAISERROR(N'平台下拉恢复后自检失败：dbo.THPlatform_ViewList 返回 %d，请查 dbo.SqlProcedureIssueLog', 16, 1, @Rc);

-- ⚠ 本批不删 dbo.TemperatureDeviceData / dbo.TemperatureDeviceDataWarn：
--   本批只发布台账侧三件套，没有发布取数过程 dbo.APIBP_PLCEnvPull，
--   明细与告警表里这 5 台的数据不是本批写入的，按设备关联删会超出本批范围。
--   若后续发布过取数过程并已写入这 5 台的历史，需另出回滚脚本按写入批次范围处理。
GO
