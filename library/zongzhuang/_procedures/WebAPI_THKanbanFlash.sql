-- =====================================================================
-- 总装 3D 温湿度看板：当天曲线抽样的 1..24 数字来源改为常量（去掉 sys.all_objects 重扫）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 背景：发布「合并远程取最新」后实跑仍是 2.5～3.5 秒。计划缓存逐语句统计（2026-12-14）：
--   INSERT INTO @Today 平均 2346 ms、每次约 315 万次逻辑读，占整段约 85%；
--   其余语句：远程月明细 258 ms、本地月明细 109 ms、按日聚合 46 ms、拼串 26 ms、二层最新 10 ms。
--   原因是抽样里的 SELECT TOP 24 … FROM sys.all_objects 被按行反复重扫。
--
-- 改动：把 1..24 的来源换成 24 行常量 VALUES，其余逻辑一字不动。
--   实测（同一份数据 7888 行）：两种写法各 408 行、双向差集 0；净耗时 2.8～3.1 秒 → 0.01～0.4 秒。
-- 回滚：tasks/zongzhuang-mes-prod/dev/th-kanban-remote-latest/rollback/02-WebAPI_THKanbanFlash.today-curve.rollback.sql
-- =====================================================================
-- =====================================================================
-- 总装 3D 温湿度看板：二层「最新一条」由 13 次跨实例请求合并成 1 次远端过程调用
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 背景：原来每间二层房间各发一次跨实例 seek（13 次链接服务器请求）。实测（2026-12-14）：
--   13 次远程 seek 一条语句 26 ms（热连接）/ 357 ms（冷连接）；同样的 13 次 seek
--   在基板本地执行不到 1 ms。看板 10 分钟一刷 ⇒ 每次刷新都是冷连接。
--
-- 改动（只动「最新一条」这一段）：
--   1) 新增 2.1 段：一次 OPENQUERY 调基板侧 dbo.WebAPI_THDeviceLatest 取回二层全部最新一条
--   2) L 的 OUTER APPLY 里 JB 分支改成读 @JbLatest，不再逐间房发远程请求
--   3) 远端过程不可用时退回原来的逐间房跨实例取数（不空白）
--   其余（房间台账、月明细、曲线、前端骨架、分块输出）一行不动。
--
-- ⚠️ 依赖基板正式库 dbo.WebAPI_THDeviceLatest：必须先发布基板侧，再发布本过程；
--    回滚顺序相反（先回滚本过程，再删基板侧过程）。
-- 回滚：tasks/zongzhuang-mes-prod/dev/th-kanban-remote-latest/rollback/01-WebAPI_THKanbanFlash.remote-latest.rollback.sql
-- =====================================================================
-- =====================================================================
-- 总装 3D 温湿度看板：fit-v3（与基板同一份实现，取数源保持总装原样）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 口径：基板 fit-v3 已于 2026-12-14 09:24 发布（编号 bfc63d914e9241cca097b06c1f96bfdf）。
--   两边「静态骨架 LZ 压缩 + 运行期还原」那一段改前逐字相同（各 22760 字符），
--   本次把该段**整段替换**为 fit-v3 版本（新版压缩模板 + 新解码器 + 新尾行），
--   取数源（总装本库 + 跨实例读基板二层）、参数、状态逻辑、分块输出**一行不动**。
--   不能直接拿基板 deploy.sql 覆盖总装 —— 那会把取数源也换掉。
--
-- 改动：同基板 fit-v3 —— 自适应看板配置 + 新版压缩模板，维持普通与分块输出和空位隐藏。
-- 回滚：rollback.sql（= 发布前总装现网原文改 ALTER）
-- =====================================================================
-- =====================================================================
-- 总装 3D 温湿度看板：缩放 fit-v2（与基板同一份实现，取数源保持总装原样）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 口径：基板 fit-v2 已于 2026-12-14 09:07 发布（编号 4490ce96d23d4a978bdfd49776d99b2d）。
--   本次把**看板 JS 尾部 + BEGIN TRY/CATCH** 同步到总装，取数源（总装本库 + 跨实例读
--   基板二层）**一行不动** —— 不能直接拿基板 deploy.sql 覆盖总装。
--
-- 改动：
--   1) 看板 JS 尾部换成 fit-v2：图表初始化后按自身标记绑定，按文档可视区等比居中、
--      预留与左侧相同的右边距；未绑定空位隐藏功能保留。
--   2) 过程加 BEGIN TRY / END CATCH，异常报错并 RETURN -1。
-- 其余逻辑、参数、分块返回格式、跨库取数一律不动。
-- 回滚：rollback.sql（= 发布前总装现网原文改 ALTER）
-- =====================================================================
-- =====================================================================
-- 3D 温湿度看板 · WebAPI_THKanbanFlash：左翼格数独立可配（__LC__），-1 楼 2 左 + 4 右
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 背景：看板骨架里左右翼格数写死为 floor(n/2) / n-floor(n/2)，做不出「2 左 + 4 右」。
--   本次把左翼格数改成独立数据位 __LC__（0 = 回退 floor(n/2)，其余楼层行为不变），
--   只把 -1 楼设成 2 左 + 4 右（n=6），消掉左翼那格空房间。
--
-- 改动：
--   1) 前端骨架（LZ 压缩段）：加 LEFT_COUNTS=__LC__，room() 与楼层循环按它算左右翼
--   2) K/D 增加 __LC__ 数据位，取值 [0,2,0,0,0,0,0,0]
--   3) bid 换算改成按 lc：pos<=lc ? n-pos+1 : pos-lc
--   4) -1 楼 design n 与挂点上限 7 → 6
--   5) @Slot -1 楼 7 行 → 6 行（bid5/6 回到左翼 x=346.0/296.9）
--   6) __RC__ / __STAT__ -1 楼 7 → 6，__STAT__ 的 p 换算改成按 lc
--   其余楼层（-2/1/2/3/4/5/7）行为不变。
--
-- 回滚：tasks/zongzhuang-mes-prod/dev/huaixing-quectel-register/rollback/13-WebAPI_THKanbanFlash-leftcount-rollback.sql
-- =====================================================================
-- =====================================================================
-- 3D 温湿度看板 · WebAPI_THKanbanFlash：-1 楼由 5 格扩到 7 格（3 左 + 4 右）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 口径（用户确认）：新设备 E954 房间「TV成品滑道线」放 -1 楼电梯右边，
--   -1 楼右翼要放 4 台（光学模切车间 / 光学原材仓 / 光学印刷车间 + 新增），
--   6 格（3 右）不够 ⇒ 扩到 7 格（3 左 + 4 右）。
--   挂点 bid = pos<=3 ? 7-pos+1 : pos-3 ⇒ pos1/2/3 = 左，pos4/5/6/7 = 右。
--
-- 五处改动：房间台账 design n、挂点上限、@Slot 锚点表（5 行 → 7 行）、
--   __RC__ 设计格数组、__STAT__ 方块场设计格数，-1 楼一律 5 → 7。
-- 其余楼层与前端骨架不动。
--
-- 回滚：tasks/zongzhuang-mes-prod/dev/huaixing-quectel-register/rollback/12-WebAPI_THKanbanFlash-floor-1-7-rollback.sql
-- =====================================================================
-- =====================================================================
-- 需求10 · 04：总装 3D 温湿度看板 3/4/5 楼由 4 格扩到 6 格（3 右 + 3 左）
-- 目标库：总装 MES 正式 OrBitXIZC（zongzhuang-mes-prod / 172.16.8.31）
--
-- 口径（用户确认）：A1/A2/A3 在右、A4/A5/A6 在左；3/4/5 楼每层 6 格。
--   挂点 bid = pos<=3 ? 6-pos+1 : pos-3
--   ⇒ pos 1/2/3 = 左翼（bid 6/5/4），pos 4/5/6 = 右翼（bid 1/2/3）
--
-- 五处改动：
--   1) 房间台账 design n：3/4/5 楼 4 → 6
--   2) 挂点上限 LocationNo BETWEEN 1 AND n：3/4/5 楼 4 → 6
--   3) @Slot 锚点表：3/4/5 楼各 4 行 → 各 6 行（坐标按前端 room() 公式重算）
--   4) __RC__ 设计格数组：3/4/5 楼 4 → 6
--   5) __STAT__ 方块场设计格数：3/4/5 楼 4 → 6
-- 其余楼层（-2/-1/1/2/7）不动；前端骨架（LZ 压缩段）不动。
--
-- 回滚：rollback/04-WebAPI_THKanbanFlash-floor6-rollback.sql（= 现网原文改 ALTER）
-- =====================================================================
CREATE PROCEDURE dbo.WebAPI_THKanbanFlash
    @OrBitUserName NVARCHAR(100) = N'',
    @ResourceName  NVARCHAR(100) = N'',
    @UserParameter NVARCHAR(MAX) = N'',
    @UserData      NVARCHAR(MAX) = N'',
    @OfflineMin    INT = 180,
    @Chunked       BIT = 0
AS
BEGIN
    BEGIN TRY
    SET NOCOUNT ON;
    -- 温湿度实时表按行读会阻塞，看板允许脏读
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    /* ===== 1. 房间台账 =====
       二层只读基板库，其余楼层只读总装库。
       挂点只看 Floor + LocationNo。LocationNo 是从左到右的 1..N，
       空号、越界、同一层同一号的第二台都不挂。改号后下次刷新换格。
       显示名只用 Location。Location 不参与对位。
    */
    DECLARE @RoomMap TABLE (
        seq INT NOT NULL PRIMARY KEY, room NVARCHAR(50) NOT NULL,
        sn CHAR(12) NULL, floor INT NOT NULL, src VARCHAR(8) NOT NULL,
        pos INT NOT NULL, bid INT NOT NULL);
    INSERT INTO @RoomMap (seq, room, sn, floor, src, pos, bid)
    SELECT ROW_NUMBER() OVER (ORDER BY v.floor, v.pos, v.sn),
           v.room, v.sn, v.floor, v.src, v.pos,
           CASE WHEN v.pos > v.n THEN v.n + 1
                WHEN v.pos <= v.lc THEN v.n - v.pos + 1 ELSE v.pos - v.lc END
    FROM (
        SELECT q.room, q.sn, q.floor, q.src, q.pos, q.n, q.lc,
               ROW_NUMBER() OVER (PARTITION BY q.floor, q.pos ORDER BY q.sn) AS keep
        FROM (
            SELECT LEFT(LTRIM(RTRIM(ISNULL(u.loc, N''))), 50) AS room,
                   u.sn, u.floor, u.src, u.pos,
                   CASE u.floor
                        WHEN -2 THEN 2 WHEN -1 THEN 6 WHEN 1 THEN 3 WHEN 2 THEN 12
                        WHEN 3 THEN 6 WHEN 4 THEN 6 WHEN 5 THEN 6 WHEN 7 THEN 2
                   END AS n,
                   CASE u.floor WHEN -2 THEN 1 WHEN -1 THEN 2 WHEN 1 THEN 1 WHEN 2 THEN 6 WHEN 3 THEN 3 WHEN 4 THEN 3 WHEN 5 THEN 3 WHEN 7 THEN 1 END AS lc
            FROM (
                /* 二层 —— 基板正式库（跨实例，四段式） */
                SELECT d.SN AS sn, d.Location AS loc,
                       d.Floor AS floor, 'JB' AS src, d.LocationNo AS pos
                FROM [172.16.9.111].OrBitXIZC.dbo.TemperatureDevice d
                WHERE d.IsActivity = 1 AND d.IsCancel = 0
                  AND d.SN IS NOT NULL AND LEN(LTRIM(RTRIM(d.SN))) > 0
                  AND d.Floor = 2 AND d.LocationNo BETWEEN 1 AND 13
        UNION ALL
        /* 除二层外的设计楼层 —— 本库 */
        SELECT d.SN, d.Location, d.Floor, 'TV', d.LocationNo
        FROM dbo.TemperatureDevice d
        WHERE d.IsActivity = 1 AND d.IsCancel = 0
          AND d.SN IS NOT NULL AND LEN(LTRIM(RTRIM(d.SN))) > 0
          AND d.Floor IN (-2, -1, 1, 3, 4, 5, 7)
          AND d.LocationNo BETWEEN 1 AND CASE d.Floor
                WHEN -2 THEN 2 WHEN -1 THEN 6 WHEN 1 THEN 3
                WHEN 3 THEN 6 WHEN 4 THEN 6 WHEN 5 THEN 6 WHEN 7 THEN 2 END
            ) u
        ) q
        WHERE q.n IS NOT NULL AND q.pos BETWEEN 1 AND q.n + CASE WHEN q.floor = 2 THEN 1 ELSE 0 END
    ) v
    WHERE v.keep = 1;
    /* ===== 2. 每间房最新一条 + 分档 =====
       OUTER APPLY + TOP 1 走 IX_DeviceRealTimeData_SN_Date 索引 seek。
       标准值形如 '18~28℃' / '40~70%'；库里存在 '/' 脏值，
       必须先判分隔符位置，否则 LEFT(x,-1) 报 Msg 537。
    */
    DECLARE @Rows TABLE (
        seq INT PRIMARY KEY, room NVARCHAR(50),
        T DECIMAL(6,1) NULL, H DECIMAL(6,1) NULL,
        T_hi DECIMAL(6,1) NULL, T_lo DECIMAL(6,1) NULL,
        H_hi DECIMAL(6,1) NULL, H_lo DECIMAL(6,1) NULL,
        st VARCHAR(10), RecordDate DATETIME NULL);
    /* ===== 2.1 二层最新一条：一次远端过程调用（2026-12-14 加）=====
       一次调基板侧 dbo.WebAPI_THDeviceLatest 取回二层全部最新一条，替代原来逐间房的跨实例请求。
       远端过程只出一个结果集、零命中也返回列，SN 列表拼进 OPENQUERY 字符串（无单引号）。
       OPENQUERY 的参数不能拼变量，所以整条 SELECT 先拼成 @JbSql 再用 sp_executesql 执行；
       远端调用失败时退回原来的逐间房跨实例取数，看板不会因此空白。 */
    DECLARE @JbLatest TABLE (
        SN VARCHAR(50) NOT NULL,
        temperature VARCHAR(20) NULL, humidity VARCHAR(20) NULL,
        StdTemperature VARCHAR(20) NULL, StdHumidity VARCHAR(20) NULL,
        RecordDate DATETIME NULL);
    DECLARE @JbSNs NVARCHAR(MAX) = N'';
    SELECT @JbSNs = STUFF((SELECT N',' + LTRIM(RTRIM(m.sn))
                           FROM @RoomMap m
                           WHERE m.src = 'JB' AND m.sn IS NOT NULL
                           FOR XML PATH(''), TYPE).value('.', 'NVARCHAR(MAX)'), 1, 1, N'');
    DECLARE @JbSql NVARCHAR(MAX) = N'';
    IF @JbSNs <> N''
    BEGIN
        /* OPENQUERY 第二个参数只能是字符串字面量，不能拼变量 ⇒ 整条 SELECT 先拼成 @JbSql 再执行 */
        SET @JbSql = N'SELECT SN, temperature, humidity, StdTemperature, StdHumidity, RecordDate
                       FROM OPENQUERY([172.16.9.111], N''EXEC OrBitXIZC.dbo.WebAPI_THDeviceLatest @SNs=N''''' + @JbSNs + N''''''');';
        BEGIN TRY
            INSERT INTO @JbLatest (SN, temperature, humidity, StdTemperature, StdHumidity, RecordDate)
            EXEC sys.sp_executesql @JbSql;
        END TRY
        BEGIN CATCH
            /* 远端过程不可用（没发布 / 没权限 / 连接失败）⇒ 退回逐间房跨实例取数，看板照常出图 */
            INSERT INTO @JbLatest (SN, temperature, humidity, StdTemperature, StdHumidity, RecordDate)
            SELECT m.sn, d2.temperature, d2.humidity, d2.StdTemperature, d2.StdHumidity, d2.RecordDate
            FROM @RoomMap m
            OUTER APPLY (
                SELECT TOP 1 x.temperature, x.humidity, x.StdTemperature, x.StdHumidity, x.RecordDate
                FROM [172.16.9.111].OrBitXIZC.dbo.TemperatureDeviceData x
                WHERE x.SN = m.sn
                ORDER BY x.RecordDate DESC
            ) d2
            WHERE m.src = 'JB' AND m.sn IS NOT NULL;
        END CATCH
    END
    ;WITH L AS (
        /* 标准值形如 '18-28℃' / '40-70%'（全库 30.9 万行全是连字符），
           也可能出现 '18~28℃' 或 '/' 脏值。
           sep = 分隔符位置：先找 '~'，没有再用 '-'；两者都无则为 0 → 上下限留 NULL。
           LEFT(x, -1) 会报 Msg 537，所以必须在 sep>1 / sep>0 时才截取。 */
        SELECT m.seq, m.room,
               TRY_CONVERT(DECIMAL(6,1), NULLIF(LTRIM(RTRIM(d.temperature)), N'')) AS T,
               TRY_CONVERT(DECIMAL(6,1), NULLIF(LTRIM(RTRIM(d.humidity)), N''))    AS H,
               CASE WHEN tsep > 1 THEN
                   TRY_CONVERT(DECIMAL(6,1), LEFT(LTRIM(RTRIM(d.StdTemperature)), tsep - 1))
               END AS T_lo,
               CASE WHEN tsep > 0 THEN
                   TRY_CONVERT(DECIMAL(6,1), REPLACE(SUBSTRING(d.StdTemperature, tsep + 1, 20), N'℃', N''))
               END AS T_hi,
               CASE WHEN hsep > 1 THEN
                   TRY_CONVERT(DECIMAL(6,1), LEFT(LTRIM(RTRIM(d.StdHumidity)), hsep - 1))
               END AS H_lo,
               CASE WHEN hsep > 0 THEN
                   TRY_CONVERT(DECIMAL(6,1), REPLACE(SUBSTRING(d.StdHumidity, hsep + 1, 20), N'%', N''))
               END AS H_hi,
               d.RecordDate
        FROM @RoomMap m
        OUTER APPLY (
            /* 按来源库分别取最新一条：m.src='JB' → 2.1 段一次调回的基板最新一条；'TV' → 本库。 */
            SELECT TOP 1 x.temperature, x.humidity, x.StdTemperature, x.StdHumidity, x.RecordDate
            FROM (
                SELECT j.temperature, j.humidity, j.StdTemperature, j.StdHumidity, j.RecordDate
                FROM @JbLatest j
                WHERE m.src = 'JB' AND j.SN = m.sn
                UNION ALL
                SELECT d3.temperature, d3.humidity, d3.StdTemperature, d3.StdHumidity, d3.RecordDate
                FROM dbo.TemperatureDeviceData d3
                WHERE m.src = 'TV' AND d3.SN = m.sn
            ) x
            ORDER BY x.RecordDate DESC
        ) d
        CROSS APPLY (SELECT
            CASE WHEN CHARINDEX(N'~', ISNULL(d.StdTemperature, N'')) > 0
                 THEN CHARINDEX(N'~', d.StdTemperature)
                 ELSE CHARINDEX(N'-', ISNULL(d.StdTemperature, N'')) END AS tsep,
            CASE WHEN CHARINDEX(N'~', ISNULL(d.StdHumidity, N'')) > 0
                 THEN CHARINDEX(N'~', d.StdHumidity)
                 ELSE CHARINDEX(N'-', ISNULL(d.StdHumidity, N'')) END AS hsep
        ) sp
    )
    INSERT INTO @Rows (seq, room, T, H, T_lo, T_hi, H_lo, H_hi, RecordDate, st)
    SELECT seq, room, T, H, T_lo, T_hi, H_lo, H_hi, RecordDate,
           CASE
               WHEN RecordDate IS NULL
                 OR CONVERT(date, RecordDate) < CONVERT(date, GETDATE())
                 OR T IS NULL THEN 'noday'
               WHEN T IN (-999, -99) OR H IN (-999, -99) THEN 'warn'
               WHEN (T_hi IS NOT NULL AND T > T_hi)
                 OR (T_lo IS NOT NULL AND T < T_lo) THEN 'warn'
               WHEN (H_hi IS NOT NULL AND H > H_hi)
                 OR (H_lo IS NOT NULL AND H < H_lo) THEN 'warn'
               ELSE 'check'
           END
    FROM L;
    /* ===== 3. __C1__ 右表 =====
       每行 16 个元素：
       [房间名, 54, 徽标底, 徽标字色, 状态, 温度, 温度结论, 结论色, 温度标准,
        湿度, 湿度结论, 结论色, 湿度标准, 方块填色, 方块描边, 标签色]
       掉线三项都是 --。超出本行上下限记为预警，范围内记为合格。温度、湿度同一套规则。
    */
    DECLARE @C1 NVARCHAR(MAX);
    SELECT @C1 = N'[' + STUFF((
        SELECT N',["' + r.room
             + CASE
                   WHEN r.st = 'noday' THEN N'",54,"rgba(234,88,12,0.18)","#fb923c","掉线"'
                   WHEN r.st = 'warn'  THEN N'",54,"rgba(245,158,11,0.18)","#fbbf24","预警"'
                   ELSE N'",54,n[9],n[2],"合格"'
               END
             + N',"' + CASE WHEN r.st = 'noday' OR r.T IS NULL THEN N'--' ELSE CONVERT(NVARCHAR(20), r.T) END + N'"'
             + f.t_tail
             + N',"' + CASE WHEN r.st = 'noday' OR r.H IS NULL THEN N'--' ELSE CONVERT(NVARCHAR(20), r.H) END + N'"'
             + f.h_tail
             + CASE r.st
                   WHEN 'noday' THEN N',"#ea580c","#fdba74","#fb923c"]'
                   WHEN 'warn'  THEN N',"#8a5a14","#f0a03c","#fbbf24"]'
                   ELSE N',n[12],n[13],n[2]]'
               END
        FROM @Rows r
        CROSS APPLY (
            SELECT
                CASE WHEN r.T_lo = FLOOR(r.T_lo) THEN CONVERT(NVARCHAR(10), CONVERT(INT, r.T_lo))
                     ELSE CONVERT(NVARCHAR(20), CAST(r.T_lo AS DECIMAL(6,1))) END AS tlo,
                CASE WHEN r.T_hi = FLOOR(r.T_hi) THEN CONVERT(NVARCHAR(10), CONVERT(INT, r.T_hi))
                     ELSE CONVERT(NVARCHAR(20), CAST(r.T_hi AS DECIMAL(6,1))) END AS thi,
                CASE WHEN r.H_lo = FLOOR(r.H_lo) THEN CONVERT(NVARCHAR(10), CONVERT(INT, r.H_lo))
                     ELSE CONVERT(NVARCHAR(20), CAST(r.H_lo AS DECIMAL(6,1))) END AS hlo,
                CASE WHEN r.H_hi = FLOOR(r.H_hi) THEN CONVERT(NVARCHAR(10), CONVERT(INT, r.H_hi))
                     ELSE CONVERT(NVARCHAR(20), CAST(r.H_hi AS DECIMAL(6,1))) END AS hhi
        ) g
        CROSS APPLY (
            SELECT
                CASE
                    WHEN r.st = 'noday' THEN N',"--","#94a3b8","--"'
                    WHEN r.T IN (-999, -99)
                      OR (r.T_hi IS NOT NULL AND r.T > r.T_hi)
                      OR (r.T_lo IS NOT NULL AND r.T < r.T_lo)
                        THEN N',"预警","#fbbf24","预警 ' + ISNULL(g.tlo, N'') + N'~' + ISNULL(g.thi, N'') + N'℃"'
                    WHEN r.T_lo IS NULL OR r.T_hi IS NULL
                        THEN N',"未管控","#94a3b8","标准 未管控"'
                    ELSE N',"范围内","#4ade80","合格 ' + g.tlo + N'~' + g.thi + N'℃"'
                END AS t_tail,
                CASE
                    WHEN r.st = 'noday' THEN N',"--","#94a3b8","--"'
                    WHEN r.H IN (-999, -99)
                      OR (r.H_hi IS NOT NULL AND r.H > r.H_hi)
                      OR (r.H_lo IS NOT NULL AND r.H < r.H_lo)
                        THEN N',"预警","#fbbf24","预警 ' + ISNULL(g.hlo, N'') + N'~' + ISNULL(g.hhi, N'') + N'%"'
                    WHEN r.H_lo IS NULL OR r.H_hi IS NULL
                        THEN N',"未管控","#94a3b8","标准 未管控"'
                    ELSE N',"范围内","#4ade80","合格 ' + g.hlo + N'~' + g.hhi + N'%"'
                END AS h_tail
        ) f
        ORDER BY r.seq
        FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 1, N'') + N']';
    /* ===== 3b. __RO__ 右表小 V 图气泡标签坐标：按台账逐房间生成 =====
       原件 o=[[x,y,"房间名 温度",状态色], ...] 是 12 组**设计稿实测值**，不是等距公式：
         右翼 6 组 x 递增 237.1→291.3，左翼 6 组 x 从 162.9 递减到 108.7，
         y 两翼共用 6 周期 [135.3, 153.7, 112.1, 130.5, 88.8, 107.2]。
       ⇒ 逐值照抄（见下方 ROX 表），⛔ 不许按「等距 + 周期 3」推（那就是错位的来源）。
       ⚠️ 只影响右表小 V 图的标签位置，与 3D 楼宇锚点（__SC__）无关。
    */
    DECLARE @RO NVARCHAR(MAX);
    /* 原件 12 组坐标（逐值照抄，⛔ 不要用等距公式推）：
       右翼 6 组 x 递增 237.1 → 291.3；左翼 6 组 x 从 162.9 递减到 108.7；
       y 两翼共用 6 周期：[135.3, 153.7, 112.1, 130.5, 88.8, 107.2]。
       2026-11-03 早先用 `237.1 + 10.85*(seq-1)` + y 周期 3 推，右翼后半段跑到 356.5、
       y 也对不上格子 ⇒ 右上小 V 图标签整片错位（master「显示标签怎么都错位了」）。
       房间数 >12 时（总装五层追加）继续往左延伸：x = 108.7 - 10.85*(seq-12)，y 沿用 6 周期。
    */
    ;WITH ROX AS (
        SELECT v.s, v.vx
        FROM (VALUES
            ( 1, 237.1), ( 2, 248.0), ( 3, 258.8), ( 4, 269.6), ( 5, 280.5), ( 6, 291.3),
            ( 7, 162.9), ( 8, 152.0), ( 9, 141.2), (10, 130.4), (11, 119.5), (12, 108.7)
        ) v(s, vx)
    )
    SELECT @RO = N'[' + STUFF((
        SELECT N',[' + CONVERT(NVARCHAR(12), CAST(ISNULL(x.vx, 108.7 - 10.85 * (r.seq - 12)) AS DECIMAL(6,1)))
             + N',' + CONVERT(NVARCHAR(12), CAST(
                        CASE (r.seq - 1) % 6
                            WHEN 0 THEN 135.3 WHEN 1 THEN 153.7 WHEN 2 THEN 112.1
                            WHEN 3 THEN 130.5 WHEN 4 THEN 88.8 ELSE 107.2 END AS DECIMAL(6,1)))
             + N',"' + REPLACE(r.room, N'"', N'''')
             + CASE WHEN r.st = 'noday' OR r.T IS NULL THEN N''
                    ELSE N' ' + CONVERT(NVARCHAR(12), CAST(r.T AS DECIMAL(6,1))) END
             + N'",'
             + CASE r.st WHEN 'noday' THEN N'"#fb923c"' WHEN 'warn' THEN N'n[37]' ELSE N'n[2]' END
             + N']'
        FROM @Rows r
        LEFT JOIN ROX x ON x.s = r.seq
        ORDER BY r.seq
        FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 1, N'') + N']';
    /* ===== 3c. __AI__ 初始选中房间索引 =====
       原件 a=4（选中第 5 间 SMT3）。房间数变少后必须收敛，否则 i[a] 越界
       ⇒ A() 里读 i[t].tt 抛 TypeError ⇒ 整块 C1 白屏。
       规则：取 min(原件值 4, 房间数-1)；无房间时为 0。
    */
    DECLARE @AI NVARCHAR(10);
    SELECT @AI = CONVERT(NVARCHAR(10),
                    CASE WHEN COUNT(*) = 0 THEN 0
                         ELSE CASE WHEN COUNT(*) - 1 < 4 THEN COUNT(*) - 1
                                   ELSE 4 END
                    END)
    FROM @Rows;
    /* ===== 3d. __FT1__ / __FT2__ 右表标题的楼层与初始文字 =====
       原件两处写死「二层」（基板 12 间全在二层）。
       总装 TH4xW 在五层 ⇒ 取台账 Floor 对应的中文楼层。
       __FT1__ 是选中态标题前缀（'五层 '），__FT2__ 是未选中时的初始文字（'五层 TH4xW'）。
    */
    DECLARE @FT1 NVARCHAR(50), @FT2 NVARCHAR(80), @SelFloor INT;
    SELECT TOP 1 @SelFloor = m.floor FROM @RoomMap m WHERE m.seq = CONVERT(INT, @AI) + 1;
    DECLARE @FN NVARCHAR(10) =
        CASE ISNULL(@SelFloor, 2)
            WHEN -2 THEN N'负二' WHEN -1 THEN N'负一'
            WHEN  1 THEN N'一层' WHEN  2 THEN N'二层' WHEN  3 THEN N'三层'
            WHEN  4 THEN N'四层' WHEN  5 THEN N'五层' WHEN  6 THEN N'六层'
            WHEN  7 THEN N'七层' WHEN  8 THEN N'八层'
            ELSE CONVERT(NVARCHAR(10), ISNULL(@SelFloor, 2)) + N'层'
        END;
    SET @FT1 = @FN + N' ';
    SELECT TOP 1 @FT2 = @FN + N' ' + m.room FROM @RoomMap m WHERE m.seq = CONVERT(INT, @AI) + 1;
    SET @FT2 = ISNULL(@FT2, N'二层 SMT3');
    /* ===== 3e. __AF__ 3D 楼宇高亮楼层下标 =====
       ROOM_COUNTS 下标：0=负二 1=负一 2=一层 3=二层 4=三层 5=四层 6=五层 7=七层。
       原件写死 3（恒高亮二层）；按选中房间的 Floor 换算。
       台账里没有的楼层（六层/八层）退回原件值 3（二层）。
    */
    DECLARE @AF NVARCHAR(4) =
        CASE ISNULL(@SelFloor, 2)
            WHEN -2 THEN N'0' WHEN -1 THEN N'1'
            WHEN  1 THEN N'2' WHEN  2 THEN N'3' WHEN  3 THEN N'4'
            WHEN  4 THEN N'5' WHEN  5 THEN N'6' WHEN  7 THEN N'7'
            ELSE N'3'
        END;
    /* ===== 3e-2. __RC__ 方块场每层房间数 =====
       原件写死 [2,5,3,12,4,4,4,2]（对应 负二/负一/一层/二层/三层/四层/五层/七层 每层装饰方块数，
       共 36 块；只有二层那 12 块接真实数据，其余是设计稿里的房间位）。
       不能直接用台账行数替换：基板台账只有二层 12 台设备 ⇒ 直接用台账数会让
       其他 7 层**一个方块都不画**（2026-11-03 13:2x 版就是这么翻的车，master「其他楼层的房间呢」）。
       规则：jb/tv = 台账有房间用台账数；jbprod = max(台账数, 设计数)（3/4/5 楼只有 1 间
       真实房间，但设计图那几层各有 4 个房间位，按台账数只画 1 块会空掉半层）。
       下标：0=负二 1=负一 2=一层 3=二层 4=三层 5=四层 6=五层 7=七层。
    */
    DECLARE @RC NVARCHAR(60);
    ;WITH FL(idx, design) AS (
        SELECT * FROM (VALUES (-2, 2), (-1, 6), (1, 3), (2, 12), (3, 6), (4, 6), (5, 6), (7, 2)) v(idx, design)
    ), C AS (
        SELECT f.idx, f.design,
               (SELECT COUNT(*) FROM @RoomMap m WHERE ISNULL(m.floor, 2) = f.idx) AS n
        FROM FL f
    )
    SELECT @RC = N'[' + STUFF((
        SELECT N',' + CONVERT(NVARCHAR(3), c.design)
        FROM C c
        ORDER BY CASE c.idx WHEN -2 THEN 0 WHEN -1 THEN 1 WHEN 1 THEN 2 WHEN 2 THEN 3
                            WHEN 3 THEN 4 WHEN 4 THEN 5 WHEN 5 THEN 6 ELSE 7 END
        FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 1, N'') + N']';
    /* ===== 3f. __GLOW__ 浅蓝高亮层板的 11 个顶点 =====
       原件模板烘焙在「二层地板」上（实测中心 y=442.9，地板逐层等差 -75.45）。
       选中房在五层 ⇒ 层板要上移 3 层 = -226.35，否则房间绿了、高亮还压在二层。
       ⚠️ 只改坐标数值，多边形的形状（宽 918、两端折角）逐尺寸照抄原件：
          左右两端基点在 points[0] / points[1]，下沿 = 上沿 + 厚 14.1。
       层号 → 下标偏移：(二层 3 → 目标层 idx) × 75.45，向楼层高（y 小）为负。
    */
    DECLARE @GlowShift DECIMAL(8,2) =
        CASE ISNULL(@AF, N'3')
            WHEN N'2' THEN  -75.45 WHEN N'3' THEN     0.00 WHEN N'4' THEN   75.45
            WHEN N'5' THEN  150.90 WHEN N'6' THEN   226.35 WHEN N'7' THEN  301.80
            WHEN N'1' THEN -150.90 WHEN N'0' THEN  -226.35
            ELSE 0.00
        END;
    /* 原件 11 点（x 不变，只动 y）；y 值取自 node 求值 dump 的实测层板 76 号元素。
       ⚠️ e() 是一串交替数值（x,y,x,y…）：11 点 = 22 个字符。x 必须跟在 y 前面重新拼，
          ⛔ 不能只出 y —— 只出 y 会少一半点数，多边形当场画残。 */
    DECLARE @GlowT TABLE (i INT PRIMARY KEY, x DECIMAL(8,1), y DECIMAL(8,1));
    INSERT INTO @GlowT (i, x, y) VALUES
        ( 1,  676.1, 526.6), ( 2, 1039.1, 374.2), ( 3,  997.5, 341.8),
        ( 4,  595.0, 463.3), ( 5,  589.7, 484.5), ( 6,  580.0, 491.4),
        ( 7,  570.3, 484.5), ( 8,  565.1, 463.3), ( 9,  162.5, 341.8),
        (10,  120.9, 374.2), (11,  483.9, 526.6);
    /* y 用 e() 编码：码位 = 19968 + 值*10 */
    DECLARE @GLOW NVARCHAR(MAX) = N'[' + STUFF((
        SELECT N',e("' + NCHAR(19968 + CAST(ROUND(g.x * 10, 0) AS INT))
                    + NCHAR(19968 + CAST(ROUND((g.y + @GlowShift) * 10, 0) AS INT)) + N'")'
        FROM @GlowT g ORDER BY g.i
        FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 1, N'') + N']';
    /* ===== 4. 当天曲线 + 当月按日 =====
       当天：RecordDate 落在今天的点，时间从左到右。超过 24 点就均匀抽 24 个
       （悬停热点只有 24 个）。轴两端用第一条、最后一条的 HH:mm，不再写死 00:00–18:00。
       当月：本月 1 日到今天，有读数的日期一天一个点。mx 是第一天和最后一天，mn 是天数。
       表最多 6 行，从最近一天往回数。r 每串 8 个值：
          [日, 日均温, 最低温, 最高温, 均湿, 最低湿, 最高湿, 状态码]
       状态码 0 合格 / 2 预警。当天最低或最高超出最近一条明细上的温湿度范围记 2。
       明细按来源各查一次：基板侧一组 SN，总装侧一组 SN，都带本月 1 日到明天的日期范围。
       链接服务器那一侧用 REMOTE 把 SN 列表送到远端做一次连接，不再按房间 CROSS APPLY。
       -999/-99 仍先按原值留行，再把这一侧写成 NULL。
    */
    DECLARE @Day0 DATE = CONVERT(date, GETDATE());
    DECLARE @Month0 DATE = DATEADD(day, 1 - DAY(@Day0), @Day0);
    DECLARE @Day1 DATE = DATEADD(day, 1, @Day0);
    DECLARE @Raw TABLE (
        seq INT, RecordDate DATETIME, T DECIMAL(6,1) NULL, H DECIMAL(6,1) NULL);
    INSERT INTO @Raw (seq, RecordDate, T, H)
    SELECT x.seq, x.RecordDate,
           CASE WHEN x.tv IN (-999, -99) THEN NULL ELSE x.tv END,
           CASE WHEN x.hv IN (-999, -99) THEN NULL ELSE x.hv END
    FROM (
        SELECT mm.seq, d.RecordDate,
               TRY_CONVERT(DECIMAL(6,1), NULLIF(LTRIM(RTRIM(d.temperature)), N'')) AS tv,
               TRY_CONVERT(DECIMAL(6,1), NULLIF(LTRIM(RTRIM(d.humidity)), N'')) AS hv
        FROM (SELECT seq, sn FROM @RoomMap WHERE src = 'JB' AND sn IS NOT NULL) mm
        INNER REMOTE JOIN [172.16.9.111].OrBitXIZC.dbo.TemperatureDeviceData d
          ON d.SN = mm.sn
         AND d.RecordDate >= @Month0
         AND d.RecordDate < @Day1
    ) x
    WHERE x.tv IS NOT NULL OR x.hv IS NOT NULL;
    INSERT INTO @Raw (seq, RecordDate, T, H)
    SELECT x.seq, x.RecordDate,
           CASE WHEN x.tv IN (-999, -99) THEN NULL ELSE x.tv END,
           CASE WHEN x.hv IN (-999, -99) THEN NULL ELSE x.hv END
    FROM (
        SELECT mm.seq, d.RecordDate,
               TRY_CONVERT(DECIMAL(6,1), NULLIF(LTRIM(RTRIM(d.temperature)), N'')) AS tv,
               TRY_CONVERT(DECIMAL(6,1), NULLIF(LTRIM(RTRIM(d.humidity)), N'')) AS hv
        FROM (SELECT seq, sn FROM @RoomMap WHERE src = 'TV' AND sn IS NOT NULL) mm
        INNER JOIN dbo.TemperatureDeviceData d
          ON d.SN = mm.sn
         AND d.RecordDate >= @Month0
         AND d.RecordDate < @Day1
    ) x
    WHERE x.tv IS NOT NULL OR x.hv IS NOT NULL;
    DECLARE @Today TABLE (
        seq INT, ord INT, T DECIMAL(6,1) NULL, H DECIMAL(6,1) NULL, RecordDate DATETIME);
    INSERT INTO @Today (seq, ord, T, H, RecordDate)
    SELECT q.seq, ROW_NUMBER() OVER (PARTITION BY q.seq ORDER BY q.RecordDate), q.T, q.H, q.RecordDate
    FROM (
        SELECT z.seq, z.T, z.H, z.RecordDate,
               ROW_NUMBER() OVER (PARTITION BY z.seq, z.RecordDate ORDER BY z.rn) AS dup
        FROM (
            SELECT y.seq, y.T, y.H, y.RecordDate, y.rn, y.cnt
            FROM (
                SELECT seq, T, H, RecordDate,
                       ROW_NUMBER() OVER (PARTITION BY seq ORDER BY RecordDate) AS rn,
                       COUNT(*) OVER (PARTITION BY seq) AS cnt
                FROM @Raw
                WHERE RecordDate >= @Day0 AND T IS NOT NULL
            ) y
            /* 2026-12-14：原来用 SELECT TOP 24 … FROM sys.all_objects 取 1..24，
               优化器按行反复重扫 sys.all_objects（单次调用约 315 万次逻辑读、2.3～3.1 秒）。
               换成 24 行常量 VALUES，结果逐行一致（实测 408 行、双向差集 0），净耗时 0.01～0.4 秒。 */
            JOIN (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12),
                         (13),(14),(15),(16),(17),(18),(19),(20),(21),(22),(23),(24)) n(n)
              ON n.n <= CASE WHEN y.cnt < 24 THEN y.cnt ELSE 24 END
             AND y.rn = 1 + (n.n - 1) * (y.cnt - 1) / CASE WHEN y.cnt < 2 THEN 1 ELSE 23 END
        ) z
    ) q
    WHERE q.dup = 1;
    DECLARE @DayAgg TABLE (
        seq INT, dy INT,
        avg_t DECIMAL(8,2) NULL, min_t DECIMAL(6,1) NULL, max_t DECIMAL(6,1) NULL,
        avg_h DECIMAL(8,2) NULL, min_h DECIMAL(6,1) NULL, max_h DECIMAL(6,1) NULL,
        sc INT);
    INSERT INTO @DayAgg (seq, dy, avg_t, min_t, max_t, avg_h, min_h, max_h, sc)
    SELECT a.seq, a.dy, a.avg_t, a.min_t, a.max_t, a.avg_h, a.min_h, a.max_h,
           CASE
               WHEN (r.T_hi IS NOT NULL AND a.max_t > r.T_hi)
                 OR (r.T_lo IS NOT NULL AND a.min_t < r.T_lo) THEN 2
               WHEN (r.H_hi IS NOT NULL AND a.max_h > r.H_hi)
                 OR (r.H_lo IS NOT NULL AND a.min_h < r.H_lo) THEN 2
               ELSE 0
           END
    FROM (
        SELECT seq, DAY(RecordDate) AS dy,
               AVG(T) AS avg_t, MIN(T) AS min_t, MAX(T) AS max_t,
               AVG(H) AS avg_h, MIN(H) AS min_h, MAX(H) AS max_h
        FROM @Raw
        WHERE T IS NOT NULL
        GROUP BY seq, DAY(RecordDate)
    ) a
    JOIN @Rows r ON r.seq = a.seq;
    /* ===== 5. __TR__ =====
       曲线点 e("…")，码位 = 19968 + 值*10。tl 是每个当天点的小时，ml 是每个当月点的日。
       悬停文案用它们：当天 "08:00"，当月 "11-5"。
    */
    DECLARE @TR NVARCHAR(MAX);
    ;WITH enc AS (
        SELECT r.seq,
               ISNULL((SELECT STUFF((
                   SELECT NCHAR(19968 + CAST(ROUND(t.T * 10, 0) AS INT))
                   FROM @Today t WHERE t.seq = r.seq
                   ORDER BY t.ord
                   FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 0, N'')), N'') AS tt,
               ISNULL((SELECT STUFF((
                   SELECT NCHAR(19968 + CAST(ROUND(ISNULL(t.H, 0) * 10, 0) AS INT))
                   FROM @Today t WHERE t.seq = r.seq
                   ORDER BY t.ord
                   FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 0, N'')), N'') AS th,
               ISNULL((SELECT STUFF((
                   SELECT NCHAR(19968 + CAST(DATEPART(HOUR, t.RecordDate) * 10 AS INT))
                   FROM @Today t WHERE t.seq = r.seq
                   ORDER BY t.ord
                   FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 0, N'')), N'') AS tl,
               (SELECT CONVERT(CHAR(5), MIN(t.RecordDate), 108) FROM @Today t WHERE t.seq = r.seq) AS tx0,
               (SELECT CONVERT(CHAR(5), MAX(t.RecordDate), 108) FROM @Today t WHERE t.seq = r.seq) AS tx1,
               ISNULL((SELECT STUFF((
                   SELECT NCHAR(19968 + CAST(ROUND(a.avg_t * 10, 0) AS INT))
                   FROM @DayAgg a WHERE a.seq = r.seq
                   ORDER BY a.dy
                   FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 0, N'')), N'') AS mt,
               ISNULL((SELECT STUFF((
                   SELECT NCHAR(19968 + CAST(ROUND(ISNULL(a.avg_h, 0) * 10, 0) AS INT))
                   FROM @DayAgg a WHERE a.seq = r.seq
                   ORDER BY a.dy
                   FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 0, N'')), N'') AS mh,
               ISNULL((SELECT STUFF((
                   SELECT NCHAR(19968 + a.dy * 10)
                   FROM @DayAgg a WHERE a.seq = r.seq
                   ORDER BY a.dy
                   FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 0, N'')), N'') AS ml,
               (SELECT MIN(a.dy) FROM @DayAgg a WHERE a.seq = r.seq) AS dy0,
               (SELECT MAX(a.dy) FROM @DayAgg a WHERE a.seq = r.seq) AS dy1,
               (SELECT COUNT(*) FROM @DayAgg a WHERE a.seq = r.seq) AS nd,
               ISNULL((SELECT STUFF((
                   SELECT N',e("'
                        + NCHAR(19968 + a.dy * 10)
                        + NCHAR(19968 + CAST(ROUND(a.avg_t * 10, 0) AS INT))
                        + NCHAR(19968 + CAST(ROUND(a.min_t * 10, 0) AS INT))
                        + NCHAR(19968 + CAST(ROUND(a.max_t * 10, 0) AS INT))
                        + NCHAR(19968 + CAST(ROUND(ISNULL(a.avg_h, 0) * 10, 0) AS INT))
                        + NCHAR(19968 + CAST(ROUND(ISNULL(a.min_h, 0) * 10, 0) AS INT))
                        + NCHAR(19968 + CAST(ROUND(ISNULL(a.max_h, 0) * 10, 0) AS INT))
                        + NCHAR(19968 + a.sc * 10)
                        + N'")'
                   FROM (
                       SELECT TOP 6 dy, avg_t, min_t, max_t, avg_h, min_h, max_h, sc
                       FROM @DayAgg
                       WHERE seq = r.seq
                       ORDER BY dy DESC
                   ) a
                   ORDER BY a.dy DESC
                   FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 1, N'')), N'') AS rs
        FROM @Rows r
    )
    SELECT @TR = N'[' + STUFF((
        SELECT N',{tt:e("' + s.tt + N'"),th:e("' + s.th + N'"),'
             + N'mt:e("' + s.mt + N'"),mh:e("' + s.mh + N'"),'
             + N'tx:["' + ISNULL(LTRIM(RTRIM(s.tx0)), N'--') + N'","' + ISNULL(LTRIM(RTRIM(s.tx1)), N'--') + N'"],'
             + N'mx:["' + CASE WHEN s.dy0 IS NULL THEN N'--' ELSE CONVERT(NVARCHAR(2), s.dy0) + N'日' END
             + N'","' + CASE WHEN s.dy1 IS NULL THEN N'--' ELSE CONVERT(NVARCHAR(2), s.dy1) + N'日' END + N'"],'
             + N'mn:' + CONVERT(NVARCHAR(3), ISNULL(s.nd, 0)) + N','
             + N'tl:e("' + s.tl + N'"),ml:e("' + s.ml + N'"),'
             + N'mo:' + CONVERT(NVARCHAR(2), MONTH(GETDATE())) + N','
             + N'r:[' + s.rs + N']}'
        FROM enc s
        ORDER BY s.seq
        FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 1, N'') + N']';
    /* ===== 6. __SC__ 3D 楼宇房间锚点（二层 12 + 五层 1 = 13） =====
       坐标与尺寸必须逐值取自原件（那是实测值），⛔ 不能凭观感重算：
         value     e("槶心") 等 12 串 → [x, y]
         symbolSize e("倿侳") → [57.5, 43.5]
       ⚠️ y 用原件值（454.7 起），symbolSize 高 43.5；
          写成 529.5 起 / 高 54.7 会让方块扎进斜向楼层板，下半截被遮 ⇒ 看着「缺几面」。
       ⚠️⚠️ 二层 12 组与方块场的**编号顺序是反的**（既有现状，本次不动）：
          room() 循环先右翼 j=0..5（x 从 971 往左递减）、再左翼 j=0..5（x 从 189 往右递增），
          而 @Anchor 的 seq 1 是 x=715.8（右翼最靠中线那块）、seq 6 才是 x=961.3（最外侧）。
          按公式复算：seq1 质心 961.3 / seq6 质心 715.8 —— 正好对调。
          ⇒ 基板原版里「点了某块、右边高亮的是另一块」是既有问题，不是本次引入。
          本次只保证**新增的五层**锚点与方块严丝合缝；二层要修得另开一单（会动到原有布局）。
       第 13 组（五层第 1 间）：原 12 组全在二层，五层没有任何锚点。
       推导（全部用 room() 公式 + 实测 dump 反查，⛔ 不靠手算）：
         · 12 组锚点与所在方块顶面质心：x 逐值相等，y 恒差 +7.1
           （锚点 715.8,454.7 ↔ 方块质心 715.8,447.6 …）⇒ 新锚点沿用同一偏移。
         · 五层只 1 间房 ⇒ n=1，代入 room(f=6,left,j,n) 的公式：
             half = left ? floor(1/2)=0 : 1-0 = 1
             循环是 `for(j=0;j<n-floor(n/2);j++) room(f,false,j,n)`
             ⇒ n-floor(n/2) = 1-0 = 1 ⇒ **右翼 j=0 这一格**（不是左翼）
             offset = (6-1)/2 = 2.5，step = 2.5
             x = 971 - 49.1*2.5 = 848.25 → 四顶点质心 838.5
             y = 361.2 + (3-6)*75.45 + 14.95*2.5 = 172.2 → 四顶点质心 183.8
         → 方块质心 (838.5, 183.8)，锚点 = 质心 + (0, 7.1) = (838.5, 190.9)
       ⚠️ 早先按「左翼 step0」推成 (395.1, 213.6) 是错的：那是 n=12 的排布假设。
          n 变了，half/offset/step 全变，必须按当前 n 重算 —— 这也是为什么总装首次
          部署后五层方块画在 x≈838 而散点画在 x≈395，两者差了 443px、完全对不上。
       ⚠️ 房间数再变（五层从 1 间变 2 间）时这一组必须重推，不能照抄。
       ⚠️ symbolSize 沿用原件 [57.5, 43.5]，与同层其余方块一致。
    */
    /* 44 个设计格的悬浮点（3/4/5 楼 2026-12-10 由 4 格扩到 6 格）。floor + bid 定位，bid 由 LocationNo 换算。 */
    DECLARE @Slot TABLE (floor INT NOT NULL, bid INT NOT NULL, vx DECIMAL(8,1), vy DECIMAL(8,1),
                         PRIMARY KEY (floor, bid));
    INSERT INTO @Slot (floor, bid, vx, vy) VALUES
        (-2,1,838.6,643.7),
        (-2,2,321.4,643.7),
        (-1,1,764.9,590.7),
        (-1,2,814.0,575.7),
        (-1,3,863.1,560.8),
        (-1,4,912.2,545.8),
        (-1,5,346.0,575.7),
        (-1,6,296.9,560.8),
        (1,2,863.1,485.3),
        (1,1,814.0,500.2),
        (1,3,321.4,492.8),
        (2,6,961.3,380.0),
        (2,5,912.2,394.9),
        (2,4,863.1,409.9),
        (2,3,814.0,424.8),
        (2,2,764.9,439.8),
        (2,1,715.8,454.7),
        (2,12,198.7,380.0),
        (2,11,247.8,394.9),
        (2,10,296.9,409.9),
        (2,9,346.0,424.8),
        (2,8,395.1,439.8),
        (2,7,444.2,454.7),
        (3,1,789.5,356.8),
        (3,2,838.6,341.9),
        (3,3,887.7,326.9),
        (3,4,370.6,356.8),
        (3,5,321.5,341.9),
        (3,6,272.4,326.9),
        (4,1,789.5,281.4),
        (4,2,838.6,266.4),
        (4,3,887.7,251.5),
        (4,4,370.6,281.4),
        (4,5,321.5,266.4),
        (4,6,272.4,251.5),
        (5,1,789.5,205.9),
        (5,2,838.6,191.0),
        (5,3,887.7,176.0),
        (5,4,370.6,205.9),
        (5,5,321.5,191.0),
        (5,6,272.4,176.0),
        (7,1,838.6,115.5),
        (7,2,321.4,115.5);
    DECLARE @SD NVARCHAR(MAX);
    /* name 格式对齐原件：'二层 五金仓2  合格  25.0℃ 69.0%'
       楼层前缀从台账 Floor 取（基板全是 2 → 「二层」；总装 TH4xW 是 5 → 「五层」）。
       Floor 为 NULL 时退回「二层」，与原件视觉一致。
       ⚠️ 楼层前缀统一由下面的 CASE 按 Floor 拼（五层 → 「五层」），
          不再需要骨架里的固定「二层 」—— 骨架 __SC__ 段已整段挖掉重建。 */
    SELECT @SD = N'[' + STUFF((
        SELECT N',{"value":[' + CONVERT(NVARCHAR(20), a.vx) + N',' + CONVERT(NVARCHAR(20), a.vy) + N']'
             + N',"symbolSize":[57.5,43.5]'
             + N',"name":"'
             + CASE m.floor WHEN -2 THEN N'负二' WHEN -1 THEN N'负一'
                            WHEN 1 THEN N'一层' WHEN 2 THEN N'二层'
                            WHEN 3 THEN N'三层' WHEN 4 THEN N'四层'
                            WHEN 5 THEN N'五层' WHEN 7 THEN N'七层'
                            ELSE N'' END + N' ' + r.room + N'  '
             + CASE r.st WHEN 'noday' THEN N'掉线' WHEN 'warn' THEN N'预警' ELSE N'合格' END
             + CASE WHEN r.st = 'noday' OR r.T IS NULL THEN N'' ELSE N'  ' + CONVERT(NVARCHAR(20), r.T) + N'℃' END
             + CASE WHEN r.st = 'noday' OR r.H IS NULL THEN N'' ELSE N' '  + CONVERT(NVARCHAR(20), r.H) + N'%' END
             + N'"}'
        FROM @RoomMap m
        JOIN @Rows r ON r.seq = m.seq
        JOIN @Slot a ON a.floor = m.floor AND a.bid = m.bid
        ORDER BY m.seq
        FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 1, N'') + N']';
    /* ===== 7. __K1__~__K8__ C4 面板 8 个统计数字 ===== */
    DECLARE @cnt_total INT, @cnt_ok INT, @cnt_warn INT, @cnt_off INT, @cnt_floor INT;
    SELECT @cnt_total = COUNT(*),
           @cnt_ok    = SUM(CASE WHEN st = 'check' THEN 1 ELSE 0 END),
           @cnt_warn  = SUM(CASE WHEN st = 'warn'  THEN 1 ELSE 0 END),
           @cnt_off   = SUM(CASE WHEN st = 'noday' THEN 1 ELSE 0 END)
    FROM @Rows;
    -- 楼层数是设计常量（楼宇画 8 层），不按房间推
    SET @cnt_floor = 8;
    DECLARE @K1 NVARCHAR(20) = CONVERT(NVARCHAR(10), @cnt_floor) + N' 层';
    DECLARE @K2 NVARCHAR(20) = CONVERT(NVARCHAR(10), @cnt_total) + N' 间';
    DECLARE @K3 NVARCHAR(20) = CONVERT(NVARCHAR(10), ISNULL(@cnt_ok, 0)) + N' 间';
    DECLARE @K4 NVARCHAR(20) = CONVERT(NVARCHAR(10), CAST(ISNULL(@cnt_ok   * 100.0 / NULLIF(@cnt_total, 0), 0) AS DECIMAL(5,1))) + N'%';
    DECLARE @K5 NVARCHAR(20) = CONVERT(NVARCHAR(10), ISNULL(@cnt_warn, 0)) + N' 间';
    DECLARE @K6 NVARCHAR(20) = CONVERT(NVARCHAR(10), CAST(ISNULL(@cnt_warn * 100.0 / NULLIF(@cnt_total, 0), 0) AS DECIMAL(5,1))) + N'%';
    DECLARE @K7 NVARCHAR(20) = CONVERT(NVARCHAR(10), ISNULL(@cnt_off, 0)) + N' 间';
    DECLARE @K8 NVARCHAR(20) = CONVERT(NVARCHAR(10), CAST(ISNULL(@cnt_off * 100.0 / NULLIF(@cnt_total, 0), 0) AS DECIMAL(5,1))) + N'%';
    /* ===== 7b. __AC__ / __AL__ 「预警信息」卡片 =====
       骨架里这张卡是死件：条数 "0" 和文案「当前无预警，全部点位在标准内」都是字面量，
       没有任何占位符，所以数据进不去、永远显示 0 条。
       条数 = 最近一条明细超出温湿度范围的房间（掉线不计）；
       明细 = 每间预警一行「房间 / 温度℃ 湿度% / 预警」，行高 30、首行 top=58、最多 4 行；
       超过 4 行时末行显示「另 N 条」；0 条时保留原文案。
       ⚠️ __AL__ 在 graphic 数组的元素位上：输出元素之间只能有逗号，首尾不能带。
    */
    DECLARE @AcN INT;
    SELECT @AcN = COUNT(*) FROM @Rows WHERE st = 'warn';
    DECLARE @Ac NVARCHAR(10) = CONVERT(NVARCHAR(10), ISNULL(@AcN, 0));
    DECLARE @Al NVARCHAR(MAX);
    ;WITH AL AS (
        SELECT r.room, r.T, r.H, r.st,
               ROW_NUMBER() OVER (ORDER BY r.seq) AS rn
        FROM @Rows r
        WHERE r.st = 'warn'
    )
    SELECT @Al = ISNULL(STUFF((
        SELECT N',{type:n[8],left:18,top:' + CONVERT(NVARCHAR(3), 58 + (a.rn - 1) * 30)
             + N',z:6,silent:!0,style:{text:"' + REPLACE(a.room, N'"', N'''')
             + N'",fill:"#c9d6e4",font:''400 13px "Microsoft YaHei", sans-serif''}}'
             + N',{type:n[8],left:150,top:' + CONVERT(NVARCHAR(3), 58 + (a.rn - 1) * 30)
             + N',z:6,silent:!0,style:{text:"'
             + ISNULL(CONVERT(NVARCHAR(6), a.T), N'--') + N'℃ '
             + ISNULL(CONVERT(NVARCHAR(6), a.H), N'--') + N'%",fill:"#9fb0c8",font:''400 13px "Microsoft YaHei", sans-serif''}}'
             + N',{type:n[8],left:300,top:' + CONVERT(NVARCHAR(3), 58 + (a.rn - 1) * 30)
             + N',z:6,silent:!0,style:{text:"'
             + N'预警",fill:"#fbbf24'
             + N'",font:''700 13px "Microsoft YaHei", sans-serif''}}'
        FROM AL a
        WHERE a.rn <= 4
        ORDER BY a.rn
        FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 1, N''), N'');
    IF @Al IS NULL OR @Al = N''
        SET @Al = N'{type:n[8],left:102,top:178,silent:!0,style:{text:"当前无预警，全部点位在标准内",fill:n[71],font:''400 13px "Microsoft YaHei", sans-serif''}}';
    ELSE IF @AcN > 4
        SET @Al = @Al
             + N',{type:n[8],left:18,top:178,z:6,silent:!0,style:{text:"另 '
             + CONVERT(NVARCHAR(10), @AcN - 4)
             + N' 条",fill:"#9fb0c8",font:''400 13px "Microsoft YaHei", sans-serif''}}';
    /* ===== 7c. __STAT__ 3D 方块配色状态码 =====
       方块场按楼层循环、每层「右翼由外向内 → 左翼由外向内」绘制；
       __STAT__ 以「楼层循环下标 0..7」为键，值是这一层的状态码数组（顺序与绘制顺序一致，
       ⚠️ 长度 = 该层方块数，不是该层房间数 —— 3/4/5 楼画 4 块但只有 1 间真实房间，其余补 0）：
         0 灰（空格）/ 1 绿（合格）/ 2 黄（超出最近一条的温湿度范围）/ 4 橙（今天无温度）
       今天没有温度的房间为 4。今天有温度、且温度或湿度超出该条明细上的范围，为 2。空格保持 0。
       方块 id 与位置：id i 的方块画在位置 p —— id≤m 时 p=m-i+1，否则 p=m+(B-i+1)；
       m = B - FLOOR(B/2)，B = 该层方块数（见 c.design）。房间按 localn 依次占 id 1..R。
       楼层循环下标：0=负二 1=负一 2=一层 3=二层 4=三层 5=四层 6=五层 7=七层。
    */
    DECLARE @STAT NVARCHAR(MAX);
    ;WITH FL(idx, floorv, design, lc) AS (
        SELECT * FROM (VALUES (0,-2,2,1),(1,-1,6,2),(2,1,3,1),(3,2,12,6),(4,3,6,3),(5,4,6,3),(6,5,6,3),(7,7,2,1)) v(idx, floorv, design, lc)
    ), C AS (
        SELECT f.idx, f.floorv, f.design, f.lc,
               (SELECT COUNT(*) FROM @RoomMap m WHERE ISNULL(m.floor, 2) = f.floorv) AS n
        FROM FL f
    ), B AS (
        SELECT c.idx, c.design AS b, c.lc
        FROM C c
    ), RM AS (
        SELECT m.floor AS floorv,
               m.bid AS localn,
               r.st, r.RecordDate
        FROM @RoomMap m
        JOIN @Rows r ON r.seq = m.seq
    ), CD AS (
        SELECT c.idx, b.b AS bn, rm.localn,
               CASE
                   WHEN rm.st = 'noday' THEN 4
                   WHEN rm.st = 'warn' THEN 2
                   ELSE 1
               END AS code,
               /* 房间 localn 落在方块 id = localn 上，换算成绘制位置 p */
               CASE WHEN rm.localn <= b.b - b.lc THEN (b.b - b.lc) - rm.localn + 1
                    ELSE (b.b - b.lc) + (b.b - rm.localn + 1) END AS p
        FROM C c
        JOIN B b ON b.idx = c.idx
        JOIN RM rm ON rm.floorv = c.floorv AND rm.localn <= b.b
    ), NUM AS (
        SELECT * FROM (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),
                              (11),(12),(13),(14),(15),(16),(17),(18),(19),(20)) v(p)
    )
    SELECT @STAT = ISNULL(N'{' + STUFF((
        SELECT N',"' + CONVERT(NVARCHAR(3), c.idx) + N'":[' + STUFF((
            SELECT N',' + CONVERT(NVARCHAR(2), ISNULL(cd.code, 0))
            FROM NUM nm
            LEFT JOIN CD cd ON cd.idx = c.idx AND cd.p = nm.p
            WHERE nm.p <= (SELECT b FROM B bb WHERE bb.idx = c.idx)
            ORDER BY nm.p
            FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 1, N'') + N']'
        FROM C c
        WHERE (SELECT b FROM B bb WHERE bb.idx = c.idx) > 0
        ORDER BY c.idx
        FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 1, N'') + N'}', N'{}');
    /* 1 = 今天没有读数。顺序与 @Rows.seq 一致，下标给小 V 用。 */
    DECLARE @ND NVARCHAR(MAX);
    SELECT @ND = N'[' + ISNULL(STUFF((
        SELECT N',' + CASE WHEN r.RecordDate IS NULL
                            OR CONVERT(date, r.RecordDate) < CONVERT(date, GETDATE())
                           THEN N'1' ELSE N'0' END
        FROM @Rows r ORDER BY r.seq
        FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 1, N''), N'') + N']';
    /* ===== 7d. __MAP__ / __FLR__ / __FL__ 前端交互映射 =====
       __MAP__ : "楼层下标_块序号" → 行号（0 基）。楼层下标 = ROOM_COUNTS 下标（0 负二 … 7 七层），
                 块序号 = 方块 id 里的 seq（每层从 1 起），行号 = @Rows 顺序（0 基）。
       __FLR__ : 楼层标签下标（0..7，标签自上而下 = 七层/五层/四层/三层/二层/一层/负一/负二）
                 → 该层第一间房的行号；没有房间的楼层不出键（点它只移高亮层板）。
       __FL__  : 楼层标签下标 → ROOM_COUNTS 下标，固定 [7,6,5,4,3,2,1,0]。
    */
    DECLARE @MAP NVARCHAR(MAX), @FLR NVARCHAR(MAX);
    DECLARE @FL NVARCHAR(60) = N'[7,6,5,4,3,2,1,0]';
    ;WITH R AS (
        SELECT m.seq,
               m.floor AS floorv,
               m.bid AS lseq,
               CASE m.floor WHEN -2 THEN 0 WHEN -1 THEN 1 WHEN 1 THEN 2 WHEN 2 THEN 3
                    WHEN 3 THEN 4 WHEN 4 THEN 5 WHEN 5 THEN 6 WHEN 7 THEN 7 ELSE 3 END AS fidx
        FROM @RoomMap m
    )
    SELECT @MAP = ISNULL(N'{' + STUFF((
        SELECT N',"' + CONVERT(NVARCHAR(6), r.fidx) + N'_' + CONVERT(NVARCHAR(6), r.lseq)
             + N'":' + CONVERT(NVARCHAR(6), r.seq - 1)
        FROM R r ORDER BY r.seq
        FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 1, N'') + N'}', N'{}');
    ;WITH R2 AS (
        SELECT m.seq,
               CASE ISNULL(m.floor, 2) WHEN -2 THEN 0 WHEN -1 THEN 1 WHEN 1 THEN 2 WHEN 2 THEN 3
                    WHEN 3 THEN 4 WHEN 4 THEN 5 WHEN 5 THEN 6 WHEN 7 THEN 7 ELSE 3 END AS fidx
        FROM @RoomMap m
    )
    SELECT @FLR = ISNULL(N'{' + STUFF((
        SELECT N',"' + CONVERT(NVARCHAR(6), 7 - r.fidx) + N'":' + CONVERT(NVARCHAR(6), MIN(r.seq) - 1)
        FROM R2 r GROUP BY r.fidx ORDER BY 7 - r.fidx
        FOR XML PATH(''), TYPE).value('.', 'nvarchar(max)'), 1, 1, N'') + N'}', N'{}');
    /* ===== 8-9. 静态骨架 LZ 压缩 + 运行期还原，再拼回占位符数据 =====
       返回串仍是同一个 `option=...` 表达式（平台照旧 eval）：
       先解压骨架，再按 K/D 替换库内数据。沿用 14 位字符、24 位字节长度头。
       0..127 为字面量，128..191 为 2 字节短匹配（长度 4..11，距离 1..2048）。
       192..254 为普通匹配，255 带两字节扩展长度，均用两字节距离减一。
    */
    DECLARE @b64 NVARCHAR(MAX) =
        CAST(N'牫瘁哰欜絩莹摣榝乣嘢悀泊墠仰摢欚噔誡肖傞渠枤傆汝獰枽倆槙荣掵哦嵝謽抈哧杙睦掹瑆塈獲揑甧嘛襯丨瀂晝乲亚凐墨簀炀帠椑乥戚胂嵕蜱仄僃嵒耹绀撲汙瀽濐戦桝牬螥葶殓聥珙葖嚝垀詉胦檙繡玡萶娖籝徤臖杚乹湚砪椁煯待呗瀊庢忞蓠望腥瓁憗歜聥寥呕杛艣垽列椛瀨譬葕栘聡寑揷榚艳螅搶旙灝纤撂欚簽翕哆曋药徹凗峌很昍瓶堜掀瘕凖峌詪簠溥椋籥徝蒇梎礫栠堇亞穥滵忸擃歪抱搶每籩讑當琋幫猶剨噄穥媹擆杚艮獝呆栝詼僁仱杒畩御肗様艮螥敖峙殸校庴杏瑣折琶柋艥漥妹庁剹莽嬖丅瘃羔傖幮渄侼敇瀏佅暘皂渁丰猼淈刲堀爒册傀腧諵唆垝紦忁栗凣眬揑蓖嵜腧暙葲擜欰桡渐杋涉褧与塢琁溘幨妁絳掵炆梪甂窥枧仍瑧檘瘖丷圽喂旐皊位羔栆湒傞羔憶產礁京余浀厈硠瘒溭厓諄撃欚伺儦偈浀定渒蓶欜瀽窲胀嵚稱澐凗夌蝤瀅覮仓睳揩嘖窎偏揈吶池檁嘌擴榝澂娂嚔偫獒徍悇夊虳仵怨妀佷焲惰椙紮枙收牙僛媰喗唤瘀瀥梍瑇仨滬葊椀瑥俑備偠礀储亡杓艦媩喇欋繯衁両槝繰扶荀樛脪俥剛毀蒂糫丕奚宀舭拒欘籨厴喆娊丬嘾傐栋疐壨帷欋繯氁圤倨脨蟡焃垉蝳搁縀渝倄螠愃狨粰瘑蓷楛帽獲璐堛絷罜蒂怋螂惄繹氞瘺菜獲渊尪誤炂墌虳纥疒堎筨漠弻汁稩濨冧几紅濌烇汞墘爄旗繤油舊啖炛呐暰撖椙腤栅椪丙帩橒烠槙卲宅璆柬琂窥祇港倩杬取絡簇菕搦檙眢塠湁嵊襫俴秸孪瀃澽燗屠琁皘佸傠涀倀渧様晸俶撰仪技蘌喢夞咈爄僇妠寈分倈劢蚹傥丣氙蜽璞匜乀穸琠媗乶攆窩肖媋温仲斐崵一濤懊襮嘀蓡榓众穰宅葖獠甁皹圈侤砇箬呂峞籧專暈渁伐篤嘳絟澟篖毛啩斠悱纅妙煳羅呖嵖嚘爈臕胚业舔莳多歫摍瘞瘤佪徤謖丙溨谉縱夙灛耬渨夈愢寞怠塗縻弖敀欚獬椹丄欀糋樂敀峊籴叀葆訠謃盔咲擢舕庹呗欞艓翥呖擋琢螽蕆桔獺谁窵个蘏漅蒗妜絣容吖堝籯俤仨塀苎嘁搐泊撀利惦氘腩匱搦椙撸嘡烂楈聡玝瓦緲刀揌攦杚珏下唰縨王娤胇嚖蝳垵哶瘛嚡幖僠桛獮谡栛渉莼咶田滋儦干蔰晘艴萍繑妜潤发諦丛縀籁丛妜環縑厲夌蘱碲苜一乴糞擼亁艡俑捈槡咯沵棊狤冃羔怖烏檎萦燫晁獹菉呓減堣淇亀嚊潣枹萗擜冀舿疢奜絤莵咒教脬毙倦映玥訏哶嵝咈昅偢侢簊叀攦榙屴徽摖吭玀縄嗇壢謁更恘尬礁溬篨崃茱媤呗挝筩讕啖堝沐縏焒娌犉瓕埡瘰塙羔胦旗癴猙敆稊伊訂緪櫀譳氀渗櫋覉乒攧槚譲孬蔶妜聴螅甶槙筲犱仜倀聏殥璖夛穥呁溓構獶柉蓆毛屘之帐敖疰訩萦杜葲垕僇杜碎舓摣椘彳訆灋欀繯堅墋瘿丵交纊妁睤寍瓶榛炇璠樿偄耇莕瓶杝葅蠙庽櫚獴掹唦嚊獲矍崘橁獵揕栆罌塪嵈渃枃穵宱琷杜籥澍琖柛讠裨覜井謡仴票岦溨戕擆欙湥检堂聆佋舀皓仛繛筴竳乘檘刄叓岨胎清瀩媀襝紸丗哦脀肐檮乚庀蔃溭洠徑萒瞞伦聴揕熶椮茊忁吖杝縬窤藓徲帀剦椫蔲焁劻蠰縀嘺儀亪晁籩濍瘢交眩埬伉峀窐瑸柱丐刽獇覀乐瀡沁榅腊夲縀索傼疸蔍亮俤窀簼丳塊攼尹幝娋茮翰堇症儛犠凂熒仠乶悐婠亘汀蜢乩褨砵渃燎剩掌咖堛徐爅烂樥暸聀庄夊睳掱哦岝膁葖暑簻旿菠琣氋爭矡琢沋絸羬斒暏蜮庵喖几蜂窽禆伵籢篠卲垢谀礨仄壀庈嘓惦壞噈滖翨误涀吠孝亪淏渊瀠桝睳羉瑖砈冴羔收渙豅妻禐舀兙嘐儂娈怢屇渀瀈上垰筘嚂蘫嚭唂夞礢俤幸塀丠漇瘀丅弨嬦肐嚊丬刲剨儠省窈蒫貮纊粷螮丢坒冾勰藧誡梴幂榏蕥劁傭一堨怯壐爆愈艆佌什絤玍堂絧倱径呆妷謅亲僨塺爅詶確緳搆棶谜嗃塽皼瀂瀹瞿恟汫稥濩擪覮解梼憢埻粹熌吃嘈傂亸冎嘘簹玀壇嘈乂媺灢丐灮嚐戈螾瘦业偐澪滁翥倊肢滋怎譈拴旓嵃蝕荄嵔浟孉菴峗撀縌牔挑撰縀砄峅譴坬蔂椛畹螽倦嚋絢徱怆孌虰芁蒔檘腯枽商摈噡玕倦嚋嫨搎垾蝭历纊耢娈缴勀訓偙眃徑哆倠焊曠否曌灤嚰蔢婠瀂嚰娂偼岀橐搦堘耱绀儢娌耬拔僃妌茵溤澋夀蜱炀丁税嬘廜惃嬌稴囈兣娋脮洨丁孀斀帀媣丒茄绠儒渌创绀焂屋溸娙胃嬌萬仈佘宀蒸縑愢复临卮冐稍乃亰佸墠蔀僀湄复舱溰噘屁瀩筴磣縆壨攐滸欃脮翁咖堝瀢蚤擒樘槅丬瀫堀籴气罐槐獤弅傇塌缭狤兣塎缯苀悗湟熈莰莳枞穩瞱耣嫈脳很熃夈艳诉撶岙焢囘慶尘灦亰瘬焂厯勨惣浌測抾儐宙艢滔僻嫅牤澍琓夈癳待蓶庝荬矉儓琌圍謌蓆檛舺潭菓憲蘀兪咐蒮堃譍勤芰倉揌傆傢脎埑璗柛瑩濥蓂欖睝聀潛嵛艛佭叓欋罛苔烅囈漴掑円炌儨勠愓溌吕劌琓枌蜴瑀帰杌萲琀纠暌舴嫔倣欋艛耀縓敍膙娝元婋蔹犰蘓亸蘱交倈尀榀戄琶扠纨瓃夞癍嘭寲琠杌嘱昦焐寙艡垐嘂瀨厥苌烅婈弱妟帐嫌擎渀冈藤缃罴倢蔰嘍噊慠夗嶕崅亯勤垈刋愣盗乍囐勭渀伺囄櫣丠厣爂竣丆徢簎蘂狀丳盀碨蝃嚐冚姊婈谸滉尣满徰帔焃察猰射湀暌茵狜付枀予璀渖娌磑刁怰滎仐仠啊嬁稶勈蘳丗伵灎攸曁籥揑攦媠蘂仨暓佻琷安呓県佈侂嶭湀偼许哦孡縁什熘菴伀州怠娌怮总縰桘煲瀑螷侳稷廈胃屌嶋谫蘢厡聁厥哆嘋獈枱呗桝潣亱攲榘筳洀仠枀螠丄僃乢簄什愓灊创櫠脓婍傠吇笊丰蜀璈湊嬌稵廄喸婀碊泲蝍亴蔱廀譸莴丄滀唨媁牦拡皦佮蕡因摦璘僄滜慳丠每渆赛嫀稲绔垸媀墀帕咗旜畢灡丰氝稢簴蘽瀹勚垈瑦嬌梉帏否曌例或董曍焹簥主尙潢瀁蚏灼耺了漛籱耖宎焠婟怰珒匫蓠姄渼嚈桀箂萠丷晍瀳谡績杌葥蠌嘫乧萳行庛尙獥宙怦夗獳乆瓠婠檜蘃晆笊厸世怹訠熠而褅么蘮悠昲砧別璮挬稁兌煦偻寀峕渁律岀瘰婞巨嶪窄留乘嗠縀椴师杏瀨熐嘋簹犊惣屉疮蛤悢禎蜬誸疒噫籹犐磧汉眮蟤悺妞蜮傺禒囋粹犖僫籊碮裤壒傒澬蜀棠渘嫌瓊丁儠禦梀簄袓灗蜼玂晊勠玨蔨丄惮蔀峠渗媌珌瘀幨櫃椺澕怢甹玑恏怩渊叭涔椊滹暡帮衐蝠禂籢湀琥忥灾亹珁玀聋蠊仂玐桏蠉丂纠剞垀稢伯萤褉丑蚆卾蜠瀣奷荴胇氞縺犰冧夌揂嘲兀娌嗄昲儰娌耬勩妓争蘲歴萛暀獦拑刘蔬耀崤丞宀燋嘇腐敍誰訟菵愑敏譽禕瀃凶棜瞎琬劢泄屨照妘稐禺瘹暐帮蠀螪莜硂禋低忧棶曎爯匢榜磨爹暙娮瘐螨枌抖屰窣囦烮冩歮洃栮嚮岦猅粫籩琣务討籨瓤妘爐秹燹岀俗乀睡忦倊怩螁掹憚埙僦舄栦眎琦刋瓼屩緣裎娀暰螤暃敾屰溠哦炢僩粁璶栋堊仲玅磿夈籬伦萄礘义的棆丒磢璱戄月岳匀薘禛濹暒徦椠螪箊籢幀畫哦炪亹簁璭谏嫨丬倄擦奾琡刢棴屙種纨戊襮瘬凈摠襞膡亰帄妊厠澡蠁瞢丼皺圚籐珨沀儵縋糀玎哧劚筁玫棯螈伂妳疖嚋稪猂蓟櫩丝稁傎佨敤老瀚烪蝀环栂构丣亂荺啜伀蚫視噛敦琄摖槾琬儋撌汛琯劼疘杺紹禰泧席磹瞨奞豐滫璱稄昊菬甁傖皍渀漖亚烨瀨咀炉瘈臗俗戈棾硫僗嶔暋菪猂撿礘义碫楂丒厠殐樅夻妠肙樀瘊瑑亨停叨裴伀屐褈乺沗糂縞瓤禰七椹簎仫乚岺妠禠栃蠄渺幞冯丐瀦禰稇堹裬攁傂治猀庅冯瘀瘅仫人岺徠禠蠃瘅倎灛荌捄媋稢氠帀琌嘇囌烂恈牃峯晹伿羅覞堚僤甔胯屛瀤觤塎圞嚨瀬禐杋濺庑主帀渨刬摐汛爫殘舀嫅丩琂堿墈乩惦岪縼螩準悢渚狹篏娌楰螣冕瞢訸絀曦墊診穀拦呾焪湀忦社七竁玣賯瞊伈亮薖垻徨渂綖蠛伵傱疖礫捳企裐瘈爅侘哤瘋琋亼偀剨矧笀蠂竕与褁峦剈敤企籲珊蝀覾怎瞇且冘倲痍乀莟胊縗牨課訅盩洬椁僎痍渀瀖俲烨洨咀肉瘇舗偼娄禪洬甁塖旋盀肓史蟰舭偼栀堡渟瀮俲牨洨沀洽湦蝀憊沺带煹粮垞汐磢疮戅普詭窾栀塡渋琮亲牨天沀攵縇犀玏泋艺焀玬糓写蟁媊妖垻你巧撺夎膧乵戄堩厠殐稅噙妪猂恣碊云懥倆揨歳儀怨屚璭劈斜昘箹嚤嘍栘笹枚樑蚎蝠嶲堣帐照撀豸丄測昮兾困循猂聫瘊瀗为完垬仂蔳罴婂哎蠂櫈蚃丂偗爓樐僿瀀吠湑晑睭玱樇倲脀脤七局誸刄慓崲吀许攦晛灬唘五宀烉丮儀咳縊剪愐聗坘蠀娣傦珉一儠坵蘀呾煰簌傟勄烃厰倜勨儃囮蘁仌倻詰唉刣渁虜弈娀娧剂漀攠弟琰儗竴畷繎熮渘憦媎謰亱氼倄潴瞝耣嬐稢礔溧殰倊嫨儃猠沐戀砃乇缳先丂嫀溠昄焣嘴一仈怈嬀渱垊儐屌厐哂市渌倡拄儓潬澠舘情嵚氯嚡坌丅偼恋丁纟抐縀稇匣咀渄嚛侠壀湒佈猀守戄壘哤儀葂羀蝪傱度僲櫋褽羕剦槛聯竩嗗椋灡蓡渀渙匈矌掳夗佳翣幑朙笺苄椗丠潯吇丰塝謩甙俑媮寀蚋懐欏椿睵爓檜蝡犹唶俠羀訔畃擎歴棁七簜匶岻縂肏丵沠帑巊墨瘀梃罂燄縔藇敖椺糡丅窚弒蟐唲晚獰翱斷峟瑩蚡厶縎潑帀樗喏諄媎壌万昿刞惠繞熕蠀帒妙羓爇喲旱圥莰儃桋總独准哦瓅暕蒐壊稩芭砃亅睛併蒼理佢记窲下謀哥庳嵈籥诤瑓汋瘫宔蘜侈詼狁烲岌殠娀瘆万幣偞籫汁舨抱僆爛只翈哲汋伽獖弬蝅俏爈烂纙瑖渔臗敖爬态纰嵙猱绥敒奏猱勥秜勅位荁菳慗幁譽烅抑洽杽狄渔上漰溨旂穟朄拤族佟伙罈憀椽嚉嬹腰堖兖垬炂仗嘢官倠概瀣朠纷嚾础眡乶欢耡湷抑敏竵藗绎晫吀帧徏虌娺拠徏繎嘺茠嵐棇乞佻皠伃蜙憴舨洁厱嫨旁睬滱昃縁甫栠溱嵙婆譭擅敚洬澹力拃浛莙嗅夌聟竵叕弬蠀封潄崞籟諭薥壊洩蟉攂櫝癨労傓囬礃犁擦庠溘丑攷族剫椣縡嚗倩厾台縜璝興臓灔冚誠摥琊儬徤臖渊伜苄皅嚉物苹焓垉睟羑臓榗洩築揵朚缭荴拓成浛莭憵浟粁谠幋族襲珴恚形劀哄渡弓丽娒成旖艟丢瓐尠貒帥灧桉味螥咖縝斃晔偢權甼暙肂嵙睴庰懧垝瘦菔晃渄哨菈脃檎蜼岍渱壜眫搬帗婌蒃渝擲汏聛獵暲亟琦宼垸倠粅興懓琏倏梇幂枊紽仭訜丆椠僚倈尨皓昢恢妚獴忍傇処臁暋嗀嚟眢溤蜗也睯壀嘔渖虂修溋蠳七守丘旀撁縃禃糈勯筼悲暊璐偁梲俾歟佭揓夊嵭也娀嚝俄暔惠樘穰濥嚲亝睢庴廜肉世蘘冃娎琦侐嫪浀岈褳丐緧纀呱帬岊伢怛櫡丼贁亠杻汀丱炖绚媀眩狨彺賤榨昄偢寲縀廚奘储覼爊肒纎痨吐庍婋眶溼敒柋廀庣憀柋蔪怭縱妜瑡甁潍嵃腻知啳構瑦睥撳够僒嘉冪噁謽玘籢乳审娓凕峌慓唣縰壔眫甬业拀瞁舂嬃丅砄篜蒲莎侄炤朓潢盗並伻张滖爆埫嵀墰尀七穋亪仴享呠蛘丆勻卬宠棥嘋簇嘎檨肗枎琦暠媦三猊溹傖氋脮垽畇曫咆精壼乑猭璁帀犟倌荘斃檦谅諄傃擞宠興愒砗丳俠蟌皊促溼礂侈蠩绀捲氏槒減敛壁絖苈炗旦篂樣兝紀愷珴胂妜聯殥臖浞脬媹擇暘乳蘪盭乀琦砈帀癈揈哆拐漏卽咲囹慀枴娑凔夌嵺杪抐娏圻櫱蠅世瑉俲獀坰漩垄唶慊攭獭揔峊詔柨偢沊戽媱懔塒絽犹呆洟丨渚燐暈獤坽炲渜净疫縀渖倘荴戳毢倀灩娧偁犐偣稢儊倁亹乨壱伌蜈圂翂姭嘄僤僪蓇乕傘優仇乖侈兮謀葝帛曏嶁昔灤徉蔮恑癭丅儹伊旹洀乼旓褁澃杩吞莰滐册徤悖繟櫾縔惄嵖缭尤与濓幓兊傐嶨澘縇叔徢琄溘排穏优茰嚕以豙仴囃簇彀修劀巬褃溠劂蚮斄蘇儃瞠脁付呸怀環裢底摏謩蟍呒柙健滺嶸憀磀丠翝癁仯眼勈帩妰倠縖噎庀谄明溞偧朼偢滠墈縈症玓丛犒耨桀癦漸搙垀焦茂亊悀梒嘁樇妈疨言碂侉刬仵决崑嶠稄剃皨唖蛵胤検煩澕牂悊瘬笐愒墊睊滬貙胮笄茐臕渑冄硟丠夔充弚恀樏稨汍乩嵔褰罀偃暨帆窭傒擉乐哲灠縉嘆聠滐桋牮澕狷堙耢讉急枠匁佭澨簠熈萀繧杜恬殽凗灯趛昍懖擑蚈稔傂壝眱椄纓枀琦予炚嚀謽洌惖枂紮容擆曚睫璠丠杊儩暢蔠槛扭侥噇砄伌譀碖丵乒溇湀嵖癡寐粬簊俞盰禅玷亯盜埈撀侀豗瘎繂碲肤幙嵜褰翄袃瘅乂叄癈蔰瘱乮掱敜砻暙璢残穡揕灦抉厒稈疇琎丒乿市瘞同波蓪妀蝳溭纺次稇厸擖岙籪栀帠塟' AS NVARCHAR(MAX))
        + N'白夎墈绦亠穊懔擞歐励臕斋筲潽参壙帩渖聀妋虥宕肆溒产琇蘐些瑑亘盼凂弫卭菓嚊灟京悲擔欲氉湛槝物亁襓丄何伮厀传舀夁脭欀詴匬袽佁艴窭悒爕仫誆柫欀側珛一苖丝萜橫僣猃菑傃瀴倉獔育瀱蘉幚肐媋稬慍七搀芰椤丁嬢眇菑瀣夈艮吵縏渜凝忌燇瘔俐忌蠗乖色擕溟擔艳蝵斂杋年潦潋求稭珑熲欜簼揑舨欀耽俑吨唢傉蠓垧乫奛耭市繚夔崤丬呦複矡呓夝衹蕈縋奀謸矵仨汀檚氉渋繎姌繄咒岙礢徉咕府灧皰冧導蛄庠倐夌籩礍偸儠厉瘂檳哾缀焔羿媁稲矈慃够綌瘃蝣绣浭夀偌愰値侏硢羧淗娔儳婋萹椌恌蔲倒珴惂窲唀偾椛挀噸僆膐穴渀倪佌乂瀺焘伣璤焆厔葦枌偦岗樁勤缂罴昂伊穁殥哦凰易嘾捠檙僀亄哀叨蔁佴蝘揳七芠穬荄兜帀堷繗庚聬帅站乜玔菌畀伇莨皃仈脬菅嚃僈瀬莥瀣楜灟暬咦寢脂篅婣刷悀没威劦矀么湈粥舀愥帹勲弉侾耈歮耀塍縉芜东听盙乒譯啀縨桀稩侄羈槪暸一欗丌脀崁元婨曋蘀伛椀徎敌席檀蝨扮唐沋茺盔悚婁焬埕男袰伔苤褥倶筯绘疒樎蘭豨幝奘祯囄蠣偸筨節儲复衲囌決弱堡苐嗕構筮掽攷縙硺瘀妣傃佻庡惇娈瀬玥蠂繈籜嵬丂冰尩事帀爌氢奾俽炀浖扒俌亄獳侱摌秌丶溤澛椂稨庱烇憑瑛垩捜砂丛变薜乂琦椤伇冠装噆蟙椁譩労胃桗侊訂娕剢省滱灛晨洁殥剙咮椂獽虶俓硦纥撖族乩叺擀縚埕愬丈嫬忁乄欌瘄亳檰烌爄仃濴琻旀絧倡圄簔刐暠咦欋觀庺悐浟瘩倜帑浊燌戀圜渂伬枔檧主绀湌媛粠漂缘稴妚壉蘄帜苀仸縔儃洟米崌佝疰伸现螆烓嵟埨懗殙琦枔僧晝畲徕禇伂洮睽唧溢蠃柉恢趤凂亹怐寲唻珯湓檖蠩菉禃乃眨偠袄伜稨羥喲昤蠁俬琘岀聺倅穳僁蘀袱欣佁蘅彭菗李滁渳呠旛礢翐瑒狋厇勴儒杋愮倦臐灤猀礑庛氬囀丨滼猂兡菈牣渔児枤炆祜丢熾糮亀穲垔冨征楌菑欕亼諍瘉攸欀虝勞叐翋扌碀娄傘盆剞掰燙厜菐傗檊砩勇婐减比刓呠湚扊慃渠岞贶烆煐夌衹莔愒矍侵滄詣囫蒇褾乌曭绿渂縘艠莉洑彻汀嵽漒燐堜脱纤斂羏珪奔偲噲娏柯渂縌椭帄臖蚴砥伛縀稙葆倯帠嵝吱族縁荘朶岜減垉觋渟後丆兛溿湀嵛褰莸忬丆乮牻蚡砤位蝬稦倇眀椱丁吰漈堊薰岝廐丟擀娲蘕噚僀岚胑丠僸暴丈忴暜肆杛舀袖縂寮塠圢丫両盿稱刖烂渾廹塀蘬劂圙嚠墘岠窑三窩琂椂考丙椤帅般梀裡誐丆胉刀嵫嫤嶸蔨渁塀猬僅渀穘伀刮渪檲堀剷丁菋乛縄症橢濈縁罈呧謁垔玨甫槉昚劼乄譩峸討唙笄盄蕃簎倓漣着縙嘌言婃劐眂睵蚓主乯乚焬繏康氀威唏稂莄娃嬀約叉摶澙哑猐唶検蝡洁焩堀縡脀约娀縻拱蛼七剰蓋仰嵚楡菁情嵞籨譼葕忘旂割劐渙亲毤裘吰伒叢蜊烱伒菤眅云穣珘作乀伬崑弨汀兝堆胀嵗犃舏懓幏疊変伨凬褘群脃堏譣澈戒塊紮叁搶欚譹盄右匠盀噞抜渄侓噎瑀柎璸戠熧嵝謽认傃带枸縄搲褮謁什廨薮嶁簃帿嵏赲栀渖塙菁亦坫舰愶乺喀侢趀瑌一琞伈媰榦丼衸嗆炐諎于咀淨丠稈螠吒欝癲柬谩曀睽忴犬縆悤爀増繕嚝洀徺觰崘唞檫撢盀抾瑠曙瀴勨袈檰娭囄熢囈猸待吣嚙瘻议勫毀嗁丹剠傢撆艖瓇檋瑥揉唶恚筭徕撖欘穥该嬃丅瘂皤碃亅眨寴唛幀绁婸勊萰丛寐唹偪膻爁襖侶譮羰攢桏烘丌瓰崰丞澄繨娦耀儽縳檀繛筵背缀幇紀澐栀紿堡穒凪技簔币瀘伖慷縱垛漦甅冦崧蜂滵穒制粃爌玲敛瓀丼橈噀剹稛蛰渱吩刓夁缋庞舘僇嵞耱庨蠌伃缫章擳璦烇乀焐嚱匉螘斂氋丯犟湐妙筹囄樳偊蘀褩伍貰丏讄剼聀幪爄僇憢墐舁砧瘛噾傇昁艓世稄咓嚴丂垤瀭一衩皊瀻旂舨纱惆多穮双揨恡紀谕誟嘫极昃訆功嚐興蓃渊丈峋螄縇佾蠁蘁亁眽溭乸唬胀仚凘偠拂扩数椋簭亭仹彮瀅徽蕇楛瞀硠言咟笄莤蔲瘊倐纤唢糬蔀谉昍港傹僚榘夀塳塎懐榏炈訊焃爎儈嚰燗爛景慮摌琏丕亰慚芢旄橭刨劦謇莤攲檋稩血幔杏脫蚱蚆亻祬亠冹冢纀衡娟傓礃竵吧幰呈窃婠偝帅蜅剔拓膍爟臖暞煡殭樖只臇戦惀榘筩侅煸帠拃二謌繈倮瀁樀废喀礄初倠蜀炁稐厩垀舄熷槫毀繛奈凬囒橬呫洰甙掞皈栃總暰凖夌譸竀喃椏莣渃样伽譤箰喅憰唢箔瑅欋畡筵螘柁舩垡蓷嘝柀囪牐檜僀蜄屰粯绥摆瞾蜯宽嚂傲夢菂嘰敐樏蓀圌耠媐庄瀠訑嘝蜍檡僆夙籥匌悓夊晵俦佼瑈嘘舓渀湈佋埀訒徖蠂螐娒徫蠒螐喒沋縺媰撆椚聤螕憦绝樽瀼帹晏用洉券塂第仵憳崛湣其哐謰帒乮瑉旁焨荭取渋乘杒瑀毋爬溹娶嗂瀀琡昔亦稩濘庸畢眂劰嚄灃亡詷嘁牃侥腗螀牻儈埬燖繘櫉言蘆丐并个刘幀墐谀縃爚上俒経缇旧稄搣賰么亠乨聱丝呲惀爐丗业羬乂總吠威像涀瓄湠嵕褰罘咳质搀碅繍嵕楫卙櫸蘱丘孜寜丆塗煫幑嵓褰缴圃瘅久伴牘剰帝橢掰敓儻暙刲茱丘溠亙焰縟刪肠縔曂娀訕吮省亰胸葱千暘愢嵏嘽乇圠澅虃湖剸嵀嚀耑帿枚萨桡稂嶥垠袀奾縂燦瘄凇器褁俨稊恁蔽嚡玶聞俽爄冲婥圀栥帏縒嘭昄偢暧憸縄咒僢冒爁稤呟凂婸脀挎渼呚冰渕兪蔷乱殊扛獵熲稐乄维唉劮贂盀榃伃礩翈璒櫤瞐嘁椄侚譆竀剣幏瞠昁栄傚譌澼舒徖睝绬櫤业悀瓀暆簃偩兂咚愀瞰爑凕峌聙伖厐桨嘊諵肆據歙窥劃盤磉渁伹棨岘聠並多么箲儬渀蘓今仨媬琂犱蜶琘厠猠痒壜漽嵒僀壚漽寖烀壙漽剞旐縈噓訉哆縝噤爀砆亂琦予杌滒皤癎僠檝畩掝唦洟瘨噎臐堛貨爄傒檱倎莤惇詥蠌羰戲憐佖睍呓暋泃茹拐欙衡菌熷擛茷却橂唫笃徽啖地帞戞惠氙絰俉蝼七堨乃彐棏稩蟐舲楛絰揍舦晛牲竵嗖琊坊厯縁爏堆櫨蓆暛穡潑蒖络斒洜绯槀儮曅薌缓宲訬菵婐浟犱臖旗乔減縒嵜旁暴埡蝦傎薖有燹玏衯籚穣櫥擞蛞縨痾儌惒潅嫥搶埮蝯榍薖枹焹玽屻豚秢溰剀椚点玙璃豚矢淥搞嚾縢筓爄妸嘬焖摶暎蝩探疖椸瘹玳性汙紨囥倞瀋睅玊君屛湩嗥擺堮蝨溇嶖梊澹纒暂硡蝭誄斖棪澹玊肓汘礡珥摒癎稧唠瑄汚監惥僊姸牀妈专暉熹纂檂曰蝯綋喖噙締崁傒媸熁玛萳夈俈徎疖榸燹亙哾蛐渭勋谰籚瑢溰縜案瀹率萷蘊乯妌簂繌滢囥傖耋炁玸堛屙渣趀瘆埸胠圄摚普稬唠耤屘疡壥偒槸瀀亲愮癰蝪誄倢帢夗乯倿繄旓穟侄朼上义海媒壟舂珉稇愛取昰翼簊刔寴吖曝滁亭嗐帤揋渉覜耓搳蒠誔厍宰楉优栀燇剀珜熄垑莰脃椎謼竘哃幩簍廵炷孋猫纩烶峍赩巖摬罉妱剔膣嬌蜬盅哣氋蠲曌兣汋蠲莸稷唂识幯絼艋謩昀竃唛庳脟点柱两杬晌翅栳刔元汋舺礑何宀翅渰囋斲倕貣帢浟听腋皁瀇佋仐蘃互缫嚰奌僇蛦撦禮堩勢琎倢篱匜完萳朘捤胟渑嬌藓乲攨練伀狤賓丯耀赐渋婀茲儨希籀亿儂偐綠賽樂澌下塦场祈氱丒栳稑劘磄蚶磪蟰中杤裪湰候筤咕虰乓埿码渌丒勬秽一典诇嚰业丩划榌乃猩砍訦凼庑我旖夊繬剒徙椀兽磿訢啻仄扵懐塙稬溥桚嘀剩椧訂匘矅嚗僀塛官稘撕嵗楬玥乻最喑崀付橤贀氀櫀冔憀傂瞙绪後瘜葓婏縺菴娇剪舁溹脪嵀猡誱嚜瘀匓唫暁耏繃樀嫆兮惂娼摐峟乬莿訠剰稀褁仕劰嘑娲傐氋伨儺璐奰伎蚰禆专坵冟丑榋薤偄不耝俐簀樃卉椂莥詅勨岨蘀蝆渑攌噎攰榏覠椌张櫀椩妊砼縋悆一晓渞昆忊脐桎脼籁縶桖詝儀令垠眃獵僂你谁侼栜渊昐瞒吐樋瘬犱烇夙典谛嘂丁虵焎茊孰上仄嚈巄縲盀儳壍脳盈蒒堋筳唀仑柀藃劰行傄祥记焢李稫溵昂傛耭皥蓂堋筯珈訂儚厀裁縜朖喀樗厶敌歝儝徂瞠毂剀掸刢码瞸嶙妍砵嚠患壙笨篐擂墊祮嚠傣奝砵箔煂椊眭皥蔲堊砳莔敂嫋稪犭炖堊硳宸煬下幵傞啛印帘喢惐渌壪熶撃桏績狼惖岌穩菤咓枋眽劭僃嵞祩终蔳桏耫嫨惗夌譡竄吓嵏褴箄悲樊漽庽僃斨焉庡厶敚爬獭嘇丁书渒斀夗睰媰肆渙丘侜侈柀暀樀圆罆暅丈敒纟尐稀樕帛跀嬝搐晍伱啷湴娘舲曌倣纋仮唁瀢孀縸唀刕楀简約牏囁繦侄脳纘刌昍萣服简紈扛枂灤殅煃效瀬萡渂纍叏娉儣繌依戕摓媌焱萁嚂偋漹廍焓嚌穝濘僈寀憀刐焆服嘱彪吐嫎脲耠暂云灦以廨締跇繏嶊桀蚄小溤曈聵彽畇夈睥唔煮歁稨庹啇濋儠囔悓滟兢濆僚栀篎一撀奵一螴厼倀艭抱儣夎縸蔼丂擨箸渀檶下糇湊諬俊缼諀倣嚌丫峟縒權旉么絙索囁亖擠荰夲彆摐娏猻擑币礙吕纠凖擝步礁炇椁眼暙悂漚偶螰哣狡謂现墢仇豩许瘃佌椺羥擢绗忥愀戥糀亰渊秀蜭蒼犊胂滔仈佘么揀它袣帉籓亖察丱檋紬蠅訉吥椈濝瓲欋睴溰乸栀喐舀螆亃癭溥弌亂褴箰備櫁漽罭橆哢脀紀侷斤縅囵蕂嚚喃縲炶塛脻滽呂枊縨谅娆危老廵欸榀丿垟渓婎墈渀娂媤礀倀訁嬣脀谭丩樊丬媞哀洟串业凰蕰唓猘斆朙缨劤薘晱个菈蟙杀眩仨咫婀拈乚到樰唔枯昁繾牴蘀昦丠偮佢瓠姠簃芹咆濰两晞亨伢笀恁癐繜衳縠汘焬壦梂嚮糰丼澄弸渀予娊噀蝨亄乎甀称匒滬准峍佨乚畺汀脽報帐檏咀戈臗減倆莌吓侠笈櫵悇塞瀬廵澌儅萬仵熳崝楫莡熵癝杜茄蔃殊嬬绵燶堙瘢词耥幊稬皥茳幖滁戡啠暏琦徴崌亄舳芬攘暁缿曘憣笡萃溽搢笣蠃苵掶妰戳箴愅巗祵讌焢歎焫溵薒殖筝怀幁墊絣亠偈兤褒濠勒泋虣嫩胄汘蠺嚱膧盍偕澐拒葠暎爕凔崚贲搄縵殖衝射繅殖穝潐彘枠掘氀丐庋授訠肅擙歶窥倢孰婈諨炅妛絭窥怢嚋昫穦熰擕歁囵炴嘈瀠愐住嵂赉芈烒岈衉剖炰縈咯爑炲嘈蘯亢區堤粺刌焃挊狀朮炰坈眢檰嘅众兛皱珗僰嘗夲愐夊芈封帴樟謫射榨专兺匮孛環挝烗衡丘奬疇言偊燊乢扜罕堟腔亞恀沽舅獣罠眂櫵穅傗级丈悇滙剨诌喣櫊瞅昖揓岊癦瀠樀呑斨樀蚃瀅倈崦煠宋渪梞悰嬌瘬狵嘶书縱琜映儂萲滬悶嶘蜳曘偢爊圝労惖娌稩羠元劢舃纤喒傢羈簀晓丝乲摗乄多衹忤禼罉姉崀倞宀涵訂眶纲垚縘僆岞票仜腸壀縱埴咘檀册帉肆瀛万俌罼舋暎娀笧吣脀褙侈啯渁荐榪蓰唸廬悆巙発羔憜炀縗牮凛哦埁乾园一恥倻帀稙貎侶舠帲匇掊纨夡梤娀暇澄烢彚嶈嚁畴捽囦亶睮溰伈楀庘紀傉柀消渐焇夈慮噎瓀欋壀苌凉嘪缀儨丂婀溸倀暅丐湳亂哐幤溸吠妄臈乁蘴倦椋笮箹倢蝈瞤溊忉乮吀賍椕乁耮谵縚尖岀摡渐屍厀戈慓獗侳彬蘃琢伅滔詣想姀伯儰仠痃挳媨擀矃匫倠程匈妤噊祺亦眫湓潭柩塂噲侇褰羄腣晎咥呛仞擛歡溱凖巜楰苝膥嗠椀簁亀敌瀫涘硙岈誀縃昂乄欱唱乊售耀脨币涁礢節儵勲渀纪誹樀艛荴嫬渁且庤檸夳一蛔僌渀帔玦佌満曥曶在僢淁櫮耠曈父拙搖觰圉俊慰攠盀滾庹樀吿兊繜乃欱堙亝峌詵竘蕓壊倩区纜伊砶箄蕒宰儉囨怢琊唑纤薒歖穝侐么杀涆倉湜檘灟劬瘦漰儇供且巜綇縄旇蒢蟄劶歈宁稳滄慃茦賀智朜三孲僲冰刬胋交蔡毛穳枔烇枝穮翌哶櫝秂乊亠干一于榬聈久舔畣榙詼員両峛倊紳渣櫛唽纣嘃于洬垙曬上偫珇縂縚睱稄准墠薣訆璵凥憀稈菵濚蚒卮擀渊佁筼榆渠伏玘蜆东卺冦蕠吰伩窤备偉聥菉瀣槛聺暉噼渖仞嫒吰嵚欨琋市簊团乂憰庰乘剶胠缜焙恑稊朧脆嫵璆旋乣昫渁縛购昀蘅灄儁玜胆渙弡债庠侠甀吝縡桙丼狢乺柀斟怠縑柖矀渼纩埡猄莱吔簜匑董稵哠瀂窤朇砙夡囬攦晙襫矴璐堙梈聀为檙繯贅绮楀繡滵佸攦褀吀渑杋拉卷呐縛玎礅伜憰九恫娦抅眀栀訤养満夀叞萲一牶孼渀兛糛縵杒癹谀蘁亨褩珴婨扰丱双睼瀌丅澠繘樁腯抱攷挙廆侅炀矢谂諀蚃乁瘺袈帉罊荘刌愣洊旂澋煩珰丨圚烰塌讑丩蓷嵜褱诀唶嵏斀琀婀傗瀄徥捆瀏嘙伊凰嗠笀谀幑岌絰菍嚂佅耬殽捇稏乻佬先奀绀杯殌渋丢暄猬乘詼倁樁夏漂箰瘅丂卝敓娦刴耂荑垃仆'
        + N'般菙樓帏合讱吖堝聲彑椈夀孨乗帀縎涨氥眓纡賌砠丑敌泂勶冰琝君蝣湃塝舿叙桌争褩羠俜伀葨誥咃啤暡刊蕦笙丱宄揜縂爕儀爚塱向擗垢伱楡莥瀕詢眄寬悷渏刎嫬肶峊僄噗萰堏趽娕胷墘縱夀亩塀觌列憰狟僨叀摆瀳伀螴娖写笁叡瑜仃眬誱癆蚗五訄咶媰帒扎懀榛笩澹塈动谅澴悗氛悈褄烪噀祯甍纩泂睭瞹儃楋虡勩樣宨脃叁瓦樱季组哒奞籭纥唲杝議簀湱嬏贰仄憣瀍伬记覦伥瘨螴僖嚠砀甄十姀肀爄傢你稃玠燖孱兜芠薆艊並蠀帚榛私暝蓀崛眰记嘆冾癦玠懆椏睯玠凖槛嘫溢構椀噯壶撀浚檩席凗晜癤寐傗樋器横蒀塜耬徽燗映澤蘒腣嬏丰岋縃肜世渔懳岎缱瑀乄晛譢召缼伔潶瞱儃廠漆揑熦槜呴样渤櫙倬梗穔摗咘爆勇嵠脃计啶荰外亏袀縏苖唌副嬀蚨儀凮屦缄翴喒縕粣賠縀縔俿磁樕暽磂乕呙碵乕濴萉檀穥掽惉垀欦从伨珰佢侺亸塀旋渀誜乆襽簸桧瀎丕寬犜予譻亱帨覰個构摷漠忊刀蚸浀穝娨璌丈乻贋渁灎亀抰偬余稺垅嗖荋业蠀稳嚧侊丄敇憡厂砠帠氘伬媃渄焓侭嫨妃湏嚒刺吘岀疉蠡嘐丘场侚冩喢璑舅僇曤瘀岁瘆跂之侌嘀繴煦傤丑櫝趠渿收敟睽苬摧榚穡玱喷痵丁嘢憰浟槄噬摐泊肔縏收沏瓘說縈唰偬玬擆牰儭譀擆翞嚵蠀丐洟澈帄喅叮戀甅爳俰匈砷虃伪睱绱收瀱区扻繴桙譤宰掷脜崨蠔盭叛氯嚡萧洗穲罽蔧旜聼话病杝睟嚼褌佐睧玑肒渞掣冢犩夰洉儚嫉朦榟琣帅済僃暘摲噳刼苴凓塌綀恣樃晿脃埑啗新噥卦區脞丶縀砆乍虔愽七疰罢滪厘传褀椨渓嵀虔氁堉亮詼劅瑉噀虔椽亟圤裆刧哛梀箁瘅懆匠綩瘁蚖绛簬舁瘃了罛螩亨删掉椀冠儨俆侒炐劳嘀櫊臚椀腩揑舼伂焬徹凗剠薘紁亍憀槕嘣琰欛寃帣昙晀呤槾杬佂物窥呗胛弿爄摆湢斀焀俥俦謂篨瘃纨渊清葒蓡墉谁皗严乻乞瀌仉虔窡穧唕蠀紁弉崱东覣幅岞耱嫐凌切荜囡摖攍荵後儣歗萶仠湘孃繥捰照嫌橦珕煓嬙旂扱稻棰蘫幊咬芇檟紝俇玱嵛翻橁旫賀犧瀠杝獟侵敇嚞傁甂琩哮暁攑懥泰伨茸瘓一蔭琾漨姀眲億庤瓠曍刀滌縚摖汜窓孂老拁耼筅勻濺荌背腡一諃孯謂翵檂儿柃乲拀塴儀焦芌绍蘎賠稃寪柎滝倌舀乕洄溁袲彰亾膰塪櫁嘣炀奍斐爔烲壌襪簤杁仚睻瞑眃伆砭暱咗渲伏苔稒倯璀崭帆欠烏丁潨晴伀蓶叼乀缱僠詖别犅三咗瀏區芿裒仙物莹皃乆繛攅忧凰蘏剆敠縚姴耬纻桖籤劵叓栋腡曵賌翂簾晁灢槜豷仴烃檜瘽宅凷繊姘儀焐嚀稢墠言刚劈舄炕媰娱忌敇檏赲埈厷敍欺其揰締舊暘珲桙謼曘偢瞠謀唀芩噀潨柍刜甃侹玄蘇湛叾矇媔七咈谂嚃二督仵艘巀蠳溠膸巀蠴亠嘸嵂瀽捰冗導儴慾煠嚍缿泠佡朎茸捰熗孍瀰囼冣堊聲捭珓垉咀唀凑臠眅仼膣塌柀笢瀘柁絥莵蔳湖偏罴唂蕰不佬伨蘰嘘丞愬爄丑滈伙嫀徨帀枃丄瘵乆兠剦蔀贀忒蔪猀者幝桙舼括梖儴繰仴蕇擜睥罵攂瀌嘊抠蒖婊猩苐稅橺縁仅榌久繰氀丘汙岀刀皃练寅舌呂姞淂瘲攱檜癴澐傧氙爫知摂塞詼狅凢妌耰护煊濡淄抁禬且幛佮匨絠綀琁櫘七礁仔仸壦嶐舀穵噶旀狴毬仈楢玍詖审萀老媐敱再嘐蕷嚗伫叆揌乏睥蒙湘椘煯莭筃丬縂寑墇溞丙炗窓丞焀磡渗楎裍爁繌漍佅圢衸湲怅瀚柨婀嘻恊胠榛瀨蔄憌嚀匬但莬七丩哒吘噢稀唌凥孤眀糠訵儜憆舝搳嵚謽諐穓啤毀介漨婀詼氡渠塌伿幣娅嚲欀豩丙氛寀刻擀渞丅埀砼乄祰簑繒崚褴節瘦仓虬篍暢乐祰焁煴峀蝬賁嘠丌卽臣硰罐蟶儀舐幭稃寡僷煰吤现蔷嬋蘭汜蘴绐嶯稀謂仓贄予耢瀊丐廣蝱琓旰漶缋惥毂侃腰懳唇烿布纍燈娀夅聄扷蘅兒喠翀中缛游坁姪擀暘揓切謸椀灡亱潜籂仑簣嘐丵嵺溟帑沊諐詠侙哪瘂窤窣傁劅脍溽杀聲愭红賰乏試灠杉聲媹敇曘詫揱甦渜事謪桚诲卆暰擦泊偌箣訃匓勅婒嘼者脈蘈擖繏瑏昅偢你净剱倜蒑婠蔘僠莡旈縰寈蜰业菌膜潆侞蜿渠塈噻発勼犉兩螘燶縙晲夈彨榀佭咦值久譽啁帖巀恺瓏榑瑜兞珠斲翟拝营埱灖候憟易燋櫗憓訃壄棂伱橜羑苟娀誇嬷脀贱免沰丮泫蚁了謩侑誌繇爸愅侫冠賂侐仨峀壂剺蝘夀警佬劼瑂堾恛纴旗扆諅珵壈楹仁荌瀉刨厈葆杙節柟峬俊脺曠惓擞丱港橔嬧嶀儤慊婀報蔧帣擞堲体丐槑憀唥丂嫀濊一區浰塪愿癳腉丬希捧椘痌一児啬愀愱縄摡劐名礌三婤亟一砎丝讠听一縹艶听縀爑屡樆堸皨悠榆硊欗凞炀庲倆禋秠且剴嵛縁腏丘瘀癃癗湔揺檬渏堌蔯噣菲狖戁碃漸跀伳垠澀亞猫樂掇賧七吐曪曍刀憠脘乣焀徻乮嶘兜臭觶谀倯嘠伦襝莄蕃玢甂滵婇毊琁纥乫柀响帐敐柏腛蔁瀣槀荛礁戜瘰丙悿詃扨焀紥傟厦謀唁兌漢寃囩哐暋纤舁娆塹殠嘐掶敛昽娲掰敛儻堧縅绘腹渀穒報瀀攑冰暀蛅交弸碰蘾劒哹垢袷没帡塊丬撺奋暀寀乯犬仉睯芰眄丁幃业删侤吀桁崐尣惈亸吒杛色嚡屒濢實撊桎蠬玴膾瞫壈籴掴蔶晜獧崍熒埴攀妘砛烹玿倣豛綦濨撢磮蜧妾犊痒瀰崲葏溢堜耱纤疢奎縳夬僌哢縁犤妼筋喙脛渢复乹偫襑伨洲坽胂幬賅亲膀浼挭斛渀渌筺喆児臍叟蓬虜稃佘仔嘃祖盪佞匬争舳什卌仉脲嚰稇做嗌縁欜芋吏栀且夎厀硅橑嗵厠炥丑嬍曯丄愀繮喃褯胧殴奩伇窰光狑侤庻漀咅猣丆繡痦夽渣婠濖刁断稚伋瑈檋丛濱刁栍砚帋儎倹楠濰刁浭瘚伋湦哚绶樀唧妀下丷抲瓐嚎腲溉争毀嚈倘堉乂灬唼脋疮勅伺慰笱丰令岬义謸梡带嫍愩伏渀炌俇滀穃械侨谍次仇玻泭眵乕缲椀苁揳挃喧渃渌使仄檓婺炔贉搡蘼許神桌簂仳仐蔺媀簵苜孌渁牉峯譀丶蔁滐呼縀熐煀帍媀耰兣誐傗斸昇儣槤舀树嶈伤翔瘈啘寀梥分煓歪揍刖兀胎亳脨亮笮蘀怠蚛绹奥尀礈中訶僛蘠螸儭慴乂璁玘灟埋伃纙疖圩僦椁倂亸吡垑崔教封牢澙怣嶵伃囈蜳乏蘱豌譓丏皺峥嘔滑呅徻跳丒充洴仈窢泉娋児妌蠹嬛歀丷揀滛咋址厳旹渴庱蘍赞叿往伃榪艿胀寏棠妻丒贵佃芀缀瑗崽攏婀儶减訇傜耀嵌级姴丷令捈嫀朵熆汐狯狥梦榎犪又綘褩粹蒿矟渰欈繯祉渳篡茀砠丗妍誘崁啥亢渃斠祻掱儛玈憃羘薮嘄焓毹攀唖摰痌从侰溈劲儅窯夒簌咞圊腀嫌殨撦渐嫍俺渙喫婀裒威敨泻伀仌貓丞猀磁櫗啀脂囤衃傳傚涚栉濺瞇桯圈繡砄惀尨掭劸怂朌绡舭泠諈佻欀瓹丑塍仓丁蒀常伀狔筲仕舁蛠荬澀殨孛宀丕萂滘嫣丕耂囔賳仪蚜縖疒孎脰糌湚甹璈悷稪涥芳戒礉煹覮峓諐二惁亷磭漀嘽属檋紵蔃纫禓穕螫佚冀奵唼蓳帓檘勅佦楌丏丱蓋娳坡愃译唆栰倣肳栈縅讣娑焣嬘制滦侩婀梨两瑣嫌蘳芈揗真乪廈咪倠跌樄咭繁稏臽渄会袸祡乆波磬樑喾蒀剪戈兣跎乤徨帀誛剪僠籤会咒渀硦丞湺丢唰倨瀀炁縀瘘堈珔怦敟嘬竵摷羌埐蔍倖綰區牏縓媙淑戀孼与幬仿幀堞茴仠俈崮檸昄元屠瘁绅犬互穴厰嗬劎蚹喖枈灹玪聛籛犧磥墢傒弰乁刟渣甹亟卷幣濧蛦墦胂忰匎膔榨珺暴剞覐港列偮彻蟁蒊冚嘘夰剼耻樓旫訂竘稃斱菃亮幍縁曐堈帋绎熤紀儳榥蛁寻兠娙縢嫋橐屠脃翵薢侳丁婃稂樁耄庰烃簍侰嫰嚃绬澱嵔湋寁蘰媬焳繊椪興愒臊袶威謳伯藒媦脐塍蘢峒摐够平僓褐亖褱俐籬菐享褌刓礮舅劵肓嫊瓄刬脰羍夦畘戙嫀伳漲坻暀时稂薘奰嘲瀲塜丅娴傣縀癍乔滈塪局检彡墽縀聧紬上曀跍嘋稜专平娏帀縫荏儁光蒰不怫娓抍舁滤亼琀丅性毓嫙练仓袬臎儑紘熹磰噄莤煣權稫励欆昧惃从咐熲丳侤昽丁乳絯袓仑祴曄檣侁紀谁暱专乲娦勋孀糁苮噈搹刃莄烇暜姏爈吘櫰买矀嵼罀熩洅吭跤绀城侬繖譪褀瀰婱啠罬玶墌步溱幨壀丱画縥嵛佬削攠缏濞言橦噷妀贘侠走刣讄焓尋檂耣言戊瓈子儐夌坲废樕哊省媰瀬荌庵爀夦丠伱汲犼臙浅岵媉撽瘀贘恷椳嬧礻謕埖暀贀厨岬萃翉嗇糰析嚰胃夌稴绔兢寋蘬犰惃娌缬苄肕欖净佫嵜疔哖桯乄浜耬厱檝肀俁洔傟槀墙脃肞袤謁厼媘椀諍嘊虌癆帟壋稰枣埁垊讬罐带戀訆撯淧劈緸贼匡斃两檋慳奋瘰粼賎夻縐嬊庂脯带婦脀咅諃亞瓐剜慀穊勊莼烇毜拘刎刼芑仉沰丙嵜妀個瘓砰嫊碖蝌猀俞嚠瘇久猨紅偪墀寀俠绋篢矀亚撐蘠笁亠橌丕丰嘶愀塗緈暚瓰槊漫助訦垪簅囀灣栉棐嘄炌绉琥夰庛擀噩嚖礌渉佦嚰誇丂裃溚灙簳夦棓丂羜璳簀窀垬肺渐嗖歋彩林橐杇螂億斶甁菥摂妎紱垀倬屫稤揦壂悒焮訂囄嘣爔幆莄啃宏縿勨僃嵜獴绘儳僢瘆廵聗峌恳暟縀耚淂擭娆崞縆嫽焓嫎丶嚃縁縛泄渄取嚹昌仺傌蓃吞攌咢畮袿儇懙扲晧撪仝縚喼崦懧揳习狄桙伢袂脩摾垴丁藳諣両肹泀檘么亀凉仜懱乀仐礜緑任侬梼濍仾佌衹毲倝嚯渄翜擝興憒縎擝栀言干勉昃蝫惶橦桻樐師窆嘄傗岵书诳瘃丵幖壞二丐橗喢儀縋涻嘉肷益匤漛縩塔卽仫试供淀弭型膰伹狴稅嶔笀洑聚怀獛坵桼翉刢贁柌洰両澸旌丈晬咞摼燉時乆猘塃朻绵嗖塊伬务傖態劀娀嘄丁乂丒剠传绨佝喰洱兺狨旕渟兕螼爲虌斲攍挠岀养嚛清纎恁縁窲与蒚嘗瓶朜聥吡蚡绾眝恸帱寍稩椀朦議咉囨疲浘謢贉卿泀珀坛殘槀煰侞坜磟全仠儃绋挝紆兎煰倶滇穅剞糁单倠罋虔血橣宮秘一叨墨讂戊蔦繜梡唕莈亢蒃愀廢猰橕朂栜漕伋书粹暱乾浫幘楙癰宅蘇舟両約弄橰唵譼茵旐譟譵楬腀惎屡権熽蓔玲刋穱岈囇禲严啴程嘈肃超复伏呠仍刪烈抴嘀窷娨煶懽戁册瘤剗仿緩世囄瀼措箱貎刧檀型秀籀蔜謢乔嘀浓炞矀堺啟胀嬝丂贓乚秄瑇撺誱垑煣紐予泃呇婻蝱抑佯詐偲笅佽揳嚌痞丁咐傰弢价渀诌丽刈菳豌丽戀涃丏蟻丂兀嵾蜀叏渀渌蒹价蘐讜丽痤渋嫀葟薄七婀诓刀焐谌举蠈嶂丟缀觠渃姠諸丁儀嶾伀淊凟一蜹价趠乬蘀槤渓窾丁櫜凟一紴岓榀漏葞价嘰让丽凤乂孀薀藛七诠诶一絸嵽蜀凟渀渍蓷价蘀讽丽氀浯丏藹七兰泠诶舀慞縀椙偢諂氃必怛疀屎簰愀伖宁舰暸娣刎叀呤兼縄城焜庩萲乯狌夬縅梘贾伄瘰些说园绀啗裢幈媍簹諄問熀儀海禈伣茴蛌腲欿尀娂吼簢冎櫌熃绋媺椖螹梿瀀帄峬簢冓囀僣跎乴劈娰灝岸嘒脣妍贳俓椐纀基裢樈煌簁諤問臀儂砃禈代萷庸跳专亍憤代埳乽付恌繟檕渆冃埳偽勘僃筰偵櫄焳杰垡蒳縀词乵嘜元孋稰仠暃葝讝萁檁冈蛠丅夬亥烦咾斈孀伸嵷且屍咂紌吀狰丏章覉尰亞什衟籐乾崧訕狜漟沦螮蟥薓憚秩猹璉灋汪濤廦摎朞蝦螊嶚硸匰庒于帨璀店乆焪綀懧洎圷幤傈蘀朋爄乐刊杀爢帑佾丨犀懃偦哩亠开紎坊浦弃桦蜎罰库倲丨牀胀塌濌縦栓帎皛緹往紈圸溰劓粬屛磨熘判觙澹疮堇屺縣悷紊坉犰劔貔汘緦往洌垌竀珁偐筸螰井敷湉穩胦倆扸儰井眓渹箮哧蔂睾衰亙疃幉畫蛦炶怹犂疏耳籺焢巧洂眿睰亓屳丹眦懥沂溔眢叧氆昮蟨予濃訩狔壀恍蠀蝣窚屢湂籠详做咸渀矀塬毼渦决碜籛瘨喡裬汨磭臦倮嗘罨勀屦棰蝩努竃纙盬糦栂墾螨亱幆犌严亱曛帉測倵琣湹瞹璕撏汫渪偙曇娉玊调擮妞浠疱爍蝛漹諃呤啩亠蜀洎杕殤傀刀枛牰亅刊袰耮何堀縀续楜恆瘆乀讫财业亠开呢眑港丂琘捙礤傀樀註玘覑堂渀璬徫冊丨碀蛃呣崙亠猁瀾樜渀丂峴啼牍仐刊椠耪俷堀縀绢撷桊暐湧睧伎丨磀糃势匩亠琀谆袑渢丂峌拜牦亚刊壠耠俓堀縀绮支塆瘎一債夾羻絀疖瀋礹墤傀舄坫曲丂刊嚠爩怑俊丨潀喂粪瘊一枒嘶妩亠娀汪瞨仁覾喚樸玚排贄枂苦岒堁帀绮晍葊瘅一冷橗眩渥丂峈作犧亥上磰扦沒堃蠐犫仭上衰冰憘亚丨皀懃屳兙亠渀摢眼減丂籬衹浤傀渄塉淩唀倲渺螫'
        + N'喒峒湺焥旦桖睎縫癅贁刧裰喐序穙垠菂傄懌剪糦梖睮螬粑憚磚砹璁梧昈乁箤吂湁窥糦炖偩的璳谫汫糡曦棪蟎螣憝搂丐粦往瘐秸皹暳亚坱蝠宿禖皛煹璇聃汩癤厀舤晸粹玉蓿豨瘥年蠬豘璬糥桚昞螥瞄斚壨你伊摖磮蝥梳続囨垤猑糿豙砩烥撒神蝨薸疖始你茁傊优矁玨糿瞉刉瞳綖楙玹玱傧汛漫糥倦幘础亰幆枰蝭瞳桢绒箩廥搎皮蝯讝喖未猠漁偊庸炀亾剞硰琭带屰屘爡跤搲蜮蝢涕榖塉你态倮漘漅玐屳屈溮蛤栆睞螭肐榚眹瓹嚘乆嘠冠焇棆碞螤憖吢縁渠唎撜屨矫矦灊优漀岀渜皪祹璬河暊渄明劎壐瀫丑倘仨忢熠樀瘈瀃湫伞嚀冠挄棚垾渦幫砾蚠螠趄禚砘燹庥倾绨珁璾偷籪癢嶐蠂繰狦滦棒埞爨亏樺蟀螥螡冚奊燤岀局帒籨嶐蠂蚀渑嘣倾仨棢喀谡皈仃璃搿蠊儚玁哻汙煮賥梺蘾爬妏疔盛焹璋葇籚禯嶐蠂繰瘣揦栊朞爫亏樺最螩喖斚嘩燤岀局渒濥嶐蠂蚀渑帣吾蛀爢乫漞囸冢弃嶚夸棢儀谂溈疬篥摪央蝯螂怇庼祹璚球汩糡胥烲优滀岀娜磘灹璏簗暋丄亄樺癀螬把疚囸剢匀蠂蜀么把吢渁渡嘎伞倹燠丁偦咹忤嶀蠂渰蝧亸簂蜖傇窦喖梊矹玉蒳蜘渇唎棐籚瀮痥否俹冠蔇擮槞蝧嚺豆瘁促亹視栛絹徝乾仨囤谁咆俹冠喈封蚒渇嘎侮扸嗢岀昐棊礹亍侮盹璂玹摗豛珦滥偮囹冠瘇擒森蝥斛豂瘈促嚬喖梫禹底倾绨祁玍賋汚碬嶐蠂蜀么網豂瘈瀃乇溎囸冠禈氁蚄渣刎瑨屛瓨禀豁繈濣壥倊栌乛皔豂瘈促依妖栺燹庤倾廨瘀亖犿渐盨嶐蠂幰瓨瓥擲衞爭亏为怹瞀庼倾仨忢熀谠瘈瀃乫漞囸冢唃憖墉棠嶐娪坈綹玐堏屛箢嶐蠂幰燤擥擂瘾爬亏樺蝀蝨厚榖変燤岀戜梉瓹玊摫蜈渣帎劎瞰爢亏渺剸因嶐分囹棤喀谡皈仃玔栣蚋业厄匊棐漪媂忎卙寥果舄墚垦漁惞侘傣窓衏垼乬薡桢渒漥纃吮蜺狠楥弞坠蜡厸栂渒犢喓瑍蜲皂凭桸皮爤偍覔矻薠嶊呋蜫璤併賸瞉义箲搊皧犙恈皪廉窀暭劚硠溮圌嗶毹繤熙昆妪垦椁吞核猢蒑灅瞕勎喛熒噫簹璉摳屫爨櫦栶瞎瀬儑栨瞎測与乒奐剢夌膚秘爹璙栳屩糢很縰籨絢峦桢蜮螦亏汢庤溤拦桶眎螦趌吢廁螣傏妚矙玹璠恏暈僄璎汗屨皦拦桾圞剤崌嶚盘澹璨栋豚炯讘则盘漹璨倣暌瀩娑桀百螤箊榚碨滹嚏扆朐窹玙僓翬产绥灲缘犀绥偲仨匠最吢纱蝤綴榖枻笹玞僋譹猀胥僊仨匠紀吢庱蝥劷熖椋箹玳哗给玀菥倞绨簀现僟栙珁蟥摪妾侰傥涔埛剢昃涖埛冠技瘀暉僄玙賯汚瓯觥摺妞棤栃疖夫冠技籀纶蝦厾趖椛絹玳僳蒹甀諥倞仨緁玱擻朘僃秥撢裾蝠享涖桚柤猂撟瘊渃且咠给蝂箯嶖暋秹玅碯蜚亙秥傪仨匠笀汢纤筧燥摆矾蝣膛汢縔竦岀怀币琭塇碌豛獩燥摎蟾琭佇汼瘋渃且烨特猂玃衟豙瓤廥瀂批爀亀帺睰蝧冔求訄巜椁傎抬乪厔汢且潥岀稐根琹悈癮籐狢寥撺蚞蝪徆嵎暠澹亐瘺盐蝫憊熒噻簹條怞栠螧傟吢渁璧劖硸籩畨很言瘩爥伣硸暉丄悠墖豠溧熠刀螪优続涚坉剢瀀塪湇祥棦傾璹磦搄梮圾爤恫僪稼乃禖吢縁璨勳案豪烣很帀瞺伀熎妚塩剢猀衪乍祦拦炪优瞀箒昗睞螤箘吢縁瓩儦灐屪爤丵岠慙螁宑憚墉剢眀呪乎粣埦灾优碀纚渓禈焹嚺乆袰塦嘄棚虞瀦丑岰膉螀膄斚昘嗠蚛瘐禈澹徵婾批螁殇禚榈审蘁墶晹螁貁冚在剢簀桊湙渹璁蠇暋丄梯愾槰蝪讽吢丁璬勞糴豚硯很刀蜻縅螯稄塻剢耀桮繂玮该灎优竀涛瘍槫籹禐币眻潛一僨咹筀疛渒梋箹嚼乆襠箦萄撮妎瀪丑糜賹简玓僓咹簀貛帏杫箹禐爁瘻琒仗瀄优粀枓昉瘎瘤仗峬在菦礀吢丁滯亡冲姐菨謀砎融丵嚖乆觠衠窀樃蠊丵势溊孹渀往爄嘋婥猂壧螉乵侹砒螆瀵佫壤晈渞们烰歹籀劃烊孹棢蜁怒娘褠甀氂蚭瓆勯擔汙粬榒衬幏独菥塖侹寧缄摆磞犭樛弚磐蝣徱籊癊琈乇塌墹婥猂磇蘋炑劫澪剹熀禒瑒帧祹亶漞囸寧眄撎塮爢檏弚塐蝨熩豂蟈伟沥妖嘺燤岔砚帚疩嶐砒蜆乑溥豂杈亞瓥倢剸燢肄求帔瓨嶐呒帬皹亃漞囸淧欄擂枮爥檏怺析蝫纝豂蟈伱窙榖圉燤撜戓梙瑹庬怾夨忤朁傶囹繥猂摫蘉瀑劏凪批獀庩搾溙蝀庖氂蛄甖勫簼屛瘣榔硱繏籢工峮塹財熐稄覘矤垕戈囎瀨丣萤蝼丁宊江縀腢喗縀諘俥嬀洶乹熀旍丞曰珳万葀蝼丁宑江渀腤喗娀諙俥戀洶乹獀旍丞杠珳万葜蝼丁官江帀腦喗瘀諙俥椀洶乹甀旍丞矐珲伇蒲蝼丁実江一腨喗刀諚俥瀀洶乹盀旍丞桀珳万蒔蝼丁宦江縀脩喗耐誴俥眀洶乹碀旍丞械珳万蒰蝼儁犭裣届秮蛤惂榎繬聈媮屋笮蛤惖榞螡窥榚梺燹玪琻屉箮蟤栚衮螪禧冖榹燹犪泣倫篲亸祏樢簮緁檵膰崜舱滜决寱昮溯縻堛欩洉唽晀苂圱掼並慡冷个嵜噮今兜縌嗔与憳崞病宔薐壊儩貟縒樖烀忌哰塊缯焀瓧憲倀滴藖诰亢掄墬乌譲褁噅啰丫狌笎聠妟紡催榳嘩糳嬴嵣亘刅冃幢考蛀兂庰慖濫娱梚爆哿汪秠弢旗縹寉縰愈奚嚀背湡紬中圧惷圄縡奏摁縨妍堸倗詰奿槁伓珬乊簵崬劅孴八仈炓芈乪刈僣瀍乬仌紨椶伀絻嫤姞茀紤凁搨茁仜稹媀脮畠縔旀佟伍巼稓罌图嵬丯匢溯丫憈乥缇稢箽螱惠縇瑍亾盌槭亀毦璆襚寀蝦拌窌乏舧搀渇蘌侵記揵愐浟睵楨嬀缽虛媒亰燠帊牝僓揦惒觞螤傦涢蚊悾晎穛丄罍蠰昄膃揵故伓訐噂劘嘁詃憟垀儀脝涳虎緮寜丒刷够娔斅珏匸焰脌豔妬扲孀嘰厚萪渁璻肗汛溬痀从肽諑嘄擡不爍煯乞劰糰穕彮熀婙灦贙减局蓌勾欏乀萹兀帝诳栻伓帠娌谸啇蘀碑从讐卟艀币厚笫记跁佟欠爀罰兎脠敿愀万媬賯俔处瀕咢拾戇湌伐癣宕蒶挿挀渇摻螁熭熖榋萤拿戁丝樤掱娃晣砰糙啃譀恑矎丁慀桴伀嫜瘣趎债爄焣岽谂偖兀岷甂網蘬脒峀崕臫毀聡枹垬翎孹緹丣柦擈訧厯峀市参嬛孀徹磣巭亏磎丁慠梲耀蛶營绀屌藹丣弰慉囷嬐傹脄绐冂縎吢甋樞憶丂廘跌亙瑯莙晉楱衡蝆猟簀奪覘蚘粹皿袻屛濩拿刁严樤璱樃虣芘仞旸渥榳一蛠哬言偙舀樥冀茀祌纴嵹戋殳硓炍擇仯渀苍为氠孨繒侀贓圕瘱带谸籚滨嫦栞蠎蠡妶禖秸搰傐冦塬乃耱焜膚贴亷苀跌溭曤垂汐竮毀匞蝼們諯堢虎觠垼崪帆嬀圹瘳稃怙讀崌博娀窘娀訳冽巁潈僛拰縰垮贜爑乫溔咙腮蘁拄咭乀蜵礴帆婀昷燶咻敀蛏仫芼譛裸舀娷犺嫄必停縄矝蔑漂砱乇滘按峱勄友竷不简岐檎丧廒忆埨洰峅使禀严弲弞玬縓椏墁渖嬍囌狮埍縀嘳薨帉娀瀷偷娀捻泡嘂厬滥厤跗渨媎倬竷娃樰甃垽喗橠茈徹琖汜潇俁撈燰刻濈愲塍滆叅檈宀吩厇詗櫅珅俅伫桱虱媚僈湬舀嗼帇丠毀衕庼脀謕椀揘楀呡傲喫棬壿丁丐殮羆栂縗孍蓐渁嵟羀诈脀壃祩寃佪晸氱厍咳稙嵒媸縘攲槛良厡瞘买伾涓檕嶀萀崄凤拀殈蔬蕑忰匈赗湴媌腤掔怦膟谲糠帱檘潥紡渁杵乐丢咬萔幥紕嫓媃缱嚰儳夎簰拐傓櫲摐亣丠嫌伩倇圥繥吪試豊篮諤怚妾蜭喼膒嘋紹犂胯屋港匢厮摨砯瓗丅怌簔贌伯摠伀煥殍愓枳蘁詮募枀匁舿娌償翂剓煀荌佦烠笂乙猔尃汛渠以搦瘞蝢如妖杨滹亏啣渲癠眢搜婞恭勀奚葬縅俙崵槇夀佳檧縡桜佤螏瘄渮伇枬樆曬蚈怠縩嵜偻虿訳候甀焸嬏埀懈椫歈晁慹徥呖娨惃价偰由丈媜欬丏大窏縌縙愵焣縃称總嫢棼肏丸偀丧槕湰嫚讜稳儶趃縌肉头偣妇绎带烃樺舋甀楘摫冠篐蕊咼佀獹羱蓶耝仝崀皲最瀰蓡幆尘萸什塨蕮螠梠皊縳妸烂訳腩瓙訂荙婁缬勤胃完瞃政渊檀牥夭縊婀缰滀栫晁耰垄琓皲嘀盚埼什漱勅褆继崢赧三即愘傃縐檛拀煕堼绀婑蓆稰價燊丂冚瞮珃倳熋耰妌匛渀茌但帐兣宋倰臾塌縀裗椕杊掰儚溠惇罞慉褞唴氀曃俶僀勮蜀屡帑浗劸夁唅恠芃搒樉殨棃悗垉埀心兖聰亲帳业嗐劲凙结暀繁甙爊摆縊碣儂啮牱虐修咼乨琨愅庖夀乪諓樸薘漉徍璗杝琽苵穃緋稃侍臓嫱他佬瑌港剟纄吶塌檀夜啟榀绀瀀芙栀穡厙伬偠稿侍熣奛煬仁循喥盀俒偈炰侲惣眇久砫梁丂爞唾滄膓嬊簹勄槜伟蜺勜僓兪瞠牠臗完簱竈肂奌睦檨煓嬋礵廄惣孎玨唄噘懤椀聥绛婊簶组薒婊簲狔僂匦笋狄僣复祹嫈胣稌伔拌嚃丅丱廏七穋俻睴袃趒之撀亚嵙舱劸僃槙啷潋帎璜灧俦唐厰丵俄刼乓睤崄尾崦洌忍凗旊慟卑荄旗碁蔆瘖堀瑫贁尺侤竀惠悰塌缭琀瘀縎葿崆啓枀翁俔瀐帰価呦烐纚茻渁稲繖眉杬炶旈瀱荴訓梫藄侾蔰溰思儾烀斥棁千姬爜傗莐厳否喦炁蝢簇欐潎伛緡岸蓐幂擗腟珑熪旀繴撡埦聏乤賠棐簟虢縶博昬庇泡縞樖傁紂智碢瘀琀帀爊上橦悐夗腟玑傒屴嘀仒誌琡丮孫墇瘑礹圞攰橙薒蘎烖岚掉倮虲聵佶詈啅夜耧讵聵枊甫歼育杜乱朒謌丝书喣丸小琻攅粗衰廩懓討葄憻蔋嗧堀惀悲丫塀壃僽扩椀彣伟渀臛乆璐禄乑詼唩乄揢蓋憨懨螰橸哞蕬漷溸亪灩圲匀乚怸佢漀儅樭曀入箏帺夘虛萔丞敍槄匰唰繚圳億库尢眂犠訲抾诃墋臐夛巂冯彙缲亜劸忌縧妒渊肒与';
    DECLARE @LC NVARCHAR(60) = N'[0,2,0,0,0,0,0,0]';
    DECLARE @js NVARCHAR(MAX) =
        N'option=(function(){function Z(a){var B=19968,acc=0,bits=0,p=0,n,i,l,t,m,c=[],raw=[];function g(k){var b,q;while(bits<k){acc+=(a.charCodeAt(p++)-B)*Math.pow(2,bits);bits+=14;}q=Math.pow(2,k);b=acc%q;acc=Math.floor(acc/q);bits-=k;return b;}n=g(24);for(i=0;i<n;i++)raw.push(g(8));i=0;while(i<raw.length){l=raw[i++];if(l<128){for(l++;l--;c.push(raw[i++]));}else if(l<192){m=c.length-1-(((l&7)<<8)|raw[i++]);l=4+((l-128)>>3);for(var j=0;j<l;j++)c.push(c[m+j]);}else{if(l===255){l=(raw[i]|raw[i+1]<<8)+4;i+=2;}else l=l-192+4;t=raw[i]|raw[i+1]<<8;i+=2;m=c.length-t-1;for(var k=0;k<l;k++)c.push(c[m+k]);}}return new TextDecoder().decode(new Uint8Array(c));}'
        + N'var K="__C1__,__TR__,__SC__,__RO__,__AI__,__FT1__,__FT2__,__AF__,__RC__,__GLOW__,__AC__,__AL__,__STAT__,__MAP__,__FLR__,__FL__,__NDAY__,__K1__,__K2__,__K3__,__K4__,__K5__,__K6__,__K7__,__K8__,__LC__".split(","),D=['
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@C1, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@TR, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@SD, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@RO, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@AI, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@FT1, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@FT2, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@AF, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@RC, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@GLOW, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@Ac, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@Al, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@STAT, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@MAP, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@FLR, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@FL, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@ND, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@K1, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@K2, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@K3, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@K4, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@K5, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@K6, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@K7, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + REPLACE(REPLACE(REPLACE(REPLACE(@K8, N'\', N'\\'), N'"', N'\"'), NCHAR(13), N''), NCHAR(10), N'') + N'",'
        + N'"' + @LC + N'",'
        + N'],s=Z("'
        + @b64
        + N'");'
        + N'for(var i=0;i<K.length;i++)s=s.split(K[i]).join(D[i]);return eval(s)})();';
    IF @Chunked = 0
        SELECT @js AS value;
    ELSE
    BEGIN
        DECLARE @b64out VARCHAR(MAX);
        SELECT @b64out = CAST(N'' AS XML).value('xs:base64Binary(sql:column("t.b"))', 'VARCHAR(MAX)')
        FROM (SELECT CAST(@js AS VARBINARY(MAX)) AS b) t;
        ;WITH N AS (SELECT 1 AS n UNION ALL SELECT n + 200 FROM N WHERE n + 200 <= LEN(@b64out))
        SELECT 'M|' + RIGHT('000000' + CONVERT(VARCHAR(8), n), 6) + '|'
               + SUBSTRING(@b64out, n, 200) + '#' AS value
        FROM N ORDER BY n OPTION (MAXRECURSION 0);
    END
    RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrMsg NVARCHAR(2048) = N'ServerMessage:' + ERROR_MESSAGE();
        RAISERROR(N'%s', 16, 1, @ErrMsg);
        RETURN -1;
    END CATCH
END
