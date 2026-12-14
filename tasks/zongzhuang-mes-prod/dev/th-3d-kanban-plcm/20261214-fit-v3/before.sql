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
            /* 按来源库分别取最新一条：m.src='JB' → 基板正式库；'TV' → 本库。
               ⚠️ 跨实例查询不能带谓词下推优化，12 条 SN 各 seek 一次可接受。 */
            SELECT TOP 1 x.temperature, x.humidity, x.StdTemperature, x.StdHumidity, x.RecordDate
            FROM (
                SELECT d2.temperature, d2.humidity, d2.StdTemperature, d2.StdHumidity, d2.RecordDate
                FROM [172.16.9.111].OrBitXIZC.dbo.TemperatureDeviceData d2
                WHERE m.src = 'JB' AND d2.SN = m.sn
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
            JOIN (SELECT TOP 24 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
                  FROM sys.all_objects) n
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
       先解压骨架 → 用 split/join 把 21 段库内数据拼回去 → eval 出 option 对象。
       LZ 编码：ctrl<128 = 字面量 (ctrl+1) 字节；
                ctrl>=128 = 匹配，长度 = ctrl-128+4（ctrl=255 时后跟 2 字节扩展长度），再跟 2 字节 (offset-1)。
       ⇒ 骨架明文（约 43 KB）不再逐次下发，返回串从 50,495 字符压到约 3.8 万。
    */
    DECLARE @b64 NVARCHAR(MAX) =
        CAST(N'眺瘁哰欜絩莹摣榝乣丢倀塊絻亨屢緢早棒坞衬袡禖蛻紻皚賓籉焮代倆予傀亸冎嘘簹玀壇嘈丂蠁尲予乀垸瀊渀蝀榛砒丁猀梄舀昱穹溂誨敢檘怠謽苔廗捏弹挵族恟謍菵渎世縌牔挑撆一勀厡刀菑玳樈穯毥瓶嚛瀬讈哆嘙茱激怇桓聣宽瓷欙朠澅摔嚚瀬膠昸瓹玴搛倨嚋縣勐愃杌稢芈咖朙乬丢罀專灦嫁瑆夈耢殥咆嚝瀬提喆侠挀毈搦堘耱绀儢娌耬拔僃妌茵溤侈乀蜱瀐丁尀暆舀兰复舱绐焢完縬媸蚣丅茀氀丁嬀嚊币児夎縱簀丁威縬犸噳丘脆媰元宋串乖渀濍乶縐愢复临佮帐嬎円丁僀叠一亪縀澍乀昐惃嬌伬倖幀塎欢廭檨唀猠庡肗檞艥埕哧欈脮翁咖堝瀢蚤擒樘匨喾癐丈瘜蟐吲晚兲徽摖欐縨芤愒屎蘶誤儒浌謩瀁渘椌椽柭咖椛瀺媌脳暌蘴纈唲檝祯瞕耣守蕢澄瑣夈睬掹捶朚癴勩惣浌刬亾幐朌瀶拑虳下脔徐吶晎稢濌吖槙偷掱甧婎儰丶纐槐絬矉蕃尖奝伺癰丶眀砝渍悂嵓蜹攂檘獳务亨冀艳珉蓦桙蝦纡厶敝倩僲潐嵛艛佭叓欋罛苔烅囈漴掑円湌倨渌愓婌掀昈怰晌琲狑昣丂缃垔兣偠堀囌兆孍瀳庰厷渍丼樄菓櫠唁廌惃屌稷令永亀蘱交倈一丸乮帐曙往戉崈澀仩怘渓奡吁媈焂媘罥琄帀婁蕦径呃忠一勄塘佀欳嚱愒牌僧刄儳厤倀篐焕藠唀苄烅椈瑥发伨兀欶嚱畂晜腮叁攦榙憂刀媘亀耱彴苘一怴伺瘀与缁勈嘙湀丷爀眓丆殁丄肸漀七丈僣湌傪戸圎螢誠劂熃媟瀸尓晨丄舅蛀具坌冀帄焠存蔵萄丐枀亁帀咘乀縲硄帆囀丹嵂昀乔芁币煀复缲谀丵櫠一勄唸佀獣徹瑗渜伲済冣湌俭樐瑣嫘乥並瘠举溑刅蕀渖佼蘈瓶減刵丄焃屠帀兞蘀乽瀃仄烣熤億玌蔦湘剸谈渼寁耬绐愲漎减帄厷濠栂圄撗椘測挠瓆杝睴厍僆櫈籡菍攲檙乩凶昐与縁劰丘什縮勀蘃丛焆澘慳富匱儊朐乨舂獭晃亪耄拐惃渌剻刀癃亪纇帓慐复蔱耀清叡堀慚一湌乲嘐呣尙佥壪幀寘瀸厙竨佀瀶櫝膃湍伀灘渠婁稷囌惃湍力嘀瘃丒舅侥珷柘嚃娀啀嚞伬敮蘀仹梁布琠枘舲砄縝最繢厌蘘佀琵嫝膖湘侻希熆晘蚀刃崸湀伺吤丢剡唀蟔摆枙籩侕譈滀偣嘌旣娌节渉挨渀亐娌搷欘熂嘈蔀桛箃戈怰嬎腡厈峸什猳枕瘣仯考守煣綠圃澔摓枙灣罴唲剡丅侸焘滀勜蘀昆伊蚇帒幘丁乮嗂虐丈萀尠市妀吸互昀仧玅一墸牁卒蘀昖件疆一慰憥嘀乢一濌丗嘀皃丏讀戂暙丁佮形皰両猽嚡层渮蛤怪妎蜥沸熒墋簹犲胣汋澮蟤恂禞蜦犹疒士籹犸士籈焮裤恚妮蜨確禒祋塈咆丂膐澡伀嫈皣丙耀蠘上媀覈丄慀崢唁剎縀瀌伓帀暣专妇丁兰櫢一终偘湀倆娴膧杖瀨膔朙狹炔交峘佀痥擂显滨下成昺溹冫丮湀琥忥屾亸伀亗妖壉僡儀摀眾漥下一虪丅昁栢僸乀殉氚丄澀涇刁蜠湣乷舰嗕泋衸绀疒娎蔬倅帊嬁縰溰呖綠唈嫨儃夌衲滄恈一匸兢湐囈瑢徕昃佐檆七愠蛢丁竘永乀蔵萀縆贠唀譼創懓浗筽廨伀薥熚褩皠刀泄屨照妃帀袰螮庠簎一瘁璫摳瘫丮袇戀汰絤嫦壶倨佀哧梺朎滦下刌砨焹玃戄屰窣囦蓮冨伀淥栮蚮岠匀禔瞺熹劘吒縰螣榒簎一瑁璿倿曨丝刄梖眞溠丢昔榞螥殔簎一笁璉硃蘹丂贄桦蛎熯为稌眘滹涃戃屰溠哦岢僨伀蒺妚塨耡儀搔秾熢亰戌祺湹梄娄褐螡冄仪瘀义嘀萒丞瘁璫倗盙与琅瓷豫犡瞃币椠螪箊簎一祁璝砛蘺丂蘄梶蘾熣亰嘐榘篹冄亊幀环蛥擂夈亀蓥惎媈什玘泗囨丬爁哢佨滀佡蠔渂蝀袧栖渄蝀斢蠆丅稣儀裬汘漮佉成梻糹円丮繀烬蟥搢夈亀藥衶啘乀熬栆币敠伀棈癘下猂撿癚丑猂墫瘘丗莌币墰蝮厾萎丅瞁玕哿蘻丂焃擖觞素刀疘杺紹禎布豰牢秥倎帙蟁傀趖瘺垡企催虨乵甁傖皉湀世栐丒妡倀斔曺御倀疔槹斠尀啞帐秹妄娇椠蝪劳剪帰畫緥瀒丌簁玭碯眚义撀刀变乀膷蠖渂蝀疲栖渄蝀斧蠆縅裣一屐垈渀仫樄矩裡一屌膘渀仫一曩从禀七佨漀仫蠐丂裠刀会蘀为沀訁岸一劘兾湀硬槥梎岸乀溗簚帎猀待冮瘀丅禄布僨渀仫栐丄裠一佺庰浗椬媉動奕瀲劰乸渀嘘氀一嫂稢犈刴糹亓淶幀穡糧墆亸匀觧擲圎蜢憻喊砉夈爢惫貙牡岐一堐夠刀摐汛爫殃一叐眣伀趘嘸伕猄峟籫潤僃樈籪漥亰樌睺狹箏娌楰螣冕客湐磹璽塣虊亰缂憚蘹侄琄哋汨燤为娐栻糹冯亊渰渫该倎丙螁溫綖虋乵缄搊禞熬何帄曫厠伀偢帐穮粅嘀豐爭咅嘁汐祬沁縁冨乀螻怆帴敠伀耄噙仗猂系噛仝猂烧嘙代誏刉柰澭偼娄眚洡伂衼器亟椁哎痉渀世耐丧妡一埲癀丑誀三叨燀偼娄禪洡伂撜噩亟焁桎痈乀薟聆丧厠刀埲癀下誀帉剨渀偼蠀清柣伆禔晈丗蜄摖盞滫下希暛灹羃帗豠瑯哥吺湟蝀薥栆渁漠丁搜僨亀秥擮剨亀滥咮叨焀乵嘌曹窹善娝囀蝫冴嫦繀点玌峋蘈佀巧撺夎熧乵戄栩厠伀佶縐潦粅嘀屐眦咅嘁豐湤沁縁啘什犊憖嘻亢甄吗籘漭剈嘌栘笹枃帉屰滢胥瀾帨畀侍乚昐丗瀁擂僨亀滥搾剨亀棥咲叨渀为娀瘶倦脎苜烅槙艮獍斦岙蔲簄一揀劂判跘丂伢乆湐晑睭玱昇倲脀耤七局誇刀愐灍丼蘘瓶楜穡暉战丂圶粊暠傽謂窱癧丆撉刭儠滋举帄兣池吀亖蚐傖王帀埸乀耷谠帉婂第垅摷榚缺簀人囡伀嫠蚃丈耀瀠伐檀嚡乄田倠丑溄浘渄引所臖毞缺勤儃栋蜺仈嗓渋忣帠萗岙儢囑惂没倊矚昀傜謁媱俨一刵乺縐婌溒一儰嘡伀囘圣丈耀倀市嬀刱侊帠娌匹倖昰丈缀吀市婀匵亊蘠丐澀昀叐桋紽潸嘢匥言堉佉洀庂乒痀熠且埰囈丅偼怪丁溟抈縌汗祡概一囘哅獼簗汚溬爩纼攲泏穥缙蓶檛褺翵擂暘宇一呠倠帀矌掳夗獳掱吶杝衤労痓湡丁厼昚什睴芤癗丌漀堝渃榄穵莱凓川歛勩甤晜籹室蘗丁瘈珐凲岝艛杵全一坰崾繱檙繡玡萶烏丵氐币塀匿个渀潎三蘸呒杛獭徹唷洟歛竩虵世瘀堙両欇脮厡攆洙襼篵璓堙楮苡懕嵏籴珐攇塙岆幑敀椞赥氌渀妀衹氀丌妠伀螔昢仼眅柬瓶堜薂橐儀桋總独准員尀纸瑖柛癴狭肶塊祬廴佨侀睛筵愕峗炃刁蓀烋丮舀晷乌漌拴惦州籥篤悂妙庂戴嗀娟紩勈噸渀丝娀瘆万焀氉渉螡吀濤啂杋稬砉帎檁紬犱凗捠愁扊螱乳眃暰凖斠吀溰臗敖爬态縀柂缽玔惃嵝缭玔易厯嬓伅臕旗位譁叵律譒譼剥抓墀一拀傠堀譼情徐譎譼爕渑且蘌臔嚖憂刋倠湋丈渄嘋璠伈奞蘐倨枀刋优渀僛谀庍蕠倂烺癀丆梀刋怠湗乼昸茤揓褽篵敳榚絤蟝昂东謂缘癴七尃曵狤冡倀孈臔璡吗乞瘀丨伃蜙冴舡企罼瘆乳洄玱准渎丅稄炲憠威杼燖愑浛玱取旋噮伦纰旖武俱胃檗椽杵剈一乺伎潀崞籟諭薥壊洩蟉攂櫝癨労炓囡儀侬璒減佂倌丆樁譳筼噆厲洂犉蘂些洈寁厷敌謽卌枨什洨玙嘲下眃莑傳唠伀苄瘕三眢螑懓垌洦徥懆族睮坼获桗筤苄懕幓楐筽菖济乽劺蘐丯謄坼憷澟伥搀且传吀剆渠弓丽丒帰摐浟瀙乀楀蚀嘈痨偀瑴犘甶桑睮俑蘸卅琦庠臇垙瘦莜敃夊豴柔偢歊伽幆纐檛耨仵熳崜剹婎渰壜眫搄帷婀丱寚买槊蜽坭揗湊兽昈聢溛军昄偢妠倅苴臓几一劸俘偄琩諵憶椙獳暁襨一呯仢嘀仪琈犘僦杝艳媡仸一丮爊乡洟瀢犤疂淠企玼癲丐暀清刨満乻怐万蠣七侈縘一也啚一炏丢簐不旁礫嚤瘶丙溉渀莰敗繛獴惂燛丗剈揓峊潍濑惦晛籸侄唇汛伨寒渠塘倭乚帐榚撊昀几導琰庘癆丳謀蠅渌冤丁勼唈満勁爈熢湈抆吸帏巀吨偞帐婞玈市疐塌蠩气渑賠匁乮渐垉薈爀全一匫个虠伮省劤褸乀護吀幍奄萱誤悂奝睧窰凖奎硧叜罈什米构昆匶謎寬疗毎紬枙玖棎穽塈两岡儂芄燓溙偒袄东腡刁荌脃拎嚓娇茰壊天咦縀渔侩耔丏匢儀檨肷溚偓屐帩尡倁否縀潏三尘丁张攀咂癠乧趆丅儐嫠一暰梨澀丙嘀昃丆蚙戆亸澀丕萤渄箠匁乲瘠七砈珜熲垙瘦瞘偈傀籥玠僂妞絳忉虷侘稁澔螸溆令舄呒偡一埴滈亀譖寠攨佀缾滼薂漖不興愒潗丳済厷潌丌爈僲澊丢爘冢夌譗忠箹潁乵稐荢媋偽插縐妜箂蘣兙渀刷艌傗櫋紮珉摶泏穽蟌唲晛腢码渀熧伂暘瘂亂漀瀐渜穠伅茴易伟瞀刊書一呍彦繀嵐稰叨莨侁證竀劓描榄丁劐洡伆荐嘓伃漡安悇奓楗茥肕挎蠼暙炂嵞穔茌抓浊籯徤嗆堟咀渀燐暈獤坽炲渜什砌亞擀暀嘀提廏薁丅删氡伂爒嘠丹溃嘀储乃籂栀一壡丌伈侈亂祯殕賘乂籂簔一殢丕伈澨滀丌値佘吡伀丶帀溟喽舄吳几匁朘灢妑偷慒瘀侅蜀堀渴淠伀翰嘗卽嶅一璘滁侇稄刵焠儃徤悖湟櫾縔惄嵖缭射丞愀憀嘝嬨一利仺昰丸威卵剨伀琦犠燕吡企茰嘕乥會苹愃唠嘄伂蘐乞嘀谙縃峀瘨欠尨渀勗蘄儃瞠伀曌蘃丙嘀栝渊斡圀狴悕櫟献殑呖嶠伂凮渀漓嘪簼帤櫠一匼狈漀剀簘帀映伀勬嘒丄綀万枘仆謡諴昄亜脁勘亨亀詼圹澸滁两爔旒枚尨名帆垀刦嬂噐佂堀砉严檁药徹虖三紀栔渂夁譄竀剃漏丏稄剃皡搀茜狣櫋睬掍傆墑穊庠悴塌堪窥昳为妇帏僐救唽态縈珠倊罀剒徠刃芐唃椊斂明挀娏帻廱療丘帆窭傒擉乐僲渐垉咀娠仈兀眮徹呖懞癦嚈萧嚗璀刅艐滖业舀蘕丈讀戁攰椙絒柝洈湈劉栀縇枀匽卭冈佀瘫篐愒湊圶昌灦嚉瞄嘀怠嵏窀縎瓰嘙籦螼吶桛祣报亘亀猨亥肈侀絲莽捆樚庂娐仈乀結栕丝技澀戠掠晏舨亹尨乇腥蠡不撀沈刃磸丁伷塲渀渖仁谈幞傠儀厐敆潘侜刔凗峌話气丁庡一忄晈一偪仺蘀丆椐菅熵垚砦暹吗歛瑥嚘春亁褂矡瘳丄涀亀斐儡倀苄傥榡儇媸薗潊下怀繷夁潮掵熦妚咀一痐羠倉儎噐亪冀刃嘈劀譋篤挅夗譑蚼攥旛樨箑炒你嘀誐惢氙煥窡蘔亩瀀萈溬所琦谀纨壃楑苅炵旈礢窀茒媖九壞湐槝物亁虣佄挀簁且搀劀渀啀嵝褰忐臇牒喫帔蕇壊挩簉渎噢倀彬畇殠三捠俙渀坼倐縇杀譴亠暉亂睕京暉侂睕誤儢椋芓一玀嬤一占先俀艩囵倢榋佴旆縀渜仝娌啇抏庄七唰舠倀蔂一澝叵嘤莵欜籝菠呒滝乙怘渁求稭珑熲欜簼俑戨仁譴忈瘇丘檂一樨渀剾而个擀岀嘆提桏抁爬稸滀丙稜疇李穴矤朣丯笃苠旗冠丂寤珈渀傷氀翎婉穝徤熦棈扢侥舧嚙蠬滩冃櫋穩螕畆噎稰螤敦櫚灩掱嘆七厁丆膠豢丛咎瘡劭耇终產嬎穽谄乎岀炃嚍蓘渇狂耀聄曠删縲虑嗵脄绌愒渎涌栄偌蔢倒珴胂窢一櫠夘乀虔吅下局羕嘂嚨渀嘔瘄瀣尡儒巶帲晙腦砀俈纠丒屆嘁嚸猇忡列桛籧谁缰几倀捘唦亠両徰佸乀欷搁縉揣圃灞蘠刬檔不啀攢七宔菈渀凛而丵杀檋刍幸乁譪堄渂夀罳瀁帀媃穝玈燖檈浭窉瑢湚丷娄攗匡七厰燸潃丗瀀伩塠丒丒瘠侮它穅蝈湀圓谈渖嘢伀坬瘧令脀聑丁牠七俢縀溛僺听縨桀稩宄侈炀兯爌傖樋羑娀攰夊彨仆縀渜廞吔乡椀征娘筙乀癲簡丑夁衺拔晓亊缅媰畖櫜碂乓賈漇僛訠烖复衹菀膂藠匂莄蓲婊刲妎亐奚祰廌烃岜堳妞漠擛舵荴胇榛絭寕著殛聥滩滈偀癁翐倒夌睢报倸什絭揙蟆丈紂忕盧丈缀堐市藠愆乾瘀井抃戜俈佄獳莱懓澏唶爀暂丆瘉羰啂律楎瞙昦偕榅一敠池伋暘皒初岈一狀畠唂现懖婋洬厥瘘一佟吢帑崚率戀蒸渃得倠丆瓠丑侤苸俁硦纥撖族乩俺丐桛掀稧噈激丳吀休舠刑僎一濋怬專丌篠匈乒縐槙亁昁匈滀丐渴瑢多睴苬旗浊睽亠缈丁吩卾蘱丈徆帢瑠多葥萩与娠唓儦瘀丮漂缘昴匣墉蘄帘狀仸縌儃洟宁判欸伅謽维咖懡一俦滰檞猽柙恢殙舮垅摷欙墇帀胠旗聺堅縈沀瑲媘淨渀眻希怗嵏讇劑灠湉且蘤摲欙聚皥攧濏与渀昒乿漂埨虗东瘂现嘆厾満刁膠渞乡瘈疣渜估栜庰曡上建曰佁蘅彭菗李溁渳呠旛礢翐瑒溋冇舔怓夌籥琈丸嵀垂与呐粡吉叢嘀傂嶁刨帘什譲團嘅且眃澙攢嚡包冾砰亻耂抱瘆于各笱故牗僱耴帧櫠伂菐蚅不稀耠罄悠一瞂噠只椀搁渏敁舽珵炂溜' AS NVARCHAR(MAX))
        + N'嚱咘专信戏慶渀渙勝帀均伴蠂曩晳俬茈终疒李缭廔襘乁蘱谘瀺箣匇愺蚰优矿渂帘浀倩取昰刈蜀倅仧枂耽务愳夊典諂皰坺炊溜耘焃瑻嘀昃哋爀搕丄蚦欥会縀澙乆糘済歀缽尘佟曀蒕幤褸乁琦簬乿吢丙孬僸伂譮竀擣喣丙侸忨溆傓吔亀榀沂娠冸瀂世瀀溁溠企毬昷傧床丟瓀娤儕现僂牚丯爀蜦下眂芥暇呢榆剥緸滅橕舀晇亃窂上倐巠儚佪瘡凨嶃刀傐濋丠合帙嚠倀个虐丄璉戀棈湀丩萔一呢堀佚噐乴梂戁仨灀丛堼布讠唁从蘐七殊嘀傐杋了丄琠両丁刮癀乀肕嘁嗀娟満帖厹湀忝昄叓晢倀幒映俆謁侔玨潀咜簰繩惠伐莤蚓侸舅苽焒欎厂噀伸満噈栈乆儠丈廼爈乄歩簅徳夀佯乚渐垉薄剂撐渗樼縬搒椏脮译攦柘乥楆仐桑繳厱喖桓艳务儂椠儊竀唃潏嶏一癇公瘏勵厶敜蜬滵胦旗煥圝坸乇牉堁下汀简戞澈乄琦倔渙夡伒菤瘥丑焂暱暗丅稁弄瘸乄歹吁游夀譟怀績嵀謽挄肘溄悂谈一峆詩諀肃嵘癢猄炒構潰玍敆嵞蠱佼佈渀斨琐弔汀丩剎丠岙啧亚庀岝譶苴蒓堏亍嘁啐曋窈万愀冡倀啺蘠乳蜅苵燓巜璀刁摠溊瞵栔縉垀瘦垌翨一偸徂縁漘儉渀癇匘焀吝丯氀羇刋炐竎于唘丈夂籨径畇堜偻榊縐浘覃噥璐堙犀乊疐疡丒灶蘰哩蔁狵詸丁乹倪帐巚皀抾瑠曙瀴仨梈滀筲到瀣嚎蘣厔煆朘褢簨渆菠丅叜牸七但个蘐傚稔嚹瑗檙腥玡擔杛睤待呗汛帿乒丠塊区乚丠塊命密瘀僺纅乸咐萠丛提蔸漀三尔丷桀榆昗擠椏耬狵瞆仈紀耉俣晀咂嘀脈一嵲嫂渰擜歰耭帲忡匐苴凓巚佯亊癠凪技娀灠堉佡乚昐匷紅暙搒泊掀嘚午亀譹抠宨渄儮爌玲敛璀刼眸丂噹稚渀濙丩丈蓵澜丬蠐漉流蘬勵焣漊嶠稐儒峎兯呪癰刈撁嘝怨佂籦菠薂渋圧昔惦奞耱琌互氀沋婃旐夊彡伞癰刚蜁励勨満乊倀帟榠崂俺一犌乍丐旓峊幩嚊圀丅瘂皤癓丅炀昈瀸傀癟翐哂桋簬媱蘷劥謀怀倡跡倅然昁乶琀谁漧倠倀维炶倠伀纤虂万舂侽瘗万舅侽懗壚喁昀俈湀蒲蠄币偠嘀拴胦奝筬箸蘲七皆戀萠欛絴厵傘満上谀侧奁筩篌噂丄眂嚰虧丮蔀谉席夀偩僦渀湛亹縄攲狠倂苴擣皠倀仼熣倠儀嚰燗溛乯簐渍朁穥徕呗滈丕怄丈孠伀啊虀哕傀娝伨俀眽媵烗塜倬伺幐杏脫蚱蘖主稁劭又渂主师哷湜买蠈帏愠唊莬疳歘穩枑耈澂坴且爕当慌尅繟桁褽厉萶柚瞁橞椸佂漬玹擖渘丷倀两匡丣拢帱欚獬瀁縀柀睲侑乸什佸珡瘖固蜀瀑渀瞠世媪嘂叮犂嘒篘澅労谈縀倣唛殚嘰呟殂丈儁栋總暰凖夌譸竀喃椏莄丏喀譡刃莐蓃氖岀暉葐朖舮殅嘖僿漢玜啂檚蕯蚁葖嘝聅诉唦嚊諧擪椎蝤貛薒四嚈伫亲映儍茆仵肇塙主探帢嵏伽乢蘐嘝蜍檡僆夙籥匌悓夊卵燚币潚爣怜仐嚀妀嘅甀夈简瘆冡妙穸诐甆朎蜮皱冧夌癣羥瑆杜衮寔凘湇喘舐吓柊伮卢庀夊譭竀哓曏殄七擐謠伒乮嘠丙洆媡掶敛丬佢嘀丕爆檹僇妙全訢渁湘义琀渙塀萬簅帀畠倁纤戒儠伀咆昀嗇媀帀勈了瑩溡峸伀褩莉搣聠东侼券一剶个帠嵐剁个縠嵚八个嘐丝愁廵豸俅瀻佭珓垉丨业晀啲檀刂惀源丗栀一咠伋仴易丄誀刬俸潀伉昘凕峌詖徬巈一剖啪繀嵕楫卙櫸漀曠樀昵吷攀砩徍慁總苬燄匠刀伖帀漓久娄燔吠唀荬菔廎琦弌孈丆儨並嘀嗣墆刀肠渔曂娀蘕吮省劰僸佀蝳垵哶減癑昔灢嵌謽吠币匡丂溠佘渀乇舀嘃丒誀娓璐堙其亚丠洟卢並癀主嚆东豨么詺吐丂峀碀劏娈侀證濜萢沖讉切肐溎刱爀瘔乽圀萁庂垀儦徊虰丄稀簀个桀溃亇犐涠候蘎丱峌詔栐帉峀剔侪溠嵐癯篘捅塗倻怙丄嵀纃樑伨亀縿櫨付伀礩翈璒櫠倂侦渀澐乩昘凔峌詆弄咘一剆侦亠嵓癯笄扥塗娻琹縆务倀仼膣兡倀侦嘐亴瞂丁狀桡刀荤脃摎历三厐桡堀茠哳棊杛獵冲溒亣砤丆勢倀仼冣冢刀窤咂怋窂稁儨澀专堄渃冡刀窤呢桋熃嘍堈佀睈埴悷漏俔縌蒂嵊莄娅烀壙刽剞庀噟籧诐哶欛犀両咐傡吀暘怢欚筥态帺勡堀庸攧柚獧翉嗇潊专舄哳怠倄丮帐塊肄嘹撐够羂稗冠夛佃朹舕岔穥耄乡桄畮挵敆岘譳蛭莶孍潝萐翊楀牯俕灈溇万蘔呒樞聯氁仹堀床帀臑塚般媹擴樛腯垕擴檘譤莬蘇仨墇嘁怨丄倿业溠柎絬厉哆栕腩堑潹诡儎螼戲瀌赔堈绛旂兟諅叵桋洽彽瘅堁脁勵彸压暞視昨畹玐谿豘禦峥擆蟎蝭熍蠂聿嘠挭搔曎蝣語薖枸畹玛萳籛盧姥梾倈刀羡禖枘瘹玩氯豚濧姥倢挸之覉倚渂盅玝搣籚獨埥擎蠎蝬抉喖槊瀹咇亂彠炩哥擆桎蝠貇妖栊濹玠炏籚犡溆昀硡蝭誄斖棪澹玊肓汘礡珥摒癎澧丠刜梙煹玣塋蘋丯开簆丌爁玈堻器丈崇擶蚾蝫厑谂帋燀交儮湀瓣嫥栶倈俀徎疖榸燹亙僾帐篣妀布蛀蝫枊倚縂焁玤氣汘祣趀刂蛀渢介稐昸瀹咥亂湰簢哥摊囎渠亿瘄埸胠刀栤籙穡溆樀嚐蝣沄禖坈締伀堠蘋串唄撪噎湯丠興胅減亏訑菴夗乡瑎市瀒痝耄炷欀蝲搁溴佥同穾噲丅謄厍蕆湘祠舀嘷丐掊刉潨滅搬尨罣慠圀曞晱专咑乆蒀囡伐坶昑侤稉仵决崛落绬晆伐簌廵炷孋猫纩烶峍嶃婉赘溁覎吐庻婅脺绐斒岌穮埠膣完稶埤熣浛墇婰蜨灂橭琬凒菠塀羺噡仴檈庮呸三噛搒癑儎缅绐疒欎梄乕慠婡崌倲噀姴缂荴蘇妓悅婳俨亀衸仐姘亃祴勄焨元瀺熘梛粹皦憈昸嚊薄干萰曌牣萍脅篣东仈艸狏檷堔帇緢伀狤裓丯耀豐渋婀茲倨希籀亿儂帀繉亾瀜僡枀岂昉熸亃譬宔盈丅剬塾一潛咮氈僞摀溈亷冨义睛封倨淠划今瘀丄溈昴唈一剸识嘀仚讀一敀簠伍护瘆仚膃刿挈伀譥纥蓂匡伀剦丐浛趆亪廨滂掕舐摓夊卬獦帀渚狁琌恬曠儔斦丢椋儩丶繠桖譝箰蒕信丁垐幸渀它合万巀喃爀猘渃亓倨三泀媃橆憠巙蠱苀嗗砠休蟐癒丌謃抄僆灤刀殞療割讁渀券丌婧蓢瘠凄猂篵蘃剰簀尉伜椀沀娵弨佄稽纥喂渊俎爀昦冋稁殸勨一坵冞丑榋薄嘐欈一噴啂蘠偨謄篐撕濗憣蠈一榀蒃剺掰滚沦娀蘗冐覂嘀湨丄关嘊縀準粣栀伨娀螀丕乨滀乲刐憳崚偳侮縰桖詝倀令垠儀莤傕渋丅蘄哳癠倩乂蘐丐漊亱僇多穹羘喂澡儯荬情炝仃倈縅孠上仄嚈刀耿什膣嬌脫囌患姚脨亵弘七內绞嘒勩猊纭烶岌祥莰傂楠堀嚴炗椊瘯莼攢湊婫搄丄膡伀彬蘆丱甄佭揓濗膟娀癆乩稁垸掸伀譳瞸蓢豠舂抸傣媊猪溭僒壝睬蚨傶媊航抵患壙破莰撒墊祳媠患奙筴盌蓂桊砩媠炧滛簶戀蘧丩莇丁肐杠倱菌愒袠一亖冀嵚豩諀撓婋眺犱懗多警箤儒氋眽嚭臃巜祩盈攳婋漬勵憳崘舽勬肶塊議讄兂漋乞娜傆擙歨庱蘆単爂杭嘆丁蘈罵攂夊癣侜侈渀捰縄呲吠一垜侈潀暅丄敒糠倏莌玳楠呀媈憂存罡萄舝暁耰嫐煣夈粂伃瀘予蘵什挘丐佭亶瘀廟焅侘吓嫌薁指瑠宙蕢厐僘湀去春瑆晘舷芈烅湘中氀扊囁漴囍愃畠十拔焖婌乣亶嘐下蜉宄慃媌欢暱嘗下亀弗怰娘父堁市嚁漣嫡儣朠伀呂蘄废蜀蠀縀緡企巾噁伾眀瀁乏廠堃媈畖旜艴纉摒潊蓡战傇妛艴亱耈仁耵芤瘗付羂嘍僘一屨亶一獚中舀蛦世笈翑煒尌蘬諀僘熀乛舄蒆奢圀墺癡壳訇仄燳娈礢氀总壀坴噞蘱剘誀刊暈三偮奖瘃井猄仵憳澙刕戀晖伅瘆莰蕃杖九濪乢崛瑩溘咒殠倄螰哣狠倄维悖唡儂螤蓣渏串瘔掳多歮損弞杁瀨綐夋亠嘀棰屋箯眢媰嘅仲搀态一揀宁帏埨一噍熒湀夛穳俈塸渆檭刨臖毖紨庹敇夊喁一璀俠一宴仸亀癭溥弈丂伴爾瘐夾謃箄哅灡丛勌薸湆乞且燗欈火氀丸椃簫窥蔳堏癤澘唂槠丁攒渑嵜憀刓蓠渏聧瘀蘃伃簂滽嘂媤礀倀丁燠临串乀柋縨亱偸亀詬俱蒸乃赬萀缽征虩徕悆塌螀樅琘渊愞萀繙杀眩曨咨一嘱桒縁渐扰簠彦豠儀菌玳減傁蘀嘆亖簀谁縢榀笮価噸渉丗砄习传一垴么渀卲射冧焂翥栲嚮螨亊胮布湘专丄嚈亠儀倐屚渡专一蘧劫褅羠腃栎撀帄啸亀譹双丨乁耽栁渀歀紽栁渀曀漽栁一楂蔽犡傗暋刽晢仁残總曬臇據歨曭噇乗伙仵炷夝譍记呣嚊腨坽悲夐睬嫨掵湐噠昔燇垘符們漏嫀礴各幗暁缿曘冣笠儅诘炂湘厴瘈懗減廰艘懓擛欰拽肷姘蠲篔搲堋楹菙僕匠刀皤萲堋犀嘀付劀蘻芡胄曞衸缌搲岞空矈关捡倃澐勒葠企杢幐嵒詨諈昃乕椃菙冥拠刁杬受挋掄一蒀占一丞丐庋掁渀台柊葛獵炲済嘵瘱右榊笮玽炲奈礢琌縁峂楖茅燕壐渢嚀噂匽謈謤怣奋蠢欤潘乀瀫谀剪塁瀫誀噲上戀瀉縂妡儂仄傣渕妤稙怢嚉稩作又伀兛皱珗僠众儲帠塌伬俒蘐偙縂芭蘃习宇三疠惠吃衖蘁倞莕噢琸潁抱同亞壠堉炎帡嵏匽溶昃万窒丧劐斢丅佘穘乀譩怀耇繡刜菌唃杊皀帍蔰沏脨琁繚宀睝仨戸渃丈縄瓲叡一廜佸乀欷琁縬宀萮庨塸侀缫绐撂桏暀与狨乎眽琁縠媂褶箠琒嫏萹暘昂俊椌苁惕奘縱纤咂嬏悁娀慀夊佹个映丌礀簀渁氀耨搁剙栁蜬狩虇垮垅丯永丈吶摾縀溛凊砈溙椁蘬滩肶渍丷稀嘂慕稃澐攢廠倄澐擲俠一偎縁爜暎恀渁堀蠩栔币堀嘩并一澕沆怀绫峁癤讔喣杊融丄潸激丛萤专哠倀谦盱丣抐嘀悀岊撅一囨潀亍嘀囄俐炀丕常乁舮谑幣夀关乆帀潛呑瀀乏嚁畴捽嘖侶簀瀁縊枀瀨徴伈什睳檰蘖万蘄囁烂溛儓縈僦渝脊耐乓嘡一盄倈一圱亂帀溛乁娀噇丈笀吱丄嘠一盄倈煀乁蘴倦椋笮箹倢蝈瞤床俈澀企昀蛄仗厀刄烠湜厯稄内憠儀世渐屍厀嘀慐敍膂刖厰渍事搌一孀殁圹諸渒始威蘓一疂伳檨丁兛禦癔悼瀈嚰粒漨篨傚犨低厶疦眉済唜丐憳崘伶疞噐两縎绵掶敘瘬仵凷擜欷栁徽嵀乛丮亀敌瀫涘硙岈誀七僀剠伀苄曕伨檆一焠唢匀埸傲擜嘳乎癀上妃娓蔀嬖孝愺嘀丅眀簀幌夣一仔僉一丵亲渀灟唿丄厷蝠儂件瘀侤妁刀蟸俎焢枌瑃杍佡疾瘐乜蔀耄丕砠倿丮丐巜悀丛繘乃欱堁幭娂茻曱憳壝眫蠀帤偠别盘萒歊蒃娤熠嚈儩乆幀夊楹俕翨乂歵氁恛瓠吉埐蔦嚗漫堅帬俠伄豦丐巜綀东團予縴彴榘渋俔昐儳婋伸佂帥塍丢裺晡坤耀者湛渡债撊噢匘耎殽唷杋究柘哦櫋絬搁写梠丒渨刘渀丣砀怛形匀更瑧洛噼乆縐傎技娈珰榙啳珆渂湓濳訄瑥熠丩垬攘上乫珆縒崚碀戀攸上偫显蘀丄掀勭懐澏乄昌呧塛侀刁菰瀚亁爐臖林偩俎渀渞叩昀嘷塆省柬偈偀聥菉瀣槛聺媉牘亁謻丩寨湀婟渄凖湡搫琊市濊仢倄丁曠伀澌昆万簄揌蕆湓挃怉湊殂獩寝臗栘洮侍溨丅乮誶渃渕专各縐柀穩侜倘満侎瘀瘀乁甀吁湱柀詩瀄七信丁宜罸湁且稄摵塠刏个湠旋穥匵唆剢一儂蘀埮傃噮怠泊玂戁倘僀瀻揉萖峚塽枤悆咠儀纚渡槜佰覾帰晛議氄縁攠一们优伀献宅璆謡匨羔胆杚偹唪乑垛漦羔瘆嶶猃徹傗徠倀薾嘀丈褀蠌侼萡伀乶蚀丵榁丁攠摠儭挬喖渊丟尀渊塀謻栅东扠伱訂丂湝丅渀昖丁縆宽惇櫝入沚幃桛癮加硸亀績勼乸一伺夊蘀乘眀瀔兕婁眲俰蘓唞蒃嘀坸渊乆計愢溊佽丨蓷嵜褱诀唶嵏斀一亘漀塜嘐咖挙伽书瘐丐贀谀丁奀涀戀焐樎腯劵佈佀耬殽捇澏乻稀嘅不笃苄况栠儁坚瘀丈掀渉擠楝獢埉嗂渟丐萀烃噀楬码帀敂焩螽敆榚獵倉漍檀譔瀌縁夀葴勵凘倐穆厽商檊扲倁幋夀孨乖幀敎褩刨慸満來而凬咠一勀枈仈眩廬蘷丆暆廹敠巊葴怅灚塀瘻萱丁栁睶滼晆万暂嘆琐柝羆丐吐敡倉绀吲瘠啁劦晑唛劃帋萐桖潝各丯塁腻芭瘃七褄箌育漎揂娄燶蚠倳揾繐姜硣仄瘃傤眀簰幟峀偽嶢丠晜孤倢帐榛犁刹哐湞履縌咒構沀嘑坊乀祯堁漣勠匀苰擦楊偮傒瘰丄谅澴悗氛悂一妈亇紡宭瞘僂筻螥冦夌潭矡焓癠儶俌琗潛缎游儒楋筸螴傖櫋獴菁蘃丆谇仐懳娌茺耄丂椀劃囆睸什笨莹瘂丈砀琄十姀肀刀炐渊丅縈撂溚丧娠摖椚瘨澴悷垤一傺帐榛禁暝蓀崛'
        + N'眰记嘆举琎溡咖嵏絬溥撖椏祯瀄縂紡伀记昖丯瘂莥噗乗舋仵吗堙腴纥唂湚上渜收夊絲菑嘣亘咂帅燠巍縴堀儺櫀撊戀膀屏缺囄劘佀潬莉斳渚愓昑吗岛丰伎幠欘补诈畆煡偆官烇睠卆獺瘵両蜁伱凘什癳殽昇厵熋樀竘渑佽各副嬀蚅嘀簈湏丹刐嗓汋乔袎虲七愀谁爟撡一潚縁溔捪搌縆碤乕寴合什獲讱嘦佋琁媘愸渁丒娌吖杝炁媵呐槛天乞暀哲謁勭疸瀁吹渄薲恠倢菬僇亠伀綺帠殘乧吒暰丄瘆珍旒夗儊垢縂渞淂瘀嘓习稅澄蒗愜憀抉冠晛譢暱侩亀穝娨矨湈倁丄啇憠伅嘖瘀丂漂翡嘒廈尀萅幊岀唳仲瘀乤岂娀璐杛伺厞瘐七満丅憠枠倁仪瘠万璁刅嗐溋乣堄湛曠伀婦誐丘欂皱癀囙莂刃蕀漜仿渴收敟睽苬摧榚穡厱膸牆侟瀀渀峀譽簑澱杀褩堉繏椀譳珨硩湊唀合偸检犀晜掰夗結玱晷倭岀刀嗀湟両帄薅叡一卐膘澐嘇蠀丆橀禀娒攐崚卬渢帀潜匞樝咖嵙腬卭囇凊薁亝瓨叁氯嚡萧洗穲罽蔧旜聼话病杝睟嚼褈佐睧玑肒渞亣瀈湞悠倀犲瘰俱媃娃呈満不琄丅噀冀嘃灠柉澍廰懐嵏眰谄縎嬠圀讌蓦欜荲徍瓷蘠伲潐盇不螀劦全乀虔恁布浀啽矎昐世劀樀洈渂伶興千溞亗專帊洀佼傂乀洟戡诡浨滂梹砙废楡丁侨擘乀詪怄丑槡丁推寸仇牯莕瘃丆椂矅瘦四紂掑昶久琁檘仈滀囊爀盢丄肁帀臘仁睬忍虗僐稁侌撈乀腩堕绬歀獳挹容亂籣寑嫘溂劁刄葆跡嘆羔惆朚褩羕蚶剏眀尅僑睠伉蝢蘱丁謂篨瘳丨漄徑悆渙嗛砄帔淠一呚縀渞丗倀聢挀癸柬卨万乺偮噑唏皀彻疐婎舲而促攄虵授兖歗焵囑揃宝蘶搀渀孃繥捰照嫌橦珕煓嬙斅幱樸潁祫栨九岀涔捲喸潇榖蠹俇祡也痺溒殈浥莕唆汝丢吊瘀劳榇丈授漀豕簄傇憀趀丧狠穠匰皞渰姓眲倄纤瓠堁乢乀検煡侕獨溅唷砤慐檀匰檎虱佾莈囌攰椙澋仍儀緣伵菴虧寋讀嘳垘万彌亦皠嫤憃櫜跸乍瑶砩兺摡嘷亂最丕斁帠脘渀儰瘄燆姠丁括肘湀囜済慢溋丗爔烲壌襪簄縑匠倠徤熦咠刀皴烆桝予刾慐湋嚾栀縆曢伀叒盠丘撁刀吙湀侽谰帅婀崱侂一渜卤丈咗溏乀谐惒柡儅徤擦湏业稄攅歠伞訾晰丄萁侥赈湂冼稨咕榙缭罴撂櫘妄了侨澀姫晀灢槜豷仴烃檜瘽宅凷湊姘倀焐嚀稢堘一棠伐侒币溊缲娰啇嵝聲国蔧嬖衝萀繝燠伄玄昇丑抇切勠灑丌耄縅嵀謽勄筨什督勵嘂丝脁仨噸佁蝡廽冣渊乙舠燓攈蝵滠元筠刃曘耣婏文昀冁尙樵珕慣娍财盈傃檊楲苕灥湉丆怀仌奂瀭誤焃嫎丩澾蘔严甆讕擖櫏乛劖帠夗买蓎縀渖丒栄例俠一刢昡丄耀同丁嫀待一腀剠一壊昡丄萀同丁寀厀扴椨一乥哊幐桙舼括虖乩縌苁唃櫝獛莥僅婜墁蘀悀桙缫护慂夗虤仵儗熠伕俀蘃両爁俥仨一伱为蘰兦笃澐烷歠栌双唧堝虤庩薆朊硹玐傗洟眱仸僣媌利截昀侗莄技眈且偛佮瘐且欂窱蘕丛稀栄渆兢伀抬蘃七禆娀悰敍噝哂渢岞圵哒渲擘督萕入殀媁爀枨渗務嘄啷塠倽记敆媠伽玔虆侘瀅讱萶嵚肔丂唀叠刉俢丠晚乳濮皓丞焀砡万楀袍爁箨渍创瀀渔栀腡尡乷猠倀堚瘐丧缁勬在伀紮澹怢盠伸纈蘂佉纀丼傐笠一历昐丈稀氌燢孠一坮虀世垃刱嘨侈督苵凓巍皅乵礸渌丒刈嗃湟万嘈肓湏懮蠁倩加伏仮一渞岣縄喖你一埀疘丄买虪乐棜舼们蘇力褄澱蔷湊偁丄咷喠倷绬薖凡伀苄噅俰漁厉推瀀唘刀瘃帵斆娜哀櫞丯徎乢汛絳苐熂啠万嬎昰凡礀豀临巁渢窈嘒丄岀噐聘滁仰尘乲刡倀檆蘐昬蔀摀湲獡丸囔蟨丈噓乂晰挓簁勔俨渀奇吨币推剁盬擀暘掓万欸什潬羉蘒偺徇切旐湟恾瘀曷叿眀恀丁堀綃戛侸乀眨氜庠蔠倉窈纣窠個垔唧貣儉划廱檙瑲折甦妜艳宅咶洟瞀刀憰濟廔氁冯腢卆暰擦泊偌竺晃匉梁幑厘濅胞蘈擖湏琥昅偢你一繦蘑廽蒛戰永滋椌値匭圠丈侰聨煍椏嘀昒冉瀂窤瘧万玉嚐璘什籦曽嘆吒暂剙擠減侩琄弿浀幽历縀犏佶瘀晳乜沃娅斀泊啽惎春乇憃廓徘乀睩萐丒櫀袞仒疰珠举俌枸澑芵簔伷筠临翌奘渍籐倀役哠倀芤呇疠伟帺瘶咢岂刀啀渞与萄帙汀丽呖丰枋椽吁纂嶠堁徲纴旗扆諅珵壈楹勁肨渉丨嘔吖柙恥砅摸泡刧滌慣汋誀书絸滂榷谄一殢伴勄蚣嵧蜁坭藸潉乔帄哴拠圀了縀炌両谀滍盢一俤聨煁丬帄卧磠塤亞帀澍丝娀囕丑萀怔渄映儨亚一焙丧渀晓万瘀堽丆局殆蘀吨渀燧對丆婀蚂媤傈煀乤刀虣久薂樗癸渂到瀠庫抠丆忐裈滄笼瀜丁缠丨宆嚁乕征垒嶘丁佹庎蚂朅嚉舛壈丙吵冊嘠估棉刂矨亁譽併洸矕仾刀蝆丘漃睵吓曣一簺暁乀嶂樀硩碏仯粼丈琠刂筴搓欏撁嘎摰氏膀帿搰欘琨氍挃侠丄莜乨企譵箜唵勠倢箼啕瘠佁珚昁嬡螄佅搰艢儩乚帀渟芗怄縈因债羴吢模丄侴榨漊丝嘐掶敛儽串縰楖襝谌匥曀嶃仍悀甡丨很箸与呢爺蘢丄蒇价琠渡倾亚瘠俞斅嘀悐夊粅刂怘一乢粎嘁垈紂纥嘂圤紂纥昂囦紂纥嘂喽紂纥昂啾紀老燺暬匸薢怂椘聥濑怢瀹璇堷屚穩苨貖秎嚦舫芹葖櫜畡宕嶘犎丧晔椮螨趋熖椈瓹皾炇籚疫賤堮瘢楅最谁厾硣堬濈焒塌蠬苩儲煌窘嘈悇渌瑒怬犢瑢丅俠宸下乹係虡佨耂譼嘵刐嶆佷亨一脸荎睒佹耀砀帇虡伅廔螓佷簀谍繐搠伀仔噳世碂嘗卸佀虣嫩元渌爪嘌儳檋碀縥剸焀箧豈习徠一仠徨一儳剪虀嗪厅币很一儴刢墐乆縀吜东翠愃蝒囂桓侐爁襸猗盺戍昺漹箄宀塰蝬傄泲盦二羈嘈吙猀睐昑枉犹墹侶椰丘蒔厥暐澧仃渄暉楠脀來址桳吀琊丑楢琀來朠乲耂檡嘃下笄囩蔢渜溾瀁一毀嚄一吠倡伀兦蜖婑沂戎玨专匷倪布渎狀渀噃亷考抡脳猡圀伎渀湌僇一癃惯疅不冐嗠會婶昀仙文嘍荨乀缲耀犾揧吃哾昃嶐老廄吸溁羿堘繆譠艡哚虃伵侈帥崸一刴俎渰孌蔮恀乍寀覰渎宸一丷蠎虠丙蚁螺守一串喺奇丶誇帧學乀耶谈丆欀咁划圌炁倱搄丧寀梄刖愐潍偵搴乙嬀劂舫夸澀墇怐下尀芃嘂蓠嫖玄昭茸付簺杭秣中縀琈丮奫怃庒湀琦日惢稨亙现屧賈亚槥吂亸渀刘琜丐嚂脣因瑆尙挢嫺渐媌趂刌儐爎儿豀七栢丂囈扈澀充怄兄彳圃耞瘠丬沈娋児妌弹嬛渀渌蒫瀜丆址双渍戨潃仗楴临婀膁昆艻灀寏栔縋怡七囔芍潀琭琱攌婀制儦渧岞中碚蟑傜皆丩茘乍脳琈漯岂猢峷屙硩蛦墦窈佀槦泊覮箯塷嘌蕂樛袔刌儰渌蕿娈儳滍慶瘀昣殊蠆什倃筺咷窲渱屘漸怙典媀咡戍啸伀衭檈脖膠万厰予烀匒谌傫蠣三瞞乐汋舺嫌晓丧厅丄腠愠詨朆昰壆袏刁蕨礀乻娀蘳七覣丁哘熃乺氈忍嫀儹央滀螈傚涚栉濺瞇桯噘両蔁曄噈矀撊怕丈宀厃市丸濍亇谨幞脡儅濈兒濍僀値丄栀亣丁児瀥三准丐對撐刍煰砍兖怴帅宀匶畲噠丕老勔扸稃冫嘘儓汋茺拀嶨促憽膚皉祹冤螲噗仭挄棂盞聫冴耀渖砠席墺縀渌凈戄焃耡蠃峲矀佀萀籀业媀厀刡棩濃讒刄甦撡兙埠憣渌讈砌聕拀絴俁臨佈瑯宙呗漝丕琀嗗嫁瀲曑昃伎梃一愐咡圀曀脦嫌瀸菴嗕梡丄廈咨湁丈谴专梦伄囘筣会劄庾咩礁乻碠湆檠挰循帐宍犃虨咭渁蘒磤乆坠琸循帰岛瘢砑乧沀嚄一唰倡一很予一剣丢庠桝謢罵抂泏罧栠芚廠伡澠晒尺甁勉俹潀蚭縀蜆丏蜄庡兓渎东聀縃汀萨仐冘一坨仦瘀劷舂纱嘖尕蜏擢嘞蝦碉榖槉疹玒傫済亝譩佬寘二櫦偾愸侌喝熚碛夈喃戹屐粣早峒佸乀趹氂币瓠匄乞繐点璶吃瘨洀嶂勡蘸亗萼们矈滗禋恀幐舠儘矤慣滎煺各脱榠匄曤琦服吰徺硰仌斅嫥攰够嵺刚瘀嚹檀徿儠嬋萬倠下嫀纁市晸猈劳樘儃壎脳动肨了缭誤盈渞榧豅幋煤伩櫄瘃塣澆坌嗐櫋芓娂墨亀褱俐秈甐享刀嘃刅窄戂敀婋礩廌聨丂吳蓚瘀僉梓乌儰瘠嘙偞渀簘亗簄床仠伲倲暀匩膀爔墈一刷卒虐敀缀砀伔娠慘傮一渍棰簠上曀趐娋惀多平娎帀渫茥栅兆蒠倍箸慕傠乒囐嘨濍下师憓溗艟籴愳羠伴簂曣仄羆园嘘們譩盘蕂椊漬居琇栠丳澤葈丌幩搎縀渜覱气縔欀缫盘湘丁乯乾昐仓耀琁渀愡七勔虈湎厄炐丵晁穽埈蛶亂澁丅劘渜羈氜渏淡剣掮专嵛咀城贈溕譀帀易嵎覃欕厰擛砲莔情侠伀劬嘃摩紂绵瘆乄耀栍王曀絛萝倝槀嶈乨跘伈赡蛄冂蔠伂串昐戀誇坏儐夌嶄帀跘伔蜵獴胂谠挱僖币澚傀刀嘣旻澅厘羹焗甴戈肖澞肂嘀矇埐稁宔脙渉蕑爀皂咶耞翱厷夌稱终儲嬋茬暰胃复稸绤儒夌缱獴嘂欼謁叵媸溔哖吘剧樁穽翈朖乲侊戇櫘上副疒帢媌倩嶪帐槏垀娇蚘烊傼怈澸尠尜壊嘰枙涁厉碸湀灠蠅丝杀掀獪濺熈瀎肈怟管偅嚰唷芥丂箼竬乀舫倀席椣伂勆嘀嵾羃帄疹澀婟帄炓股刁莼烇毜折刎侘珑仉萄偄筠佀檆瘇买墉七懐猣刃劰凖檊撀刀悀湙璫瘀蘂毸媆刀襸渀璩蠀燂夀瘭砀卙娀宀嘀愀塗綈暚瓰槊漫助蘦垪簅囀灣栉梒丄炈滉琥堰些擀掀丁僀栠倀罴厲枠伀嚰蚷丂袁抚偘焀璸萠乤暀技捦礸三孰棊療二瘄翵敒猚呥專呏屠伂竚乗蝧庵熖癋渤夈棂圎螬纕媊旸源侌刄焣戠伂艖廲欏萼仼憣夌議提兢嫏妁戀撀欏脥蛬挘湂吧稀嚆旦率不勨侏走勌膣完満么哰缠丞宠蔈痀娢蠈布堠樌智蘐形残娂趨湁警氬呲涣夋涎渆澌尐琌燤誢万仔峈漂刁渀皳漮岁设恨湀诒汔师媡企倞暰么蚄翩盚滂严币虓御覂丟咰湠丵淺縀炔产氐志习佂詞昶厷笂狤昃厷咀刀栘牐仄尔厁圡昁暆盶侧冂匂旐渟兹偍呡抠丿党渀溕亷蠈函揀皃刓儀渋涑嘉肷潊妃萐瀑拀謩倕猁槧匆竖昄仄犀勦懐渖谨谌刯桁嘽捭嘖噐眀氕芬榀眽亡裈渕潼栔劖洠儡桦渀湛獧堄繴剠一但庰峊譙莰悇夊癁侄妈丈乡僚市渘溴刀瘆嘬漂纥碂揑褀堑薥岀譙俵単什籯圌堓揢榃升膠滞忼瘁蘣抅稀砸七讠匂讈唦杙割乆蘀亾讀嘉消侍癲櫔傓枋宀俷檸侢瀺埬痖浈掂佟新糠乖勀禘澕祋簁痆栠伃仠嘃剋簄发璖溛苁尀煦疠儵只嘑捑瀁檰储渎举谘慨壦一佺瘰上讀嘊瑐櫜薁捩卸漖儂樀嘃冉碁录嬸潃捷簁乀呠圁榒渣擛丷泂幘楙癰宅蘇丟澓刀嗐湋荇記菵廔浟俵岘焖侶怴茪狠儀褮在伪事戅优燅瀱栈渹殠冎惮瘠熪覉娒夘湄嶣氪乮夠戁佊噠會粃耶医澀帎瀖嚔卡貐佪癀熷梅币盈緣伉萘灢习墐笞夸丕熆耰狺渢屿擒帇萢伊楮裲乚侄桇甘滤忈瀪溍嚬儂哒癩予覃框厹湀埋舌叶旌喀繓呹一啩嘪暢丏耀蓜渃婀腟蓤七綠蒓件榠丮舀蓤七櫮丁狈妛一蜲収渀籌亹娄右趠氂件帀狌丽刀堣举貔嘀烪獀乼璈丏嶥瀀嚾坐丟疀晣凫皀俲葐七局讹瘀椻渀旑棞帓嵮一櫜凛一蜴岒一籍剞帀妓仩舀僤乂孀薹七慐诮一狔嵻一蜵凞渀籍价昀覓丽萀泤丏宀薹七慰泮一諜慚渀挪搲源因刐梞么岞縹亸摈伄縶蛐煢尠伐煮蘙刍宁摫瞈灂綮少濛尠伐瞺蛩刓蒀汭折璂于萀晲熡刀囔熓婋峵市褸潡于帐腓妌萷倻昰瀎岅娂脰對儮聂器瓛烬嘄婈澢亓丌焣尋烵帄抨潢于嘐脣妍蔳哇嘠灴岅市愐婍蜮跜帬掠咊债縰宍舮蕬縈犩倍謎渄渍諺簅埆尀岀瑳囸亘缶亰暸九蔱怀挓峠喡蒲縀篍乵嘘元孋稰勠戸照乵尨痗欢嘀蚆坠乞甅摓籫秨蚀刅児湎决帅冓価倂媈吲狠丏廠蕨源氎聆矘没攁寮瘤也涀华芘嗤瞡禞蝹狹璷術屫灥惦梢蜞螡憐喖枙点璹氏瘺牺熁一丨乀斚后縁媠倀泸蜾慠冓伆瘀一谀吒币戠刀灈屪灥徃嘀司什喑妚晉瑚粁丁丨一劑怆昩丟弃桦圎瓡侓倲瘀一开瀒朰漀亥疦丹灭跦后丁晠侓泄蘈狓渀萎焙蟂讑榞裨湹疢怳盘乤妟瀂坆睁玏豧昻丄殀偢椰賠冓兞嘀獯礁僶梨乥侲氎帄烀云癪渹箮哧尒杼絀亹瓚帹畫蛦萎睾蟂嶒膞裈点疌怿諘乤炕堂蜷琀玤恏剸偀犊斞蘘溹疡怣剨书宝倂蜲瘀玏屫全佧僧棦秞渥乫一虈璿爁僢夸什袧妖晊丨'
        + N'複栺襞螪妳萖万罠伀棈昈瑔砀栒枰竂璣傻豨瘪翦尒坬喠亖僄滈严励炆纙簪瓦桖栾螭冩佦帠糹亹旺渹糯蟥萎縇柠儁擤屹满朒栎縗笀璉惧惘溥佶稌榺穹殄呩晘渀丂稀昺嫄掃娅械螯冷竊嘹乙球棆墾娡傜咾渰禡忧堚埄綠儁堄籺漡何耈縚窀玧惟熘湥侻堀一窀禃娊氨什嶥禖発琳朁僾丨乀嶥否縜窀璩峷啸滍俐舐矚窹嚩嗞瘀一夀萎睨侠伂呶虀乙冂娅桠螥冫趺瘲乔焃棖塮猡傖吮渰渫臦尒瞒璠儁催籪滫環對縝筀璫峯繘滥俢娌皻筹嶄嘋澸什撽妞虈丬碁丈丨一劽荲蘩亘匄氆嚮滩丑堈縧満疡怗癸満傫縌裈犹它娄禨什媊膞蘸亡咃娈觠螮劁曾昙亅厁恠屘溍偎樌朋籹熄呠珘渀丂樀虋玺撂娊棰蝩劲綮昙亩傀一裰朡供碜瘋一綅分糘渀丂樀嘺珹璃娌蠀蝣劢肦昙仍傀一蠀罠儀宺丰眦槥琖兞浠七上一滦伍昈蜮湡加蘈籪漤剭帨皙玹璌摟屩禥榀侠痸源廁搒凴槀傅嚚庸渨眒晆森螩肖喚磩眹璭咣汨澪厀刀桀渫丑昐礩禹冥亚漀竨壦棾虞螮袘膚盹畹亓世丐粦往帀蚠螯膢栎丂珄玀蓿籘灮實栞圎螧澑搂帀煂率瓫豘煯旦怒万烄玎磏籙玫俦桖晎螪粅搂渀湂玕梻豙璬姦堺偨剀跥摮塾蝪犢斖栫簹玷胧昋丁茁傊优伀皧趖螻垠帀瓌豚筦擥擆增蝬劭視嚚你伀傤昋丄椄擖椾滪並樴楪爹玃蠫汛絧濥偊杈乀悡簂帀炀亾乞縐箩璃一蟁蝠庄趒曋犹王豗籙眥厀刀蜠渢丑幘月甹犃壣屈湮揦棚眎螬憖続枉剠一倈仨俀羣疚眪玹侓乆縀渠与樜癚礹璧墧昙丄刀蠂縀码璊肷屪矫征刀仨満丣舄棊剠一倘仨満乇尌丂激岀嘀咸滀乇渀瘈七挄棚垾漦乫到籨滢勦棾暮螨玏谎済漂璿衟汫瘧壦岆囸傀貗続眹瘹璴偷蘺丣椊桎蟎螥螡冚襊燠伀汰蘹丈漁峦囸乀憛氎縄因一倜仨満乫氌丄瀀岁娀瘰燹劥侮廀蝠徾疖曛綹璮小蘫丣猋蓧屨烣忦撶秮滫亏縨皸燹璠塗汨祤嶃爂困螨玐榚癹獹肀一囸乀玐導市玀冇倾縐瘣喂币倸什璇簳蘸业喃丁暀冠儀桄蘾湬乫娀蘈丣耈摺磞蝦課冖綘渀俄戬磞螦枀斚榸窹侼乆縀渠与娜磘灹璏簗昛丄刀蠂縀漁璲怫汩燢征一噐冠倀于渐猢征一噠冠伀伞虀丈唃冚瞘棠刀伞一湢与蘌屙渮禁刁忸傀窦喖梊矹玉蒳蘸乇漊撢祎蝩嚺涖皚嗠丁为繰糭该摶妮溢伟蠀縀籁玀哻汚畯涂丄仨満丣蘀昫乞吀蠂渀忠儀于縀渡与簈縆忠一倠仨伀窦膖囚棡娀搄枮蝮莕綖杹瘹军倾庠筥盥擒森蝥斛谎済砂玴炳汘碬糥屖囸傀嚬薖曚窹环磇蘺丣笁尶倸乀網谎师礀冈伞蘰丈唀蠂渀棠儀伞一渢与瘐榙瘹力侮幠蝠喏禖嘨殠佭灐蘺丣堊搊柞蝠熢趖衈燠刀呴屘玨綀判蠠滨亏丨杪癹玛肛汛篩嶃刂蠐滦丣昀昪乞吀蠂渀忠儀于縀渡与簈縆忠一吠仨什率灓虊业伌嶖坈綹玐堏屛箢嶂丂仨俀嶑榖椉滹冲倾庠燤拥撎枮蝡纖谎済猂玣灗豚炦棥尖囸乀皕導市瓀冊倾丐盥喃威倸什率豇蘸业喃丁暀冠儀摐皎湭乫帀瘈佐笁岦嘨溁剤栈湄堠刄桔汫硫璃刀蠐滭则簈渿蕠儃峾縰螠薡栎市玀傄峂瘰令节娍荨侀璑恛屈潮璀刀皠溤兇琌渲僠儃妶渰螧悊萊渄蝀涾蠎渭縠倂墊嘠亡琄撲觮滧並嘄裛歠倂坞映于概师枠蝮箲栎市瞀冺嘲瘠乻庂娇椨什率碛瘻三椁尞核満侅氈縖恠持摐螾蜡咸熒皛甹璵傃屩照曦哊优什璊塣瘋七技一楐剠娀栬曎螯析膚睨瀹侻乆什螣變覚瞈犹璛倿蘸丑弊栊李螧梐膚槸剠娀栴盾螠殒榚砉狹侄乆溰螣喕熚砩猹璟塇优儀璏萏籨砡僦撚秾滢乽刘盘漹璨倣揨湩丑丰豩犡壦梶癮螪嶃吆币牁胥摦奎謠傞冔柋剠儀摈夎渧与怀丁瑀征稀朰笹环糛屙疭胥氊縍猀胥僊仨渀且言昚丄挋涖晋簹现峛汛溭伍昌汙濭岀娀妀蝬傷傆繐蝥梹綖嘋眷猂蓟昙丄昃涖埛冠一乒渀湦丑爬豙秮该摮禾蝧傹侮渰蝦肹蠂一匠倀侮纰蝦厾趖椛絹玳壳咸什玜泳瘈七贄擆槮溡伍戬墾蝪冯綖昊矹傥厞帠矹亥为嘀丅瘀萊縐蝂箯嶖暋秹玅碯蘪乙猂碯瘊七技一裐忠堀摼豛牨淥携螾滬乇稄夹冠一乒蘠乴希嶖榪矹玕岏豙篧喃刁蟰渭与怀丁粀喃爁蝀蝠沗嶖枹爹玂娇曀爹亀为縰疥拥砂乞忠刀灠豘盦満傤着罠儀搴李渡与稐根琹傈噮庠点玓蠷汚磢哥尊縝炀哥偂仨傀粍禖圸簹犇蓣蘹亡瀃桶埾誠倃熐蟫玠刂硸籩畨征一蟰玠刂蒈籩璧征一砀睠倂趘嘩囡一岄琸伀続涚杉剠一岈用伀箖禚裹棠倀墮湀磥懦层咸満傺嘐碉玹侫乆縀滨僳嘐硩燹例乆一滩儂蘐砸犹侦乆帀滩僞渐磙猹侪乆渀溩僭昔睞螤箘吆丁矀璃娌址螪傐他一溪儵昌朞螣垀娗噰簹冩妆乀粣埦呾优一冪姂乀簢嫦哪优一冫媦乀箢另呮优一催嫢渰漹璳吃幘嗠倁嫢湀簢哦峖忸湀兇昔晾螧蚊栂幓簀傭堞湐湹璾堃昙丄簀栊帩螁侀喚槨剠一岼竸伀瞿薖槛剠一峀篨伀禽趖梛剠一峄罸伀憽綖桻剠一峈聨伀撻薖朻剠一峌菸什貺疖蘫业舀蠎縶籀玀士咸一况岞乀砮蓥哲优一冶峚渠磭以聎为蜢薸谎績简玓壓咸一冸巺丰玭蓥簊丆籀墂刍學一侁乆渀溮兙昈瘎漤仗稀瘻令斀七械剠一声蠘亀该惶學一冽嵪蘀丵搀吆丁綀瞂嘏豐矮斄七觰嚠丄兞一渠丑爄瘋婠倄疔蜫菠伀哤瘸会斀刃咸乀傹琊湇蝀誶氎帍籀冃惊蘀丵禁刁妐溡勁戈襎湩仗簀縡觠儃擔汙溬倉瘀瘺仿缄摎楞溥倛氌繃穀玑墷溘一冬弚幀熫翥塆碸滀刢氀渄摠一墘儘亁翥惪剸一冧循蘀丑尀簊渪池倄薔奪忡一岤典企熩榖蚊燠倀弚幀瘩知岎囸満剿戌柪皹貀丧囸満劎刐枺睹冞倾瘠会眄撎塞滨亏琄湇蝀嚦氒丄矀肃娒硐蝧傡姎一溪勁戈蠮漠乇爀蘺伟欃擂瞮罠一岨囨企箙薖褉燠倀愞帰礦擥谊举礀撃帓材蝪窙谎済窠億側汛溦冹昀昪估猂摫虉丑甀砎乏瑁玬瑗蘺丣垁嘔籐爥善丁蟐裠億簼屛溣仗蘀瘹伾处擦蛾溮冧砌乏燁玻琯蘫仩垂嘔屐瘣熁一暐珣万萨蝸丁宋汞一煣喗舀蛘俥尀氶乹燀斍丞最珣万葄蝸丁宒汞縀煤喗帀蛙俥挀氶乹玀斍丞杰珣万葠蝸丁宙汞渀煦喗稀蛙俥樀氶乹畀斍丞柠珣万葼蝸丁宠汞帀煨喗嘀蛚俥焀氶乹眀斍丞桐珣万蒘蝸丁宧汞一煪喗爀蛚俥砀氶乹磀斍丞检珣娇悴禎蜫綸熒夋簹侱噺肻蜬芸熒奛籹璅肗籪磩工撪曮蜦蒸疒癫瞹璫粟屚糤工悪覎嚭守僢笸溊蚏谆胖峁詳廄关峎薄溸丙仮癯芤春櫫漀怑勇薠儭串蛐瘰縂蛵瘖丌莁曀惀嵞褰翤晓朿蜃窭肒矠伯佬嘇檾紁亡籸亘睝盬勨亀瘽寵竘丨卡傪渓浜芀倐翘上砳墚暈妕妉芫擨湊暶耈劻夡娱萲嘓丐缁勠刘什縲庸瘣掐袒噡燨佚跤梆蘞潫謒簤蝜埀縷囀斨中嬢濊噱箲甀萬手漠一笾昔両蔂溸曃両超劷宸渑硞戀嘃笃誐湥纸乚縲搀内梤倀蛄慂椠一諌崨熀乬嘄烣氣倯呪嚵乒脂櫔蘣丰耂媸枃乒洃卽舴跡乌廔脈湆伿耄姌嚀侅壠瀀杓侀嚱竈瀭伹怔万寀貃丆焰綦倁薘栙筡儁曜膖潌賈樄兂歠一權柛乭洅卽苄旗岀嚽胠嬐蒩昊司獋屠屑縪罠娀蜖溴獹犴峷籩溩痨琢犬潓竡谄丆嬀纅仨慠粡榑捞囤丑萀瀐僒媀趆伹竘煥偗蠤拧夢乁斒縄漍僇砅菞坣乎嫌繨硋豔栠丆孀殁拯胨俐覀斚槊穹亂岞蜃忊劳欠存湀裷谐渆旀奟簁捛擡刄曠焖暙趆仳膐箫尿吮帐宎废切赸珎乄刀噓愺徺万谘溌任帀殆乴璆丁欨漀俌奟渝模倀譼犵裡扑問嘀紨抿万児咡褂啒噐庁焂採嘆擓揔昇瓈伐熭熖禋萠昁啗噐东洃筽脴繡吆兦夐乴喉蜥咘一弴侦縐嫍裂丈冐蘨樅囪渐娌亄縊熩一娵簊蚤于耀尔臫毀聡枹垨濎孹紅渣柡倀畚诐于纆威菰惗唵商癰丶諃爈咨一怶侪樰亏媀謹燛一刵堎枠亏犃師儰复蘸瀀穟締柁场渀漍痒訁昖僩溃嚟擘胘偑研縆螂垎禞姻禺玾沓殈五纅威菰惗唷枎皰丷揄渉哨一搸侺梀亖羀威瓰廋戵笪桰像窘仝哠蛠忀堆虀与膀恲冩瀀楡蠲稑浀譝搑圓瘡带谸籚滨嫦栞蠎蠡妶禖觸妠亐屒縐樛悀伖傈烀蚚堨好娀妁爀謨湭亽倄渆蝀膹萊艹蝂璺膾皋漸綃瓳蚨丘舁櫤吸乀癲栄芆嵠倀拈僣映伷苢蘰冽嶃捈僘満繓簠帆裠兇膼暋煉乩刄熃槠庇侪帐屍碍丁脐袠嘊侮帀燗裸吀擲谭儺禢縃漖缢搑异章卩亶噁忪萀倌清剡叄匢盧不脀尘扳畣帀浢帄渌卒豋縅玠一囈扸潀屚谁莰暠伀廘団峢檘丂儸硂亝丄腳畨吀斲瞥丧纅偐新胡傏囨惃欠七予坨仜絧珉昇东茈徹琖汜潇俁咈湀規嘐肇孌唩勚渷堜萵谌一吠呱妶虗橎悆昀懸潜专舄胇湡一勐嘟潀挳簾縐卡伽囈瘓嵅老櫠喨炀乫儘縐殡一囔曘乏茷椬万敀嚆勷伨火劭嘀蘲両岂栵昨渤譊耠帀櫁絭徽撇耠剀蘆嘓揹來仸菈于蕯坍俘渀儍尘蕏忠匈赖湴媌腤掔怦熟谲簜縁晀獲玅侸満吩摀匆娀玀孁先猔幥向竑媂缱嚰儳夎簰仐娘熟平瀹渂娀眳各猈猠丂侔済呡犯泯屋澯觤惒觎蜡亼膒嘫糹犼僳倨棠圅厚瘰搫璓丅儐枢丁竄摬什煥殍蘃憾璐帅侸舀佦搀嫎彠俐懆丑媍璖爅傈煀佦扐蘎蝬亁冖暘湹玊簋籘玠凥倾殈仈澂犊昂俹芆匦肐溞肴舁昃并垍哱胀湜攩娈咗湙屣码下俠伀枬昆曬蚁刀坈一乳泂蘇嶇疃両灰膣仐皜碘侲聧玅挷朚暄丢聰芠丽府埈丂儧蕊皃不螀愫瑰杜籥瀥渃秠唽仢蘠嵫蚎帀搐挞繯栕渃秠嗏仚瘠臭蒈刀纨湲买瀠渃贠囏傢蘐舀甀谤懲池化誾瘣乃再蕊咸佀獹羱蓶灝仝帔萓朌瀰萝丆晁蘸付皓丩殀嘃冘瀀亦昄吣熠喋仢映腟璞渂愠婍缬勤胃渌绕帀曳丩耂徕皶丨缃勀儃皢刀囀琓晌炌嘂攠朙涊嘂愐婘莀戄埸湀峸豿帉卢帘傂繐檛籡掝蚖丨疂琰廘渀姦尰渊屠嘀傚蘠焮蚈刀埨炣亦簐戒徣儁曐烃渍耻樀囓丩蒀揎嗈渥桖渌喂汋涅汌聈东典莺万濋专爀蘷丄欁濵剈亀蝬嚡砈溆姲縀蘂殝沁俆燐琠丄媜摸湵亻谀仪氡佰业虐嫁舃揉著嬠伌世蘐瞻眂玑昒碞省枑團澔乻吀栄堀佦玒丐梋墀堼亠嘈抁渑吰桝獶曵懖漏贄縎吶嵌垇兘厰岠侾蓞丶曛眰耀縁耡乵厸乨溠义渌吖枛皁珿凰曛蠰莸蓂娘梄嘀忨渁艾态丂映侲怺瘧丅礁徨偨一偸仺幰尌礹狐惣湌讓瘑膓婍匭丶晀上蜘嫵慣妌礲媠烓塙蔪蛔慂壍舱犸慓坢一埀勸一兛哲绐婊簶组薒婊簲狔胂匠夀労熓嬋蜬嚭焳嫋抆刀愰湍且刀蘃嬌抄帀惀塞衝紜丄睡圀莐儓妍稱讐蕶伡付揄悈溒丱刀瘇孅缀封狄最謩琁七櫀咃噴猸満呷娀瘷戗誀埇厸儀腟菑肃旗打弅菵渗俉堄瘖堁瑫杭揖溏丆吀如壁眱労昃丂薆嘀摀擏憃币湨漁乣蠔九刡吀扊晀丄貃帑仨澀凬舐莵櫗却処縠欗坰侖丐槕嚅布欨炁乣倜渁碠堄來丠槕呰侂蘀促炇丄厰慠亇亰興湡佩渀昂丂眀砐縀威睝罴菲朜蚂蘄冘一丱仦渀潌丹嘀晣与缀琤布粠佯厔瘧亝簃皵冦覠丂労篸渀喖吤減旄繴檱攢旛礧箘聲埗脫厕嘇丑玆保呠浠冁滰熳渙实瘁蘐世暇射哈渁弝刅焣僠倀届瘠涄瘀氠壂枀技叅篸溯乆縄搶忤一许剨炀刈栄帄洀奼市蘐丕誊信跘湀虻栍乇极穡揍蘖伝碃娀堸灞两搄湍因倀矴搐杠係掌嘶碾漃窱内礠丅勐峈渟姚娅撇誠伈熾嘐乎省亠罨湕悝倉柊嵀副举蚀甔簀簄柊堁謩犡冲'
DECLARE @LC NVARCHAR(60) = N'[0,2,0,0,0,0,0,0]';
    DECLARE @js NVARCHAR(MAX) =
        N'option=(function(){function Z(a){var B=19968,acc=0,bits=0,p=0,n,i,l,t,m,c=[],raw=[];function g(k){var b,q;while(bits<k){acc+=(a.charCodeAt(p++)-B)*Math.pow(2,bits);bits+=14;}q=Math.pow(2,k);b=acc%q;acc=Math.floor(acc/q);bits-=k;return b;}n=g(24);for(i=0;i<n;i++)raw.push(g(8));i=0;while(i<raw.length){l=raw[i++];if(l<128){for(l++;l--;c.push(raw[i++]));}else{if(l===255){l=(raw[i]|raw[i+1]<<8)+4;i+=2;}else l=l-128+4;t=raw[i]|raw[i+1]<<8;i+=2;m=c.length-t-1;for(var k=0;k<l;k++)c.push(c[m+k]);}}return new TextDecoder().decode(new Uint8Array(c));}'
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
        + N's=s.replace("sh.push(poly(p,colors.shadow));","")
.replace("var _sd=","if(f>=4&&f<=6&&!left&&half-j===1&&(__MAP__)[f+\"_1\"]==null)return;sh.push(poly(p,colors.shadow));var _sd=")
.replace("var noday=has","if(_fi>=4&&_fi<=6&&idn===1&&!has)continue;var noday=has");
for(var i=0;i<K.length;i++)s=s.split(K[i]).join(D[i]);var o=eval(s);if(typeof document!=="undefined"&&o.graphic&&o.graphic.length){
  o.graphic[0].id="thBuildingOverview";
  var attempts=0;
  function findBoard(){
    var hosts=document.querySelectorAll("[_echarts_instance_]");
    for(var j=0;j<hosts.length;j++){
      var host=hosts[j],ec=window.echarts;
      var chart=ec&&ec.getInstanceByDom&&ec.getInstanceByDom(host);
      if(!chart||chart.isDisposed())continue;
      var option=chart.getOption(),graphics=option&&option.graphic;
      var items=graphics&&graphics[0]&&graphics[0].elements;
      if(items&&items.some(function(el){return el&&el.id==="thBuildingOverview";})){
        bindBoard(host,chart);
        return;
      }
    }
    if(++attempts<12)setTimeout(findBoard,150);
  }
  setTimeout(findBoard,0);
}
function bindBoard(host,chart){
  var painter=chart.getZr().painter;
  var root=painter.getViewportRoot&&painter.getViewportRoot();
  if(!root||root===host)return;
  if(host.__thFit)host.__thFit();
  var observer,pending=false,style=root.style;
  var previous=[style.transform,style.transformOrigin,host.style.overflowX,host.style.overflowY];
  function stop(){
    if(observer)observer.disconnect();
    window.removeEventListener("resize",schedule);
    document.removeEventListener("fullscreenchange",schedule);
    if(!chart.isDisposed())chart.off("finished",schedule);
    if(host.__thFit!==stop)return;
    delete host.__thFit;
    style.transform=previous[0];
    style.transformOrigin=previous[1];
    host.style.overflowX=previous[2];
    host.style.overflowY=previous[3];
  }
  function schedule(){
    if(!pending){pending=true;setTimeout(fit,0);}
  }
  function fit(){
    pending=false;
    if(host.__thFit!==stop)return;
    var doc=document.documentElement;
    if(chart.isDisposed()||!doc.contains(host)){stop();return;}
    if(!host.clientWidth||!host.clientHeight)return;
    if(chart.getWidth()!==1910||chart.getHeight()!==920)chart.resize({width:1910,height:920,silent:true});
    var rect=host.getBoundingClientRect(),sx=rect.width/host.offsetWidth,sy=rect.height/host.offsetHeight;
    if(!(sx>0&&sy>0))return;
    var left=rect.left+host.clientLeft*sx,top=rect.top+host.clientTop*sy;
    var w=doc.clientWidth-left-Math.max(0,left),h=doc.clientHeight-top;
    if(!(w>0&&h>0))return;
    var k=Math.min(w/1910,h/920);
    var x=(w-1910*k)/(2*sx),y=(h-920*k)/(2*sy);
    host.style.overflowX=host.style.overflowY="visible";
    style.transformOrigin="0 0";
    style.transform="translate("+x+"px,"+y+"px) scale("+(k/sx)+","+(k/sy)+")";
  }
  host.__thFit=stop;
  if(window.ResizeObserver){
    observer=new window.ResizeObserver(schedule);
    observer.observe(host);
    observer.observe(document.documentElement);
  }
  window.addEventListener("resize",schedule);
  document.addEventListener("fullscreenchange",schedule);
  chart.on("finished",schedule);
  fit();
}'
        + N'return o})();';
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
