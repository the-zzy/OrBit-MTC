-- =============================================
-- 锡膏流转明细查询（剩余锡膏明细 · 逐条码）
-- Author:		OrBit
-- Create date: <2026.12.14>
-- Description:	剩余锡膏明细报表取数过程
--                列：辅料条码 / 产品名称 / 入冰箱时间 / 出冰箱时间 / 搅拌时间 / 搅拌转速
--                    / 线体 / 产线领用时间 / 产线领取人 / 二次入冰箱时间 / 48小时后无领用
-- 口径：
--   · 主表 = AccessoryOutRefrigerator（IsCancel = 0），每一行代表该瓶当前这一轮「出冰箱回温」
--   · 线体、产线领用时间、产线领取人 = 该条码最近一条领用记录（AccessoryGetUse）
--   · 搅拌时间、搅拌转速 = 该条码最近一条搅拌记录（AccessoryStir.MixSpeed）
--   · 入冰箱时间 = 该条码最早一条有效入冰箱记录（AccessoryInRefrigerator）
--   · 二次入冰箱时间 = 该条码第 2 条有效入冰箱记录；只有 1 条时留空
--   · 48小时后无领用 = 出冰箱后超 2880 分钟且 IsUsed = 0（与 AccessoryTimeOutSendMsgToOADoMethod 同口径）
-- =============================================
-- 注意：本过程已随 2026-12-14 首版发布到正式库，本次用 ALTER 修正
--       （Rev2：去掉连 CTE 处的 WITH (NOLOCK) —— SQL Server 不允许对 CTE/派生表加表提示，
--         运行期会报 156，客户端表现为结果区 0 行）
ALTER PROCEDURE [dbo].[SolderPasteDetailQueryDoMethod]
    @I_Sender NVARCHAR(200) = '' , --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKid CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = '' ,		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @AccessoryBarcodeScan NVARCHAR(100) = '' ,
    @ProductName NVARCHAR(100) = '' ,
    @WorkcenterName NVARCHAR(100) = '' ,
    @DateFrom NVARCHAR(50) = '' ,
    @DateTo NVARCHAR(50) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    -- 读写数据库分开提示（沿用 AccessariesMaterialDetailDoMethod 的写法）
    -- 白名单：1002873 / 1003076 为库内原有；1003439 为本报表验收人
    IF CAST(SERVERPROPERTY('MachineName') AS VARCHAR) <> (
                                                           SELECT TOP 1
                                                                    ParameterValue
                                                                    FROM     SysParameter
                                                                    WHERE    ParameterName = '[Report Server]'
                                                         ) AND @I_OrBitUserName NOT IN ( '1002873','1003076','1003439')
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:当前为生产服务器，查询报表请转到报表服务器.';
            RETURN -1;
        END;

    -- 日期入参：客户端可能传 '' / '2026-12-01' / '2026/12/01' / '2026年12月01日'，这里统一转一次
    DECLARE @FromRaw NVARCHAR(50) = LTRIM(RTRIM(ISNULL(@DateFrom, '')));
    DECLARE @ToRaw   NVARCHAR(50) = LTRIM(RTRIM(ISNULL(@DateTo, '')));

    -- 中文日期先转成 '2026-12-01' 形式
    SET @FromRaw = REPLACE(REPLACE(REPLACE(@FromRaw, N'年', N'-'), N'月', N'-'), N'日', N'');
    SET @ToRaw   = REPLACE(REPLACE(REPLACE(@ToRaw,   N'年', N'-'), N'月', N'-'), N'日', N'');

    DECLARE @FromDate DATETIME = TRY_CONVERT(DATETIME, @FromRaw, 120);
    IF @FromDate IS NULL AND @FromRaw <> ''
        SET @FromDate = TRY_CONVERT(DATETIME, @FromRaw, 111);
    IF @FromDate IS NULL AND @FromRaw <> ''
        SET @FromDate = TRY_CONVERT(DATETIME, @FromRaw, 126);
    -- 兜底：把数字挑出来按 20261201 形式解析（客户端可能传 '2026年12月01日' 之类）
    IF @FromDate IS NULL AND LEN(@FromRaw) >= 8
    BEGIN
        DECLARE @Digits NVARCHAR(50) = @FromRaw;
        WHILE PATINDEX('%[^0-9]%', @Digits) > 0
            SET @Digits = STUFF(@Digits, PATINDEX('%[^0-9]%', @Digits), 1, N'');
        IF LEN(@Digits) = 8
            SET @FromDate = TRY_CONVERT(DATETIME, @Digits, 112);
    END;

    DECLARE @ToDate DATETIME = TRY_CONVERT(DATETIME, @ToRaw, 120);
    IF @ToDate IS NULL AND @ToRaw <> ''
        SET @ToDate = TRY_CONVERT(DATETIME, @ToRaw, 111);
    IF @ToDate IS NULL AND @ToRaw <> ''
        SET @ToDate = TRY_CONVERT(DATETIME, @ToRaw, 126);
    IF @ToDate IS NULL AND LEN(@ToRaw) >= 8
    BEGIN
        DECLARE @Digits2 NVARCHAR(50) = @ToRaw;
        WHILE PATINDEX('%[^0-9]%', @Digits2) > 0
            SET @Digits2 = STUFF(@Digits2, PATINDEX('%[^0-9]%', @Digits2), 1, N'');
        IF LEN(@Digits2) = 8
            SET @ToDate = TRY_CONVERT(DATETIME, @Digits2, 112);
    END;

    -- 都没传日期时兜最近 30 天：生产库全表 40 万行，不能让操作员一打开就拉全量
    IF @FromDate IS NULL AND @ToDate IS NULL
    BEGIN
        SET @FromDate = DATEADD(DAY, -30, GETDATE());
        SET @ToDate   = GETDATE();
    END;

    ;WITH OUT1 AS (        -- 出冰箱（当前这一轮）；日期条件下推进去，避免生产库全表开窗
        SELECT o.AccessoryBarcodeScan, o.ProductId, o.CreateDate AS OutTime, o.IsUsed
        FROM   dbo.AccessoryOutRefrigerator o WITH (NOLOCK)
        WHERE  o.IsCancel = 0
          AND  (@FromDate IS NULL OR o.CreateDate >= @FromDate)
          AND  (@ToDate IS NULL OR o.CreateDate < DATEADD(DAY, 1, @ToDate))
    ),
    IN1 AS (               -- 入冰箱：按条码排序，取第 1 条与第 2 条；只算 OUT1 里出现的条码
        SELECT i.AccessoryBarcodeScan, i.CreateDate AS InTime,
               ROW_NUMBER() OVER (PARTITION BY i.AccessoryBarcodeScan ORDER BY i.CreateDate, i.AccessoryInRefrigeratorId) AS RN
        FROM   dbo.AccessoryInRefrigerator i WITH (NOLOCK)
        WHERE  i.IsCancel = 0
          AND  EXISTS (SELECT 1 FROM OUT1 o1 WHERE o1.AccessoryBarcodeScan = i.AccessoryBarcodeScan)
    ),
    STIR1 AS (             -- 搅拌：取最近一条；只算 OUT1 里出现的条码
        SELECT s.AccessoryBarcodeScan, s.CreateDate AS StirTime, s.MixSpeed,
               ROW_NUMBER() OVER (PARTITION BY s.AccessoryBarcodeScan ORDER BY s.CreateDate DESC, s.AccessoryStirId DESC) AS RN
        FROM   dbo.AccessoryStir s WITH (NOLOCK)
        WHERE  s.IsCancel = 0
          AND  EXISTS (SELECT 1 FROM OUT1 o1 WHERE o1.AccessoryBarcodeScan = s.AccessoryBarcodeScan)
    ),
    GU1 AS (               -- 领用：取最近一条；只算 OUT1 里出现的条码
        SELECT g.AccessoryBarcodeScan, g.WorkcenterId, g.CreateDate AS GetUseTime, g.ScanOperator,
               ROW_NUMBER() OVER (PARTITION BY g.AccessoryBarcodeScan ORDER BY g.CreateDate DESC, g.AccessoryGetUseId DESC) AS RN
        FROM   dbo.AccessoryGetUse g WITH (NOLOCK)
        WHERE  g.IsCancel = 0
          AND  EXISTS (SELECT 1 FROM OUT1 o1 WHERE o1.AccessoryBarcodeScan = g.AccessoryBarcodeScan)
    )
    SELECT UPPER(o.AccessoryBarcodeScan)                                        AS 辅料条码,
           ISNULL(p.prdname, '')                                                AS 产品名称,
           i1.InTime                                                           AS 入冰箱时间,
           o.OutTime                                                           AS 出冰箱时间,
           st.StirTime                                                         AS 搅拌时间,
           ISNULL(st.MixSpeed, 0)                                               AS 搅拌转速,
           ISNULL(w.WorkcenterName, '')                                         AS 线体,
           gu.GetUseTime                                                       AS 产线领用时间,
           ISNULL(pi.PersonName, gu.ScanOperator)                               AS 产线领取人,
           i2.InTime                                                           AS 二次入冰箱时间,
           CASE WHEN DATEDIFF(MINUTE, o.OutTime, GETDATE()) > 2880 AND o.IsUsed = 0
                THEN N'是' ELSE N'' END                                         AS [48小时后无领用]
    FROM   OUT1 o
    LEFT JOIN dbo.Product p WITH (NOLOCK) ON p.ProductId = o.ProductId
    LEFT JOIN IN1 i1 ON i1.AccessoryBarcodeScan = o.AccessoryBarcodeScan AND i1.RN = 1
    LEFT JOIN IN1 i2 ON i2.AccessoryBarcodeScan = o.AccessoryBarcodeScan AND i2.RN = 2
    LEFT JOIN STIR1 st ON st.AccessoryBarcodeScan = o.AccessoryBarcodeScan AND st.RN = 1
    LEFT JOIN GU1 gu ON gu.AccessoryBarcodeScan = o.AccessoryBarcodeScan AND gu.RN = 1
    LEFT JOIN dbo.Workcenter w WITH (NOLOCK) ON w.WorkcenterId = gu.WorkcenterId
    LEFT JOIN dbo.PersonInfo pi WITH (NOLOCK) ON pi.PersonNumber = gu.ScanOperator
    WHERE  (ISNULL(@AccessoryBarcodeScan, '') = '' OR o.AccessoryBarcodeScan = @AccessoryBarcodeScan)
      AND  (ISNULL(@ProductName, '') = '' OR p.prdname LIKE '%' + @ProductName + '%')
      AND  (ISNULL(@WorkcenterName, '') = '' OR w.WorkcenterName = @WorkcenterName)
      AND  (@FromDate IS NULL OR o.OutTime >= @FromDate)
      AND  (@ToDate IS NULL OR o.OutTime < DATEADD(DAY, 1, @ToDate))
    ORDER BY o.OutTime DESC;

    RETURN 0;
END;
