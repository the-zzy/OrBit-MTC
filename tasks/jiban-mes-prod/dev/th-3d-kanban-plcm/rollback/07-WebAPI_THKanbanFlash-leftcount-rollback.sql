-- =====================================================================
-- 3D 温湿度看板 · WebAPI_THKanbanFlash 回滚：左翼格数改回 floor(n/2)，-1 楼恢复 7 格
-- 目标库：基板 MES 正式 OrBitXIZC（jiban-mes-prod / 172.16.9.111）
-- 来源：2026-12-10 procedure_pull 拉到的现网原文，只把 CREATE 改成 ALTER。
-- ⚠️ 回滚前必须先回滚台账（15-…-rollback.sql）。
-- =====================================================================
-- =====================================================================
-- 3D 温湿度看板 · WebAPI_THKanbanFlash：-1 楼由 5 格扩到 7 格（3 左 + 4 右）
-- 目标库：基板 MES 正式 OrBitXIZC（jiban-mes-prod / 172.16.9.111）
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
-- 回滚：tasks/jiban-mes-prod/dev/th-3d-kanban-plcm/rollback/05-WebAPI_THKanbanFlash-floor-1-7-rollback.sql
-- =====================================================================
-- =====================================================================
-- 基板 3D 温湿度看板 · WebAPI_THKanbanFlash：3/4/5 楼由 4 格扩到 6 格（与总装侧同步）
-- 目标库：基板 MES 正式 OrBitXIZC（jiban-mes-prod / 172.16.9.111）
--
-- 背景：本过程跨实例读总装台账（[172.16.8.31].OrBitXIZC.dbo.TemperatureDevice）的
--   -2/-1/1/3/4/5/7 楼。总装侧已把 3/4/5 楼扩到 6 格（pos 1/2/3 左、4/5/6 右），
--   基板侧不同步的话，这两个入口会把 pos 5/6 的新房间过滤掉。
--   总装库的 WebAPI_THKanbanAll 是同义词 → 本库的 WebAPI_THKanbanAll，改本库即同时生效。
--
-- 五处改动（与总装版逐字相同，只有取数源不同）：
--   1) 房间台账 design n：3/4/5 楼 4 → 6
--   2) 挂点上限 LocationNo BETWEEN 1 AND n：3/4/5 楼 4 → 6
--   3) @Slot 锚点表：3/4/5 楼各 4 行 → 各 6 行
--   4) __RC__ 设计格数组：3/4/5 楼 4 → 6
--   5) __STAT__ 方块场设计格数：3/4/5 楼 4 → 6
-- 基板自己的二层（floor=2，上限 13）与其余楼层不动；前端骨架不动。
--
-- 回滚：rollback/03-WebAPI_THKanbanFlash-floor6-rollback.sql
-- =====================================================================


ALTER PROCEDURE dbo.WebAPI_THKanbanFlash

    @OrBitUserName NVARCHAR(100) = N'',

    @ResourceName  NVARCHAR(100) = N'',

    @UserParameter NVARCHAR(MAX) = N'',

    @UserData      NVARCHAR(MAX) = N'',

    @OfflineMin    INT = 180,

    @Chunked       BIT = 0

AS

BEGIN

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
                WHEN v.pos <= v.n / 2 THEN v.n - v.pos + 1 ELSE v.pos - v.n / 2 END

    FROM (

        SELECT q.room, q.sn, q.floor, q.src, q.pos, q.n,

               ROW_NUMBER() OVER (PARTITION BY q.floor, q.pos ORDER BY q.sn) AS keep

        FROM (

            SELECT LEFT(LTRIM(RTRIM(ISNULL(u.loc, N''))), 50) AS room,

                   u.sn, u.floor, u.src, u.pos,

                   CASE u.floor

                        WHEN -2 THEN 2 WHEN -1 THEN 7 WHEN 1 THEN 3 WHEN 2 THEN 12

                        WHEN 3 THEN 6 WHEN 4 THEN 6 WHEN 5 THEN 6 WHEN 7 THEN 2

                   END AS n

            FROM (

                /* 二层 —— 本库（基板正式） */

                SELECT d.SN AS sn, d.Location AS loc,

                       d.Floor AS floor, 'JB' AS src, d.LocationNo AS pos

                FROM dbo.TemperatureDevice d

                WHERE d.IsActivity = 1 AND d.IsCancel = 0

                  AND d.SN IS NOT NULL AND LEN(LTRIM(RTRIM(d.SN))) > 0

                  AND d.Floor = 2 AND d.LocationNo BETWEEN 1 AND 13

    

        UNION ALL

        /* 除二层外的设计楼层 —— 总装正式库 */

        SELECT d.SN, d.Location, d.Floor, 'TV', d.LocationNo

        FROM [172.16.8.31].OrBitXIZC.dbo.TemperatureDevice d

        WHERE d.IsActivity = 1 AND d.IsCancel = 0

          AND d.SN IS NOT NULL AND LEN(LTRIM(RTRIM(d.SN))) > 0

          AND d.Floor IN (-2, -1, 1, 3, 4, 5, 7)

          AND d.LocationNo BETWEEN 1 AND CASE d.Floor

                WHEN -2 THEN 2 WHEN -1 THEN 7 WHEN 1 THEN 3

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

                FROM dbo.TemperatureDeviceData d2

                WHERE m.src = 'JB' AND d2.SN = m.sn

                UNION ALL

                SELECT d3.temperature, d3.humidity, d3.StdTemperature, d3.StdHumidity, d3.RecordDate

                FROM [172.16.8.31].OrBitXIZC.dbo.TemperatureDeviceData d3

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

        SELECT * FROM (VALUES (-2, 2), (-1, 7), (1, 3), (2, 12), (3, 6), (4, 6), (5, 6), (7, 2)) v(idx, design)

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

        INNER JOIN dbo.TemperatureDeviceData d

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

        INNER REMOTE JOIN [172.16.8.31].OrBitXIZC.dbo.TemperatureDeviceData d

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

        (-1,5,370.6,583.2),

        (-1,6,321.5,568.2),

        (-1,7,272.4,553.3),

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

    ;WITH FL(idx, floorv, design) AS (

        SELECT * FROM (VALUES (0,-2,2),(1,-1,7),(2,1,3),(3,2,12),(4,3,6),(5,4,6),(6,5,6),(7,7,2)) v(idx, floorv, design)

    ), C AS (

        SELECT f.idx, f.floorv, f.design,

               (SELECT COUNT(*) FROM @RoomMap m WHERE ISNULL(m.floor, 2) = f.floorv) AS n

        FROM FL f

    ), B AS (

        SELECT c.idx, c.design AS b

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

               CASE WHEN rm.localn <= b.b - b.b / 2

                    THEN (b.b - b.b / 2) - rm.localn + 1

                    ELSE (b.b - b.b / 2) + (b.b - rm.localn + 1) END AS p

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

        CAST(N'盢瘁哰欜絩莹摣榝乣丢倀塊絻亨屢緢早棒坞衬袡禖蛻紻皚賓籉焮代倆予傀亸冎嘘簹玀壇嘈丂蠁尲予乀垸瀊渀蝀榛砒丁猀梄舀昱穹溂誨敢檘怠謽苔廗捏弹挵族恟謍菵渎世弐臗嚖絰玱葷榛稢嚈哶望缠仔喇慈煩诉蔶枛湴卤抆桙稢溈蛎蝠芛榖癘夈焢廀儓婌灥嚰擒朚穤瀁一囅琸侉吳嚙瀬珈呶欚稢庈呗渞丆噔瑷晘缨仈烃娌稰拈兓娋茮狔嚂丆缁廤侈一吸乢绐嬍缬廐烃媌稶蛀焲叢一仔佸一場伢幀對缬什侸伀稰蛀膒昡吀绌儲复耶搀丁宀蒇币烀孌般簀帅局吴伎一渋丗砀丂寀了币兠婋稴搄丈屁瀩筴虃乬渜澔敂泊獲揑甧嘛籴俌擇欚瀨犈惢晛癰瀔帝嚡樀庠胧栘聡謍摆幙癴狀惒屌萹狠惲娌睽俴暈媀譬筬摧椚衬媈脲嫌艢因胂欜絲掭熦囈瀶勝熆嚙稬螥葖桕艤瞡焓婋穽谐市婁葤很腓姡戀廌葆尘灡媰撇朘蕯缉畖岜縱萌帀廂穯垽冧擝欸蠭縄蒡一殤宨傀慊蜽僤晜腲澕瘒丂脎埑璗柛瑩濥蓂欖睝耈帋榅椽篑愅夗楴担叓嚋舣径呖娎皁娈憀婌丱噖繠婈聡徘熓偠儀拄焦渍三娨吣嬍脵纈蕂嬖誀刀慰滗佳娜元婋蔹犰蘃乸缂狠嘂丈蘀簀币杀乣坆噐丼瞆昃慈澀伭嘘倲暌猲勅亘佀琱勝兆渙乇刀易丩脅罴怢婌疑刋脐爌世师掷溌仟刜叓嚋獬徙瘗丄萍罴倢檝籡俍琗杜偮乎昐串缂苈晅仓舀衈丄岠伀囄朓丠薁一憐咤伀剶蘀今冄嘀焀娋碁蘊屐瀤滦僲儒涎蘲憈瘸剡匀仐藣娍严刎湀暌茵勜廘一佦丂晀业老勀咩乀蜣倀丽扠企俒乀宍耬仄菸渀乳刀蘓东焅螕敆檙肀嘄熀娎箁帇煰暙猳琁渀負开厂丐擝誀嘅蓠榛莀刐儀溌丹汀不诠儁劈焃犋劎娌璖曜蚁嘑諸侀稷廈胃屌嶄刏蕀渖傇剨攤晚穬満呔殛艥宥吖嘋潳容胗杜睲萁帏屠伀绀昒一簃什儓槠吀暌膆婍缷堔希癤倁篐冕硡刂廈兓婋覀丑儐碡唂懂幀孍缬仜又澀丗栨乍娀肁币焠朙猸砅丫晁蘷枈瘖亳萅殈关寎亁昄溉侀蔱媰儣孋榁丒儠悠匀珐蔆暗內丢丰氝稢簄九蟠伃兪湀暘聦勐殨什灤嫁昖仠茅殘搳曎要娆呀暎乡凢蘐丼袁爄瀘漀丑戜哧杙睦掹嘆仵熃娉焠婟倰埒皀乔庀娂蔰晘側嚎丠槜兩嚶繐屈漴囍蘖主脃掔煦綠儃囈然溍冾戤憆杙煦芉胅漜匑蘀昆二檃专哠塠唄惢晀佁簀倁帟囡一滘倸乀蘮怘丂畠匃亖蘀伪悑丕擠葠吃亞縀獍乎瀠丁娀文一儠嶢一僶材佢簀瀅繅澢謀澔倢簹犀磣屈献蛤恺妎蜪肸熒始籹犆僧汉璮蟤悒禞蜫蚹禒嘫粹犌棫籉瘮裤悪妮嚭吩倚帀濎了嘄焳枢一曈壨一嘲勮一灍似尜丑嫀憈丄煀慢唀伮縀瀍乳嘀曃三咁興田擎癥抈柎蝤抓犊昂主猅傟豛癠妃帀衐蝠禂簎一玁玘豇蘹丂攄搂圮漫下丌豙玤妄一砀叡伀灠虨下圁桶剸一喆佾渐燤薁縁提够虻仩惃岞稰叜堈佀縴绀撂渙嚾瘜儳娌耬勩嚃义蘀瀔帍嚁瀣掙兆幠吅兲渀灌俣昀蚳乸茁仜哘滀仼訜菵愑敏譽皵乃猄棞瞎滬亢刐登甹再丮繀糪滦层亸伀禠膚祙粠唀仪繐特璽萳瘫丈甅蠛屪瑤妃娀瘐螨册劖繐焹璲簣盛与猄籿籨滢为戔袮螦暎怒縘燀惦屮亸伀趙趚瘈正刀搐汪溤炂戀池獮拦屶亸伀垴冚螩僠刀瓼屩緣袎娀暰螤冃兾繐渹璂瀛瘺下蠄棚瘮漩仈戌豘炯纎娂衐螭劁剪帰濬勦砎七垠丁怠泘伀禠斚月岣匀薘禛濹冒侦湀硬壦岶亸伀殭榚袨僠刀蓠豪燠纎市映蝮劷堎丂絁玖僣噛丬猂峛噋串昃斖登稣伀炐瘛丅澃戅僨亀痥擪剨亀烥呞叨焀亰稌曫籹垄帅襐蝪咻簎一竁王烧噘丬猂蓟曩丝稁咎佨湀九嘄晫妡倀趔桚御倀禔昪斠娀俖繀簪賥尖变伀掦趖褛僠儀撌汛滯亼昐袞蝥岼冮繀烹玑岯月佀仧搊裾澠伦稄瘊菡企撜圊亢撁帀恨漀丮戈衞潣乆戈螞湯乞永帝蝀劯售渰硬臥砒縑祀玝悿媈伀箸綖梪垤丁乚昐丗蔁擎僨亀胥撞剨亀痥呞叨燀仫帀嘹並禀刃睰澧仫娀昹从禀七眀屣七冮瘀丅禄布僨渀仫栐丄裠一佺蛰为昀谒不突玩屯虪为攁梂岸乀厔籆与厠刀冮癀下禀布剨渀仫蠀縅敂穽坬挲挓耭纈蘒丁暀丠乸倀瀳嚰芒蜐憻萂乿潁疱咻蘪丂甔胯屛瀤觤塎圞嚨瀬禐杋濺庑为帀渨丬帐楙祹冐乶帀焗交昄蛾挠刄涔礻犹内嘋硰玹纄娂衰螥嶓媶縰煭揦瀎帶螁讫熚堩绡倂棄蝎勠分妘瘛特袏帀褰蝨綻堎縂禀玀峷月伀秦撂妾菡刁壄汘窮掎刅祀湣世瀄帉籀厱人帠篹厐会帠穹侭佺盀与褁哦艈湀九刄柈攡倃覔榻次倃疔枋焠崃埲縐筧誆刉栰澤偼訄盩洡伂屬圛亟撀帀痈漀丮耀丧御一埲瘀丗誏刉砰澮偼樄睚洡伂岌噩亟洁哞痉渀世耐丧妡一埲癀丑誀三叨熀呧戄嚮敡刀擤汙禣妃娀楀蝢冉旆湀緹玙蠛洘亁珥哞佨満侄樀癘下猂粯癛丑猂粃瘚丗莌威蜠蝣劲欞丰礣若琎丳蟁媊妖嘻仠甅蠿屚甬莎刁睐湨世萄帅瓀厅人帠琹厤会帠狹侁佺曀丝堃撒襎瀠刂斜昘箹嚄娑映蝨冴坦繀瀹玃賋皈乀宝栆币敠伀傈癛下猂貃癘丑猂聫瘚丗袀一萰璠專櫌叓枋籯寑璕杞耺勜亸一偗爒昐僿瀀各币征筡羥喖聠丈狌凈一唹仲帐孌誉昀蓠檛潭垱晢偐萀堤溺譢倊翴疲咡圀筚渐夌貃刀煀渍乹搘市擢夊亖虀丧蔁滈埸偀稱厴蔦桙衮仄袸漂丣渄儳团一滈庈丄潲刢縁溜弈刀暂剽掀乄摑泏衷狄儓夌表囤愃够熀湇敀柘瀺弌倣潋塺栈产橠伊翴瘲万茀蠐币嫀怱亂縀漌丠昄焣嘤一仈倈乀缴堐渆婀蜰搔縈噠一仄倘乀茱堔渂廠一了幠夗譩蚼炅浠且埰喸丅偼忦丁溟扷縀昧匝言尉佇洀羂婑旀潹傭乮瘀匝訛斕梸穹瞂誐胂嵜獻枱蓄槛衲菬僇晛啢丶渀渙丈婀膧敖脬羕葖欘牥苩愒澟侁言栖习舃犥旒媡一殄儨劀荮羱懖欏椿睵爓檜蝡犹收俠嘀庠肗欏椺菑癥不縀谥缼柁潲濁蒖巘莋帀佸乀贩研一岀垅蘀惠椙筥螕蕆洜楼睵莳擡一枠漨唀籴濌吖杜詼菭憷枚簨潭揓嵏舽庹喗杜吩强乁汝獬嫽乸亀蜮仩婸渀丮戄烦詠匃窤葧檛倨廞乱夌譩竀咓漏丛蘸擂榙艧管蒓壊稩芭癃丅椆莥掵敌儻侊丐姛粋一藐婡威芄瑓汋猿犹傷杊倮艂乐洟眰嚼蘓両殀一吰喠一垌坸澀仦爘傇夝穥垰岨佀穲羼斒渏何塌网臦儁纤摢渏乞縘斂擏穝侐么僀譧拄冖歋笽拄憖絠愖匴挄族孟伅菵夗恆諵珵愑乒个一湓上訨叵幋屆諵揵徐技娀拠擏倢奎昀厳掁下垨湂僗射亊葠伂乆蘀亶涀刣篘満嚾砐丁蒠伂芈嘕丟后證捴泏襽珜哦槙籷吀渇嵀婆蠝縀憀吽朹仨亀兒櫵蘸澅丗堀縊幀屆廭欈乀穟蠁东旁睬滱昃丁礁嚬拨儀瑟曵苄旖睬罵珲瀛义稬珵教繼誰攥擏呝伒渀渞乃癐臇榗活篩悲旊籲揀唷堚缭暤倸什湫螤瘆乐溃币蔀嵜祟瀑潬旀眢谀並旂腰佭揓嵏体呪丰旊睦而縂桀譤京俈乀欱栅渂案豤勴灣旉物英珳塛聟譭咕奙欱苵刔擔祟筵旓渟伮谄下嵁聟苭晧义厀丅么澀休蘈扄渏丄刌莔旗嚆丐哐尠倂基亐垝眦柍璔桛乴氎潑垉舨櫱灦堉譧珐僂嶝瑵溘敒湏刑訤唦檊總囬懇漞儓嘌肷塊莁刍愐渌其渜擲汏聛獵昒仟琂誘蘦仦琁亘惨亁謽嫴仸一伮乶庑枊紽拭蓆杜吠峚縀澛丸瀀为垂眦庹著欜儨举渀渋朂縘症嚈眩埠旸乀睯堜丄搠嘁伊蘠丞芄縁貈一乢娆縀渗俖縀皣丈榄布菰壊瀩栍帆嘢嘀譬菕娖睝芰蛶丅缒獴憲晓癴芹吖妞繡翁喖湊兴嘈悖溋世爄瓦厢吀滸冃垌爦蠑丌浀岁嘃廩一伿係映估眂囨瘒匡美刃凰澊亗爄儗睢刀埤悓岊斅嘄涸潀丛昄偢寢圀仚縀潊上簘幋塀伩峎縐嵝往刓惑完紩抠胗塙礬滵胓墙佷婒縰妜瑡琁潍嵃腻知啳構瑦睥撳够傒帉熨什謡更瘦五岡帇櫘伀譓竀茳耤儁筌悲烊侩娀昅乪誅渃佈什蔪窭蘦五憔戊憈満侉言晓丂憆一剈珀侠蠘渙淡丁仄儸一听咪晠丆耀琀币簦匁丮晠丅安嘁楨潀东蠈一墂睷曬灦堉塦互庠妙睨溰胧槜色尝幦夀噥籮嘡丹笁徔亘一偽嘲渠嵕典及湐婏瘿篠晅七笂苄處丌蘂佭噓七眂溼癢丈眆仨胃嵕扸楮晐丝礄識愢溟却娄烧襠氈他蘀伍謓纥甲構睲莝斳够米翌琖櫘墀蘀盩乀琦砀丠噀嚄嘇椘乁譍萄乇硠伂吾帀澓剙娐凔夌佺歪幠嵒褰缤即擡一弤痈乁譔耄幀晈腢芡胔擕歉窥千沏琦皠凗夕譃猤藒妛物翱傇侠嘀围吢杙灟嚬嘇丰碃丧厰吠倀荴戳毠丁弈疈湀圄怈縎嘠倀纪渐妐咀帀傸七乂湢縠棛啥綶渐妐妅渀敨丅乂噪嘰七争幖侈湀不舀昧俯謁侌廸佀瑆暘胤溝勔栀乡局傀嘍嗸乀詼怅彟凡一枦蘰乡椁伍蛈什物芥瘗唿娅犱懕婋熁万勀拠倇兊帀漊举同帎愀佝会湀垉木曵很乀歌怅縙摀謾勀俈瀁乀簄丗怀趆娀冰堊啈冊蘀伵谁什塨乀萳氀丆怀璇昂叨偀朽芥男杋畤侕燨湀任蘀癄倊妏刉唸一住圲噀伐妆刀合乀漻倄丁觠丁瑦帱嵈崽吁帧嫀伶个丠洟偎普嘰三眅珴呦憊澃刁灠漉兀瀔乐悀梂帉蔠歛牮氕丂姀璅昀僀嵑褰缐虃七褁弐堨厀譇蜸唲桛獣庡炤夒刨劭炓悊褩琌縎胡刃庴揔忏劀娂睸亂穐伔艨伀謤激瓂珠吃荀脃戎爼堐渆戁礫庤厲渔亼昄偢侠儈串滐桋牮澕狷堙耢讉倥枠企笔瘵丆欀尅丂浠匀揌瓆槔呷啦昒伢蒀威摠彏佛仢繐堊祴狄瘒偍球暙倢塡倀芈凓礠娃枼瀆妙籯羍蒖棘匩並丠杊丩媢湠槜筯獑甆删億串丐槔撅万匠噠匈荨吓權丮膊帑櫙沈七厠薢伀梾縀湍傜瘀昅丰綂列亨什潤发噖乧缅仵憳崜斅帀刨一剱吒渀溚举簀丁擄歱盭灦梉萮羅敖垙怦搉渠泀衸堌丁嗠丠揤仈亀欱庩蓨仁脮篥虒丂芀樝烀晛獭盩僦侠一埴橨溂仃瀔个绠伀倂缠嵒楹荁情嵔氯菉叶攊祤嚤乘倀紤抸斆曙夨氅个嚀宂嘫猐垉嶀訪悰擔欱嚭珲壈礠筄愥渗傷昔擷朚縠尘乑捀妀丅厀传嘀忐凗峌艴竱蜔俪舅篑悲捊禂瘃倘亀艛埑敨丂捘乶嘀偟纄威呐嵝帨琢帠塕師琢幠塕紩终蓂嬤一坠光一佘仒幰欚瀽纈哢湝叱娀昇丷脃翑匣舡一俌嬈満寀帀晧佽怉孭敇妗筸徔昷世抆瘀斐椋睴囬啇榏乴挊丰嵝色堁渆唠一唊瘀伟窃上厰熠倁荴撓匠國夎昰丆複矡呓夝衹葈縋奀謸叵滨一兹坲蘀亭疀橳愒夗物囩璲挘繩欉倦沋蘺绠攲椚籥矑倓夌籩珙收暚獬老帀潠丁竨趘渆徣栈缫媁稲矈慃够綁专膠暠倣讶瘁地媀媑吸漈樌气俽嫁稳狄嘃嗣咁溓篈亄睽窰夨一唸僆丐氕羁丂憐穥倀倪嘀倅蠁暈熈滄燽戌琖嫙墀乲稨渄憑倀耮杁艸缅蒖榙嶀婌仸亀獖俉帨丈剬乞縐敍掀訂荸灀嚗專伋攥七濐菈一入孲蘀件檃不葐攢伃戞渐嵚炁嘀胀橜嚀舀愠夗睢囵攢旛礢瞘蘖不脁揅罈一佬蛾虐丅暀乊炘渄丄砈繫慠夑屒蘐偄綂瘅倈乀聛堉丹櫀檔一蜘渀乸言瘦亾例娊撐夊兡乢蚠仛眃纥攂婤儀珌僂牚丱娀瘇刷待丘擀剠愆奖渐栜榈帄烀岞茵琔帢婁焬埕男袠且趲虁亶紈暵惃岞筰嫠篸佀筡箼焒漌僣渤僖壜舳嚰膧炌僧虈掶嬍譝誱擦槛腵讕敦檙嘺嘲庐堐穴亄烃桘匩于帰槛獶山渂槀艵堹丂婀炄刀篸狁丟栀縥匠匇乲繑杜譬苴癣俍眀琠币堂穬翐牢擓硦搉底員一变薘乂琦栤伇冢一地矘俀睬苵儒旋佩堆縀湗很爄臆坡匀议蘀剥溈丁枸丄乩款湰梙稩莥揳渚乾縄咖荠変倒虰丌往乄欈漄亳縀噲劋冂七奸潂且樄擶帠吀佂嘰丄瘍瞘僆塝謻珵旒塟丨橂帀澊彟尌渂牡刈瞘惆殙箊七脈濄仉砀渋噀婆萍彈傢封分地举訃绀旇兠伉敎幁嵏稽徥勸渀乹瘼攧杏瑶折畦欋聡掝蕆傡刀誸珵檞傁娂疠垜儦嗺蘀塎舃芅臓浡伤暘嘒丅簉掜畆檖蠩菉癳七瘀萄渟噀聺尕渇堀睬瀁佯映伀竨昇丘蠂埨嘇乌咇戬琸渂刾搼幐氁艛筵摓蘠嘌羘珶壈穴螔蘢仡謅劄惃妙垂与燐灠七徔榨澂佸瀀庠几伊分渰嵜恆倁縅桀癦揈怨潁仯袌渮檀猬码丣征楌菑朕亼認刉甸乀歴氡七夀媈婑动渀塠瀘佺擀莀昃提欏睽嚠昧倬羦帄繸猃勝昀昆伷' AS NVARCHAR(MAX))

        + N'舀偑湍沀萺吜乻孂稲矤摓婋刵泖帐尌綆蚎襨潁勎尬繆硿嘀分旐溊併同伂汀纁渹摠檏缨狌僂滞崰砬灞嚢嘧誆蛀垞耀萀侲最厅渁氩畉乆樀癦丑妶嘂敐婏膆乗搰宥则泎渐垉見渟很丆兛溾湀嵛褰莸忨丆乮牺蘡交侅丠瓠喠儈滮皀丅暀嘠昨乀蕻萍溩舢万垰愉仅睬溰蜖下眀豉渂桀謩琡澘擡伙槾昱唕謀萑渠礠丂亄燸滆幚堈绺几伀纤噲丈徂分倨満上尔币垢匀咲昐上宅渀侘炀乖倔渝撠匀为蚐丆肏刀浨激丳谄渀啢倀纤瑒両丁枈师渀伋堐帐檥倀翰儇瘠戅佮昐剷萁潴吘満刔琈幱嵀乥坪噐侧榌娚劸乄譩尤幮欁笿盄畃你倐乎嘠倒璂丑仈丂刿圂帑敚要剬胀湛世昄偢篡伐莤嘅唏程莄瓃櫋絴叉摶渙哑帴蒔樜潬翥蒔欜漨什瓈仂褰翀虓凣縀堑绛栃漽佭受汋瘽誹揵曙假聞帑朒肀丂喐祠匇噢渑垉庅昆烈乄歹栉渄曀萬搥币夀剁堎帑敞侀嘎胀嵗犀娏懐嵏十媦瘡加嶂渀憱崚贰媠燖堘睁蚤哲晜督珑懗岌也乒嘀只垄剅斐渊伓师膦濙並戠熧嵝謽认悃帣倀翔吲褢丁拀仨満俞谈帜汁謽围凷枠伀玘昢塭撅娂灠堉偣婺一溞扠娀晆仂蘀堑但曀羇下薀詡伂皤礳丣俆渂僀妚艡埑肇溞哢娄藖泠候枤傆眠丒柤矨渄嚝氌徺毀圽洞帀渞亊爄凶砠匯枘吶嚍为咢瘰奜缌皈耣專潥囑瑆峈禊嘁歸丁佷蜞渀湑上簄亦椅耮枕攦櫙坨莵呖桙艡羕薖爏且済炒潎世済悒澟共砀庾娡丞侤讈丆却寎晀丂膅不璐蓡吅莸哃檋眽塡串槀誂乸琐侠倀嫂渀燜儰嘌厷敜窋戌剸佄謽滴臶湛丢砘仺匠儀暘悂湘世萄彍槁琦玄喲獠倆佒帠嵞匨兪瘁介眃蝬取垠伏硎帀瀞夆昀晶上市宽噧下沄時嗐氋缽盈噂凨礄滄膳滛侚堜异掠倇犊湐妙筸诠蘂偉琅犹惗媌瞃两薀薢儐珴惂牘乇砜弆汀伬伺瘠丒纀切瓨燀乾一朣专縄珴憲爚倢恀渁堀蠩栔丁嚠吂嚎纠堗穴羰咒榋脬氍伩嵀技庈淸溁曍琀丝枀趀噉予亀稽嚭予乀稩谐渁欀繯蠅币欁繯狵悶俠吀乲瘐宬沁刀亘倀猽檹僗奛祮谌渀堡匀讈商槝佭亦瘠丂趀幩惐奚祳倐渁塀耬簙下毀涂刋惀溚亹蘀昖丮稁双眸亀謽厸堨亀縿囨予什耬蛵蘦丛榄昃摀椙艥侕昲丅劁丂兘湀俒氐侵庠儇乊幰桏脭嚵傗溋乎舔葓櫊簬谅帎椀伫潲蘀与舂侽嘗东貂刃狈係譫埬敖椚呤窂噠偝帅蜅剔拓膁樗撐泏潢箍摶硠唗瓎乐晋睮厵蘆不亀帉罈済挸爌商杛嚀娀瑰桜乤丞丰幞睸砅倾汀嚄嘀硨清焪瀀潻眠倄楶噡伭嶂言纈濆啦而澗啠市绀撂娏琬仵僃嵞褰翠哃譡七忠赘伀譤箰喅憠吢箔瑅欋畡者溿噈睧濐蔦毛簠殕怇檑絲濉耢紹玺哃豙綦诤倶耢湊丬搈滃歁總檡肖渎獨興懓湏丘氄怇汃用庱惆妙罃犤惂潝曶爀虖圈劇临倠惠倁埀僂祠栁廨僦夞絴矁瑃汋蠬仩胃栘穩垑瑗岛兵绶嘑俦謄澄瑲湋佘爠惂嵛褰羴吳蕡一厴絈湄丛怈渆旁焨荭取渋乘怀清朁蔮庱僦滚洈嘀昖丒枀嘆傐残妁刀柘亀稩匄仈湀価萀俱儠刀漲帡枚嘨冾幀泊譢厈媘万乯伎渀漝上刈懔漐上稈臖滚上怄帇拀刽涞繱暎繛杴偢渊丆琐俜甠伀劰蘤丅咀一羨乂總各丁崠伋乾晐乂搆仵熳崕剫凲渀漕俚樐臕據佖唾噀吸攀萍侍揀梊扣拐娏嬻囱佈漀久舀晄丑儁囵侈俀孛筵爳垉剃煒丁滊三耀濸傡伀媨瘅吰愀簅律塀伬亾繐汜灭羽昆堔琅嚘懓嵏很戀潈一嘨乖蘀丑謀瀀丄贠億枤炆滝並縈症潘三蠐渎倡万嶚渒崞澄一冰袠伣儂幠嵒癷箈斥赢企窤昣伌圀栅丟恀简删灠滉剢尜丁夀禀上蒐蘠両圤旨渆乒帔凕峌詔栐帉峀剔侪溠嵐癯篘捅塗倻怙丄嵀纃樑伨亀縿櫨付伀礩翈璒櫠倂侦渀澐乩昘凔峌詆弄咘一剆侦亠嵓癯笄扥塗娻琹縆务倀仼膣兡倀侦嘐亴瞂丁狀桡刀荤脃摎历三厐桡堀茠哳棊杛獵冲溒亣砤丆勢倀仼冣冢刀窤咂怋窂稁儨澀专堄渃冡刀窤呢桋熃嘍堈佀睈埴悷漏俔縌蒂嵊莄娅烀壙刽剞庀噟籧诐哶欛犀両咐傡吀暘怢欚筥态帺勡堀庸攧柚獧翉嗇潊专舄哳怠倄丮帐塊肄嘹撐够羂稗冠夛佃朹舕岔穥耄乡桄畮挵敆岘譳蛭莶孍潝萐翊楀牯俕灈溇万蘔呒樞聯氁仹堀床帀臑塚般媹擴樛腯垕擴檘譤莬蘇仨墇嘁怨丄倿业溠柎絬厉哆栕腩堑潹诡儎螼戲瀌贽堈绛旂兟諅叵桋洽彽瘅堁脁勵彸压暞視昨畹玐谿豘禦峥擆蟎蝭熍蠂聿嘠挭搔曎蝣語薖枸畹玛萳籛盧姥梾倈刀羡禖枘瘹玩氯豚濧姥倢挸之覉倚渂盅玝搣籚獨埥擎蠎蝬抉喖槊瀹咇亂彠炩哥擆桎蝠貇妖栊濹玠炏籚犡溆昀硡蝭誄斖棪澹玊肓汘礡珥摒癎澧丠刜梙煹玣塋蘋丯开簆丌爁玈堻器丈崇擶蚾蝫厑谂帋燀交儮湀瓣嫥栶倈俀徎疖榸燹亙僾帐篣妀布蛀蝫枊倚縂焁玤氣汘祣趀刂蛀渢介稐昸瀹咥亂湰簢哥摊囎渠亿瘄埸胠刀栤籙穡溆樀嚐蝣沄禖坈締伀堠蘋串唄撪噎湯丠興胅減乸訑菴夗乡瑎市瀒痝耄炷欀蝲搁溴佥同穾噲丅謄厍蕆湘祠舀嘷丐掊刉潨滅搬尨罣慠圀曞晱专咑乆蒀囡伐坶昑侤稉仵决崛落绬晆伐簌廵炷孋猫纩烶峍嶃婉赘溁覎吐庻婅脺绐斒岌穮埠膣完稶埤熣浛墇婰蜨灂橭琬凒菠塀羺噡仴檈庮呸三噛搒癑儎缅绐疒欎梄乕慠婡崌倲噀姴缂荴蘇妓悅婳俨亀衸仐姘亃祴勄焨元瀺熘梛粹皦憈昸嚊薄干萰曌牣萍脅篣东仈艸狏檷堔帇緢伀狤裓丯耀豐渋婀茲倨希籀亿儂帀繉亾瀜僡枀岂昉熸亃譬宔盈丅剬塾一潛咮氈僞摀溈亷冨义睛封倨淠划今瘀丄溈昴唈一剸识嘀仚讀一敀簠伍护瘆仚膃刿挈伀譥纥蓂匡伀剦丐浛趆亪廨滂掕舐摓夊卬獦帀渚狁琌恬曠儔斦丢椋儩丶繠桖譝箰蒕信丁垐幸渀它合万巀喃爀猘渃亓倨三泀媃橆憠巙蠱苀嗗砠休蟐癒丌謃抄僆灤刀殞療割讁渀券丌婧蓢瘠凄猂篵蘃剰簀尉伜椀沀娵弨佄稽纥喂渊俎爀昦冋稁殸勨一坵冞丑榋薄嘐欈一噴啂蘠偨謄篐撕濗憣蠈一榀蒃剺掰滚沦娀蘗冐覂嘀湨丄关嘊縀準粣栀伨娀螀丕乨滀乲刐憳崚偳侮縰桖詝倀令垠儀莤傕渋丅蘄哳癠倩乂蘐丐漊亱僇多穹羘喂澡儯荬情炝仃倈縅孠上仄嚈刀耿什膣嬌脫囌患姚脨亵弘七內绞嘒勩猊纭烶岌祥莰傂楠堀嚴炗椊瘯莼攢湊婫搄丄膡伀彬蘆丱甄佭揓濗膟娀癆乩稁垸掸伀譳瞸蓢豠舂抸傣媊猪溭僒壝睬蚨傶媊航抵患壙破莰撒墊祳媠患奙筴盌蓂桊砩媠炧滛簶戀蘧丩莇丁肐杠倱菌愒袠一亖冀嵚豩諀撓婋眺犱懗多警箤儒氋眽嚭臃巜祩盈攳婋漬勵憳崘舽勬肶塊議讄兂漋乞娜傆擙歨庱蘆単爂杭嘆丁蘈罵攂夊癣侜侈渀捰縄呲吠一垜侈潀暅丄敒糠倏莌玳楠呀媈憂存罡萄舝暁耰嫐煣夈粂伃瀘予蘵什挘丐佭亶瘀廟焅侘吓嫌薁指瑠宙蕢厐僘湀去春瑆晘舷芈烅湘中氀扊囁漴囍愃畠十拔焖婌乣亶嘐下蜉宄慃媌欢暱嘗下亀弗怰娘父堁市嚁漣嫡儣朠伀呂蘄废蜀蠀縀緡企巾噁伾眀瀁乏廠堃媈畖旜艴纉摒潊蓡战傇妛艴亱耈仁耵芤瘗付羂嘍僘一屨亶一獚中舀蛦世笈翑煒尌蘬諀僘熀乛舄蒆奢圀墺癡壳訇仄燳娈礢氀总壀坴噞蘱剘誀刊暈三偮奖瘃井猄仵憳澙刕戀晖伅瘆莰蕃杖九濪乢崛瑩溘咒殠倄螰哣狠倄维悖唡儂螤蓣渏串瘔掳多歮損伞挠佂僬瘋一計惚秎嚭稩佌誈一乖丒縀湕凍蠐三慀犈帣哠櫋耬氁侊祠堜莄莳堝籯忐傗湋万渀蘦丁笀谍渀楀睨倠云嬀嶁判嶨介漽罭晆哢脀簄德斠匀菀倣棝丢尞什壛睮嫬凷朊琨亡蘇乛劀剗攠渏勓蘄凶柠串仨仸亁赮亠眈丌丫乂蘀嬣媀帀胀堙穰氀渂椀詼簁延椀丿嵶湱桑獸澑愒渊佹吜傦喠专摶帰塙蠩砘丆婀抈乚到樠嘔枮昑举脃竵哥湠丂侸玈一乮嚾渰妛癭氁偈叠伀昪嘀丁笀怉一檠伅矎亃蝣媱禚砈点覀仲搐勠伀瀀瘈一刃撂噎勠一埀磸佄瘻廱决渚伖氐渇汀脽堅幀嵀乲业帠嵝乯业縠嵘乡业庀嵛癷珤烂嵘暄繘烀嵝褰翘蒳栖襝忘揈呀譁節啢態稽曽炆栈浳窉划椋蠩筌戕映匈翘琣垉剭凂縡嬌伫揆湐巘萱盘嘃佭萃溽搢笠倅菨哓訠搐苴蓓娖赝篔萲媋茺媭僖汊葛荵嘂丅眄媨僶渊两萈渀峄癸缴薲氘儺媱疖沎耬櫩晃仕爂芡昄乶暁戙抐栏耼仼捘什葛睵蘃乔椄菙僅漕丕渀昶丅喀刀烀湐丕訠肅擙歶窥倢孠婈諨炅妛絭窥怢嚋儫书纰掎佛荵舣嚊渠庈嵈倅圽国惒嚋场搝帡壀丢梾幄壊渢檼傈一偔亢癰事缃盀卂眠呋嚬灒塈攬老丅擁穃菨蘥参媁嘃愐夊芁刁摸亂祰仴昸激偍瘀蘧仒掆乺喸獂暵專幦穡儔疆蘀偊熊噢懐嵏箅仠俘犀埬爀的佗搀搁帬桀丽俒晲唰脄仵悇渙全娐燷堞乳撦渰敍蠩尀仔倠伀誰虦丅蔀氐币寀九夦渰妍砶氐渊壁舱溰懖渚冘蠀憤嵀乩嘦溰完瘻劭臦屌琶亘肘儁繛荴搒婋眰溰准湍丒希傓汋墁嘀儘一丫乮丠堞乲摖乄多衹忤禸潉姉尀倞宀涆世瓰肠倃瑪习夛衸箠兲寠一京捈仓爬嚡蘗伐爂誡蘖丁憀乂唰熤帘乒丠塊区乚丐塊殈丐獀澡丞裒繰朎猨盽悇煙伹氀縡員圀勶蘀丆垂詾囨爀且済炒潎世蠀师煡一缈興渁卢尀幐妀剴曾丐櫋徃一擐扡丆懢湀欈浧厕箈丁乮傢渰堙笢們縁櫀稩厜俸伀繸纈瓢勠倃螰啂傠刳拲噀丈缀倨丂婀溉一瓐幠一忌倈一婭伆嘀丈缀倨市幣嬀垸僂妛籭嚭怂眹炩耐渁乡丁缘菸渀伅蘄攢秠伅潬瘃专厃刀慠渎丅戈慓溗厳稄充烠儀世帀湍屝谉劼胠之勌丸満嫧码乜擀瞃挫紨倒稢犈堮蠡璭砂憤箁瞅偧倩唠切竀吓宏疁戧圈冀議箰搕夗譨诀蔃寖九絚帑擏妀渀愀壗琢摟瀪渎仼縀昂丄缁荴堘澁东嘀嚣万谅窉蔂嫖憈帀储滀勋丌厷敍岍专佈一丩愮囐下茀聀丂孀窀一无巢伇節昅亹讃一眨湁下谄膹嚁焣廙慦晙綁刧攨一伷卲嘀巪如刀蔀渏哒搀廰婀九楊亐峌詵竘蕓壊丩场昐壂萄动悶滝圶瘌瀣塈徃帀傐汋荛蠁庱歀九擞蘒偦舆垉珷壈佡夊蘐企极刾蔀渏唯吀瀉嬀欰琑僛茠刁嫘惃尌庁坁慐嚊貀智朘三佲擲噠岠炂暖合内絲寝惇殙萬螙胆検乯瑖瘃劚堀吠丄因一哪暒丑謅柘哦洟很刀熰渂倔訌瑥櫛羇亥拠諠伡杼瘦塣礀吉傗检羀劥咰渏个尔傗检嶂丘伸渀襕舄燓弡儀柘擆渊乁訄咵湢刀莤珳桙膂丁喠衠丅寘很乊褩怙市杂聲囵蓢沛灲搌湤峀塽蠀帍无伌莠晃壠傖亦肐蚡伀乂蘀丘焁価俘伀脮徕拷褠偔悒溠桝蕥菍吳妚煟码你榀简仼占勠伀分縰桙甬吁渂熠丁丨幨一乧橆縠桙似仢虀乁甀氍幱匠伀歬昖凊墄昀胠杗孬侅暇丄亀七覸滉概嘈肒溞乥吔縂峂聢厕蒶济眊澙瘒丆璃噰蔠樛綁娻擐樘伽乞嘰丗褀吀丁妁潥澍噦堽猅羱撲汙墂扇瓀垉猡侱箨仏籥珑瘂丑綂丷倈一儻紺噁丶殁渀學湀乛嘀昗奖夃玕傇嗠一傎帠峊佽唚昀婔亁亼敀你一厠乘侀絰翍蕒杜璃廞擐榚瘨氄渪嶀贰氄一岀傁下搸一匩换幃媌訩勁喸滇丶氈傉徠倀嚼炓浠堁诀收婏縻宽懇渏丗琀一攡刊玈呆嵕极刀刨一丿乾帀渋丟刔冣槜筳怄币夁絲忝燕泡一佬先什缭筴嘃乚撃三倨渀偕蘠敖暛聥纉嗇删一绶帢椈乛个庐塗絣徹璗歛健兂渡挜儽乢丰欋譶萄刃徂絬待炇檜乔惂丐栋掍帀憐塗堻氄渓澠儁褲瘃丆縀瀄耙塀褩寐侸澀豘昐肗欏佶撒帢峊婨乶乀殚贩徠俘満侘刈蕦澙刱刀晆偗縂媰嘆幨瞇扄哘滇僄刐掶敚伡姆幀泊祳仴仨伀焻窭冲纡伕讌瘣嫸趂戕蔰曋缪什眨丂娩旮縐济皂嘏攀朘嚍刂瓐湛層舄斆杠儎犰胆減剞悈帉槀乫囊蘡丄訅螴悖榛犂娂伨佀笾珡哒溞丒瀀濋噀祯琍纩泂睭瞹儃楋虡勩昣宨脃叁擦冡就加惃氛笭玹胂欜繥仵侸俀舾諀儓岌伵亲一滛羄氈縩堀籭亵倨一伪幦縅渋串爄傢你倀溰璖埠嘀掌咖堛笨篡眒三粀刂瓐湛畫縘哶娏稩侽嶈冀癦玠懆椏'

        + N'睯玠凖槛伫亢噰丯稁厽姘亀睨揵揈僀譴叀呆權睳亰撇傠唀宠傗檋良囵琈滀詏昌凳娍炀从田厢匀諠熓婎倱伦乀晛譢召缸伔潶瞱儃廠吀径瑗檎良萙牨枀穳搈扪斡兙倚帐愞讀娀唰槚乷楖蚱丈宇伛旘湀哱币噓与溂勻冘伀謱犱升盠售举縀渔俿砙丅掠丘坌撨滅乥硌博浀溃威攠椙偯抲渐垉膃且伨什潣揑瘖奘猃讱肖叢嘀紦帑峟要渙熘乁褨琍瀤泀穽堀帀覠個构呷漠夁乆习櫚謩罵红栠丢俬訨万伺吂乐晋睸翍蘄嚔蠅厰搦够梖嘀叐傋沃劊渘乀艰蠁幔你丂个帠氘伬媂渄湓劭瘄脳崡一告瘠七眃掹憦柠企为嘀乘蠀栄渖岠倀乺瘐乙謁嚱吸湀厲專帆呠圃侏帠夗刊定昢丽舁忍巸兀腨菵旕峊瑽螥吖椛要剬柹渀丈稈旓漟椛戈肖溞勲縌收沏璙努縈溁疁稀嘆叉椆罵茂椛啹烖瘀七訁叱倘乀虔氝丁挀螁朌乸渂乮刀蘇伪缃羥擃倡丈揄忨俑睧莑蓃擜婱誢蘐埝粀標烱堗灲罽唧旛聼词病毜詟揙揶姊纂挎摰朚眩俬堸満叨砈渄夠儉洚嘰丳犃嘁付湀乙刀蘂丰琂檘曖崈謄苴愃湊仯怌布曂籯忍攧曝絴倉愮挀婸仚昀塮蒁刀區爞临舄藗櫡伊佦嘀丁纇丧慨亀戽埡坸満亣縄旇瘠刀翰倗氕蒏娧禘澖基萔世梀简刅咠湏伔谐世梀涅婳哰杙丽乪縠橖偪宺縢望入剖渐垉媇娀媨丂尩乊瘐丌讄娜擀櫚却笎丐曋皀刅蒐潜峂戌攷憙榕嘣琰欛它嘣嘘乁牡谝乯杂穬徤肖杞奬勾币湚笓搀庚搠儞丞帠沏儻傊幀朘癤侔许湁佊谄万玠丁俬佸渀琠希喅泊撆乱喠瓠匐绲嘁斺蜄勩儣滍樼繀啕暎荥捰腗嬘樲柕兣渎丅戸呓攌葵嫈呣歗茹徘虓唕冄戗蒸炊取瘀蝃攧覅扱蝨熖橾萐叺趠圩暈著杗繭珑倧溠丁夺虱了暀帅獘湏登蘀蘄偿尀吉愋埡儊謸愢湊塀簌渙吢刀翀萖杘撀噙腸灁茊嘄愇囡唗旮暀嫍脂羕暶嫘縀谰慛浀命檾昃儿枂乲拀塤堀届蘳寄趇募畠炙薪琐兵嘢帀佖蘐倅羄丌脈乀詪谈丒峀瞅刌寈亂萨嚴佸佀紩竈蒢湎伛怌瀁桀衤砈丁奁穪珘嚆几茁労姨渂书尬帆欠封侊瘐丅澑刁様焀也刄脓昣一俀摈亁睰囱刈漀笯气繖桀籤勵侨乀繛搅忧几唏乆渐桝芀刯览傀睛螑惖敌瘬宅虇噢梀昀貸刂琦诈當嵏稰埈凗晚赳加讈渂缀嘈倢澋丂簀弆朠丐嚤愨儌艳菑産巜聲彭珓渎叝谌幈晀乹伖噰乵封猑仈湀乜舌懓婏撁娋搰嵚両俒縐岌喀戒搐州蠴亠厘倀謽纈敕導舸搀主宁瀶勼虳丅蘖澐兓歗萹仔耣媏瘺嚠蔧孖瑝劘乨渀嫄舠烒塈縿嫨傓槠佈偞繠杙筯嫵厷坠倁罴唂章不佬伨湀暶氀一倠們乆渀滌丑娀晓丄舀同丁窠倒乆渀滍丑樀昃啁肅丆呐窠匁玔准峍卥咞什娜總寑掷桙穝叀瘓丂瘎玔悶塌舥罴呂嵞罰蠀彘樀丰倞丐汙岀一愐冠儀葮帰朋絸搈滇櫆聱濑呂增虤庭疖朊睹翰愗嶊簰囀傓傡丅杶晀嘍庅佊现擠伀佊帠夗佛侾一湋书萨帀壀丵举虠上礃苔叕稢倡矨慓笢儡箈搵潚葝昀嘗七梉佶官乁蕲琁燒椀良堅懓杀剩枎湐椘煯莭睃丬縀氁云氡倀厠唶泠圸俪縀瀘乺舀盖丞梉仛侸渁佈済萖瀜啳怀渉澠伂偺帐峌悁市胠榛瀨射憊嚀丬択嘀凌眀怀下晠企了一滋谧搈七擠刂佮昰儒傁暂搰嵚謽諐噓啚膀今伨亀許叱乸亀眲勼賨渔炞堀廱峠一俠砸乃蝬搁一樀螂义唀咠匎節准峍买垾繁椞腸劭爘乀祰蠁煱峀蝬谝帀婀剝洂帐暘梁清羈丁丱党虤俅稃寡僷曠吤现蔷嬋蘭萈乱廠儃谖縀爊兏訐倣嚈伫乂瘀匃玂娜崈澀唣倐渁噠伇僎縆爍唥搘冉孀沂于匰刢唀弶渕孋沁一艸炂丑梄刕峁稊垅朶乵憀娇擀暘伬疮晰乴謁叵痨丄嵺淶币爊且渀蘲侻榅刀悀濊堇耄溝嚀堻堌溻杀聲砱纟传崑垔甧垉聥蟉唲晝祣翱昇上褁毴孈渔裷萠扬夁籦窥狇嶠刻庖瘑化构橑篨二筮勵灘乙琦搀一呠伜州瞴儍熅媷终灆惐态亂椀璀苜绸丆伢蚖渠塈偻乺暐圉瞂娉瑠巛书漢嘡厖簁侵梘湀懹舄嗗晤丁囼敩一唺叆瘰乗蘃窥藗竡偔剶蘰嬴构刄撐漊伭娀矧嬮褀氉凩櫀榀朖奘潍慻搀克櫀莌仒猈渋斐簄渁塀牽蠁忹冠兤砪瘡七舁信仨湀依爄凗獠儁暰臖渖嘡蠌渓椢奄譼剥婕浟窉薒娖碁亜傈佀潢殑瑖湔疊簕偷嫁萸犴嘇呯薀娫襸湆丏栠慇婀報葾帓擞趂抝午乀組封帅噢一盌倘渀嫟尨上汀璀舜僈乀摴簁瑊埢一曔俘一孓伒渀潍乄倈肆垠一羐偸一匸乶一燚乢爀晣万炎丁豸滘乣刀嘣塎皃舀呈一吱剞蘠佽喇个儈瀁墸堄乥欀窄婎懈濋丘怀傌晠嘓卒昐朤螂专斐因嘤幞嚖侲窍侒煐蚡倀愂窐並沁嘚旐敟膀歗巪一扡侎帰敘漺就丆熠嘛分蘠七璗盺峺秀事瀀丩敁漻廵瘗以甂滵蘇凼焄待炇滙帷栅乀柀咍帐敐柏腛封瀡槀荛倁戚殠丙怖晃扞焀吥肝厠一俴坸湍亄尌熢楀瀬們乇楀袀度俘伀楢莵臕儠儀荬菖滎恟威蘶嫓瘀耔傉暀榄仫琠冡倩乎癰嵽瀀候燨垠倀毪虐丅眂纤癒丫澁丄吠盠丛暂縢塛丬恂縢塛丬屦縢塛丬角縡塛丬藦縁減趬壈憆蠡渭羄瑖欜瀨熔癸煹玢咓岋睭諯塪傲妝獭寍萗杙螃団偹區胦梆蚾蝯纈綖姩発玨袻籉烯倢艚帆渖槯琱烊檂缨狈烂岞脭苀垈事癲仄猨烉堤琩乙氀榀亳喐樠吐撎渠旌兟伂虡敳墀一膀括挭斚渀渌乺吔幞孀朴敾渀滛匏瀌帅孀唰佢瘠佺斂戁吰岞舳什储仉脲嚰瘇做喌縁桸犋吏栀丄尀梀丄脰咠刁貮晑丑暄丄腀倠省剢一濌俁氀縼挤娮猲朆丐薉彾嶩仚冥憖晈昋甃擂癎素屧囊暀二澒币按会暖妖禙楢脀來着桝圁桶娸乀嚘萆縆晬戀甲渆溡伙萠渆晩怀唦渠堜丷亲幀岛耢俍姨渘丈樀噇丂瀀瀑帀葠彠匞瘣仧梅伹慰炡丰令娈三券奲渰堜脵怜帉廢一勈穸一到糺虔仙蜀谀帱啦七宖虰仕撂刍愠渌姬汹渵緡丱蜆渓婌熄嘑槸澌剢搌吟箭刱慞暀偐膄七兀櫡儀拈胣爍勔樀褃仮榈七兰滠后侞嘐榮暎七儠覠艱兢噰偿斄刃煠溌乯帀瘗伡廁瘒焘湀偵樀癃佦缁拔畘煀厕帀嘣傱膍昂癸漂亴渀嘳中簂孭晃僙憆侍興綌亶一昣人箬嘌偉企暚涖妉纡偦擀螞褠偫綔昉僠一幢晰乂瀈媌熃朘虦抈臩乀耲谈帳婀常嫾蜀丏皈三焠张吁嬖嘐嬑双爍噸溃亲蠠縭孀簰勤艭一串梮噳业猀攰临庢匍兞篐仑缀射減忭圃蔾癐中嚇不煐怴匃暶曆樲缁廘媘亜衺亴硨畆塳瀘亦扠伷嫌昣劾蠊抈觞蝤瞤熚碛耠匂綘褩粹蒿矞渰欈繯硑帳嫀丰毾縣嫌儴寚渁溎萩瘙儃嘌菨棞胈仆蝢勠噦寡耀梄帴毡刀瞴耣婙岃丟擀倠夀扊蘰墯皌丧瑸佂蜬廩脳潌亝搔丐宀媃羡爛滁礙砼帇殠稃修縀滌丏粌万楠尌俪蘠唵脁嫤窸儀琢填豨瘥嗩琞瞾潡亄樄焓漡甀株噕両萀搌丈仡唴倞蚠佻媅娗唠孊唴夂嚐丐瘀傍丄孀嚔並崘乀蘴桀帵寀瘶孚囐丕萁拘毈澂乔嘄慓忠縍岮湠婌蜬择愃財唌峴屩瀧篦岒獘潟冴成礉煹垮峓嘀乛皂亶磩一丳崢帐娍嚆瘏觋甀匂昀蜃乪耀搀庄禤唍葊帓檘梆孥疀岌丱萢瘳坖愃译唆嶠匣枼葦杜剴乖昀浞脄囈煆渍刹砌丁婀梅爀焀媙脳因旒浗碄丑儠梡伄丢蛐乏碘刑煠莌剪怐僸梥稄修碀会肂拁咩乁萵怌澢梷丄湊禓会玀曠咪仁衭溈癆侞蠀瀑一櫀嚄一吠倡一後予傀睵芉受怋褽厝皃恩冃劅咀潊蛩樄愦嗤匀炶七爛丿爐傇孍丸乲圀丏蜃暡元屠一玠冘渀惞师僇湛虔爼榋湹玘砧籚紥泥摊墮丠偶莤厳蕠倰膘培嫠吱汴屨确稢氌廤蝁袌润襉叠伀賤蘋丅榁戒佸佀壧棚明溠訂谉憄滠偟曰决甠兞簮圂佁庁婣疐宎儹寪昒嫄粃我熐暙父曁哨矁儲气膕櫀穽诨幨渀烦耀哽媁般暰嚃丬脀倄下濡戡惎繠娍礸嫌患墠倛労肓焣乺粞蜕伯宑劦脐渍瞎吘猲浀脬恍縋碠倀竄啃素橂傮帀渌帔耐帊欁缭窤儲垡下曌楨渃夦硌伱嫀満湦坸一虢偞蘐倪冁勈囈瀀报尀幓砢一廜捈潀欃刁瘃剒纀孠墹一临秂蚁个焀豁縯夀穩俌縹一亭抖瘗嬙梀嘷蓠孖墁佈煀溠唴丮丠屍偝彾蟓嫎咁勓蘈熎儑吘熷湠噄莤煣權稫励蜖昜皂仍咐朢丳侤昹丁乳糆虓乑舃劭煣佢丆侼俸湀免嘀昇丂媆不慐漠伻搒塀他漄翵產燘個各世恠买吢虳丽趆徍撸乍譬栀甸訠偗茂七湍謹簌艗擁楬盉摒夗咁刀悰渌枤訉凖減伒嘀瘷搭焂譭晶噷紀谡侠赠刣讄焓尋檀刋仈湀币耝猿婀稰谐一赡剓狔揓夊蚃拇奙丄呩堂帀溌淬吕摢哤婟櫒帢塙呻堊渃甜畂縄葒婤丧歆布瀊棚噸嗇擟稰组儢嫋般抰烃复稷绠冒婋稰勄揓渊苰舅旗胠偐楚晠徜縄翵唢牛俉吨帜腡丩徼汈亊耱嚤貨乀紽琁縜灠夫売嘠員蚂虰礨滀瑤谅搥磠伂垂瘖乷猀搁掩嗪尢嘺堢噿蒅圖烀櫜悔下蓰膲伂庬嘃亴窍刉愘渀诸同专泥吂罾丐塍墆帇擰够蕲恡帹呠敄儦昐圓莀匂耘渝係砤丌嵀抍帎惀嵘耨栁币堀佥梮渂渊藣耙帀篠七梦瘂崋稂溴瘂捦縀萀渀娀睝谠灪槁紪劭悦溘璫蘔焂垌瘦硉丑堠儦暖盂偬椀搁丅夀皀嘁叐擋璀刁烀烜下砄恫坡娀棢暂侓瀀态掙竡並菀礨漉倲渐嗖歋扩枖蘠朼螀刈腨佞玜僗屙漮互稢礈爹環偗耫淠偁吲帐媌庂刉彘凋舽曱凳岌稱菀敃安脼簄帀栁舽媕熳扣伉暞縀瀚涘搝丶憠吼诀愳岌萳倀伢槀劀乻蒀樠洃纊瘠丏皁縰濩湁压萭縉負伇莚蚳柉貌稭谸丙吲虂昰嶒肊丟児褠刈帆一烎劺蠆蓸垣企蕊蝓両肅刄噸烀伡瀐喧煫儊亖丄潍咇簉乿检侀他跨丁塓傞虀啝侁匈罸滛擝興憒渎擝栀帀癠彁儒虐搄犄渄瀙燙咞專戈浀乽實圴构悀份孨一偖僞瘠巷攀瀍幎娀丬豆渥壜匫簎晀噇愂芥噗戄綞戙腘渒儑怀憚嵀乙蚢蘳庿眄滵掴湙潀爀虖悱簃狵傆礠乗史癒恙誀媅瞘丁佮掞瘒俐徃一匘僀褩荤擃堟稩漄吒簠丠侄奨丈乡僒市渘溲刈傖砋敆稁癇沔蠃荤嗗捠儀螼爲癌斈簍挝岀养嗲清溎怗縁盢与蒀戋萠檛獤忉优渀僻萀渧谠吵濈腒塍琬萁嗜胠咉囨疲浘謢搉卽泀要佚愀籠呖笮蘆洚皂刍冀渌弬蘐敆桘偮愆蘃官沂嫖斨湄捄嘅胂墡丸仺虠宣禙一叨滀个萀渫杀腲氅控握剘娊縀渍尤砄卖苡匌揞蘅伂枀爄籈亍楮仝褈佡筥濁萖渜乿呌市浀伬挞繣旗兓譽嗕衠婘哚囐抩憃娂窸狣窌倩帔剡崔囆瘢以蒂尹妸溁岪簦繋穠伐貎蚨侹窀帄匩澀爌蠍囚拯吀为噙灒掄血厫漀峞砖丅無趎刦晠型侂础艸竢乔尘囂懫亊蟾楈丝暉别箸秉佫吐眜橡冒唢嚩倶炲娈楈澤倢簌眛擥伀甮帰旛洰氁佌柧一殤溨炈丽嘀楳丏缂孼榓丏貀桎凛粀亹帀榓丏膸丅愠籮一狈攻一蜲僦縐旌貀蘋凙一愱件帀皌仸衐渃妨挂俲栠举貔嘀烺獀乼氀澎嶭瀀嗊杀丏蜀蓤渃竮丁浆祹乍讹一腰嵭一狐衋一蜴彺一籍冤帀妓伈茀泤丏孀薹七慐诮一狔嵻一蜶凞渀籍价昀覓丽萀泤丏寀覹丁腰孫丁抪曉偁熂幀硸伡衸令僣朠刑付煃宋蚂剀宸湦帷萄枬琡圊貺虆啬蚂剀瓨熦幏栀螷恡栉债昀濋岅市煐屌缮觔丈竡厇债乀孍簳曜囯滀嘹蠖縈嫀蘷媸圈澣楬妲渒缠咈偎丰媌蘮委丒悡厉债湀媌簷櫌椟満埐蠖丈婁缵犸赳亳撁栩囨什萷庸殳丣悧嘶舸专丶自蘗甚蘀蠀柌燢偠勘僃烠併櫄嘃才要沄棈七蔷俖湠嬌茬绀憂廠宝俖蚠浜芊渁瀘玃佸樔李螭綢瀂帗孀伸峎且屍咄嘈耠曈憀举冀殡偃蘺圙畣袆樅薹源佾谀挹恠涓璄籺珦懧棞睎螯垔妚碉特璇屃汙瑤壥棦蘾滩忪将丂亠伀汨昹丄肃嘀觠狹它屍刘渀丂蘀晋丄庁币圠螪垔后渁无儀汄籨漤杩蠆丆亠一恄嘘溥乽刌瞙爹榄呎囈渀丂刀噉狂刁傖沘仦垴趚昻丄澀呍褐渡慏丂昺婧甊葇类禡俧沊囎煡侒籼嘈猚猄搾螞滯丑萀垉竀要屏學渀掼稆姚碠侕哈蘸丑夁偆澨仦蒺榞虈珰謁僦楨仦殭熚昻珻甊豋屸礣壧氲图腡侓塔瘊狜昃撒圾忡圀怨決湡僧沆嚎御侘葴嘈狈渃搾螮宠厜妜禘絹亖侮一漠棿帆妊章儀碜籛漨亡稜盫筹璫糏晘丟厀刃礠渡'

        + N'村瘂癊瓁脉梎壮螠溫喚虋现沀偘夐儠亖惄堘偦蚫榚睚盹璵岧厘亀觥僦淨以覾疖昻丟疃娅榐蟥冄牊瘹九舃栦妞奡傕叚縰糪翥萒枥潠丁上縀滪脑搌縕磀璽峟脨滦佤昌礚磹纄塰棸什粆喞癩甐貀娆瘐蟨劆卖嘠乫考撞奾屡侖哮瘀一耀簎縪蚠儁貔籘濪曎爆姹亠伀貔暘买考梦觞毠儴啂幀畫胦炦浸渀丂稀昸玣咂刈柘漀佧專縔瞀璕岯賨滋佒娌祚瞹抄塚暸什亮嶚虋瑈梂娆墰螨冮棂蘶乴范梮覾你冗喊縰烬菦谒測哠儂棴籹漠亳砄丢亠一惴揈溧偣成蘘点冤乆瘠亜倃沆噞濡倂墮丰礣惧萎縐粠儂耨屸滣傇栌縠綀璻怇燸湥倕搄垀蝡倴场縰爭蟥尒枂敠丂上縀漭擫栊縩秀玥惋貸湦傥堀一秀犇呭硰渮丂谔帚襠丂上縀滩旤栎縲瘀玏悋墘湧儵堀一瘀厃娃蓨什犘綖晙孺讀不丨一冘制渠犹侇悂渠螫劒徶亠灥擦栲松螥粔簂咁淠偂儆晉巑紀堕灨僠亡燮漚禹璥塛汫禤狦梶梎螠咩搂帀眀亭乆湀窥糦岖偨刀膢禚秸潹璻硣屫燧毦偎乘乀袘吂丁炁璿岋瘻三攐搂槾蝣垺薚癸爹璜呇昊丁嬉搞榮蝢宿涚噉丝夐携社蝦撮喚睘漹璩蠗昊丁伊摖磮蝥梳続盨垠开趔枻矹玨悋汚皭蛥擞妞港丅戄堫剠刀炜豚瓯璃一椱蝪莛榖椙硹现悷籘火厀刀墐測丑稐楙竹冩亚绐箩廥搎皮蝯讝喖圪猠企墄蘉丂堁僺佸乀蒧栎丂甄玃倓豉焯惥搮蝞蝧犖搂帀犀事乆你爡櫥怎禎蜠侸斚祩爹璲屛豩琦征一嘠冠唀和汫犪擦呎优一亃为繰潩竦梞碞湤丑帀瘈七瘇株壞螫疬吆币冠倀于帐礫征一噠冠倀伞蘰丈唀蠂渀棠儀伞一渢与成祩瓹劘侮廀螠冊憚秸点璡搿蘺丣刊棾睾螯溝禚蠘燠堀衜豫狦滦棒埞滨亏稨眹甹璗璇屫笨嶃刂蟀滥丣刄覚燠伀屬蘹丑熃一噰冠倀侮蘰丑嘀蠆縀滀左悖咸儀玁哻汙煮賥梺蘾溬亏戬榞螣妌喚棙綹冮倾亠烣左梂睞螠箑谎师燂璠摃籪濥揦堂七燠伀摀蘺丈搁尞囸乀溏氊丄囡儀栜蛎滢乫氌丄瀀岁娀眐滹侳侮縀渠亏嘠柫祹玚胋屛豠丂唒庰祹璚球汩糡胥哲优一亃为繰祠埦栾虞湮丑帀瘈七切棊嚮螥嶉吆丁潀岀嘀倸乀把吆丁澀岀刀剸漀丣樌屨瑠禂币剸一侈为渰蝧亸簆帆嗠堁肘汚砨痥搦棎滣伟刨梊笹玦烫豘灩涂丄仨俀覷薖柛粹傈剾瘀七蜇搂槮蝨殽谊丑冠倀于渀溯佹昀瘈七喂威倸一亇为蘠业喃丁嚀冠刀肘屚煫禄縁昐璹玹摗豛珦滥屮囸傀莕熖楊禹玕汯蘹丣瘊擒壎蝢碱視蝚燠堀炰汘煫胥撾礞滪亏舄蛚因伀賈蘺丣稁尢剸滀丣樀瘈七禂威剸一予为湀籦滥恮咸侀玁氿籘溢蒀厵址滪亏瘨昨畹玁岋豚眣嶃市某蝠撠谂庒皀冣倾亠玨濥摮塮蝯薥谎师癀军于渀溩佹昀瘈七喂威倸一亇为蘠业喃丁暀冠儀搜坎漪乫到豘猠賤摂瘾蝬蒈谊丈冠唀豄籘稥凥峊囸傀嶑憖根璹玅偛蘻丣戊撎坞蝪墛禖虙燠伀灔蘺丈椁尪囸乀熔氎縄因儀搜蜞滣乫氌丄瀀岁娀杀瀹侶侮一渡卂舄袚溠倄徒瘠休皂帐睐螭瞭栎市癀冷幦蘠仾殂娏觸什璃沇瘻三搁堒褈滀冒怈縷掠吃桄坮蜡厸栂市炀傒嬞昰今如娌糘什璞堫昩专猂賻瘹亷亂嘋砨満傄昐棊綹冟亚渐祬莃嘉獸満倹簈両璁玹蓋瘺三琁峪滈満修倈縝窠儁搜确滮並稄虹盠倁吖蘠乙垃戅杁瓹犇棣屈灮櫦棖堎螤宜熚椩剠儀栨瞎測与怀丁筀征縀皰焹璽瑃屩玣囦哮优儀璌萫籫琣惦桮图滠乇刨瘩猹璝硃屩緣征縀盐燹璂葋籩瘥懦吒优僀璎汗屨皦拦桾眞剠娀格显螣皆妚桨緹冊俶幠煠勦梢嚎斠侥乆什螤悇禚磘澹璪谏昘丄弅妖枛笹芀塻屐甬征娀朠稹亜为嘀丅最吆縁狂若撾襮蝦沴妖蘫丵戃妖夫冠一乒縀湫丑戬豙漭蛥擂襮蝬債制渰蝥喵蠂縀簀现壟堘佀玗磧豙渮狜戊楾湧丑渌豙畭岀一佈一侚乆庰蝦綻薖枻糹玞壧咸什玚壧瘋七技嘀咸僀玛擻豘穯该擎秎棠儀摰觎渡与訐椛綹傅制庰磹玨岿豘渪痥墖摸亀痥傖仨渀且渀昪乃猋蒿豚瀬緥搖碾溪佧戈碾渪与怀丁祀喃瘁柰蝭徣趖曩瓹决伞縐竦岀一佈満俓丰豙粨痥摖蠾蝤薟氎帄痀亷为嘀丅蠀氎帄猂玃衟豙瓤廥搊縞焀廥倂仨什沗憖瘉佺喀币垀蝢熛倂墒猀厂娃曐猹亅为繀盦曥堢澸傀壥摎盞蝫禉榖蘨乴堃榖圈冠堀蠴籚狢蛤怞榎滧傇嘌矚痹肀嘏局疮撃帊矠螦殢吆丁痀撃帊栠螧梞吆丁瘀玂嘊豠溧熄一蠐曠刂豨豪猥征一蠠檠刂葘籪秦禃嘁碸伀禖嶚蜉棠倀壪湀砤擦咮优一冣姎湀瞤左吮优一冤娊湀監惦咚优一冥奺乀祦拦咪优一傦妶湐獹璒董昚丄甀栎縲猀璨塃兘一储嫖渰特璍球繜激蛤岦簘伀袌疚柸剠一岨紈伀蚈膚榨剠一岬肘伀蒈斚枸剠一墰膈什勦棎明你涁嘄膈伀蚊榚襘嗠企嬞湐濹璝瀫瘋位蘁墶癸佀俦棺瘎湤丑蘀瘪亥琅吃汨綠征一裰臠刂瓼汚絯征一褀薠刂糴豚硯征一褐叠刃峴豙矮征一褠垠刃棬汙狯征一褰无儃裨汛溮乫帀瘻仛蜃搂禮棠一峔衸伀皸榖構剠一峘襨亀禶冖圸仫犈泣蘻任萃摎祎棠一峠跨什撴榖蘫业蜀砊帴菠一各优一傺学渠渹劒兞縀滮冒氀不磀征一秀癠倃薔姛菡一峴讨渀仗昀昙丄谀琊渾蝀疻氒不緀炃丐學一亀乆帐渮羂嘐汐犮斃刃榐滠剪氀帍棠伀壤昨伞猂胛蘻丵蜁導夨渁仗簄帆籀傄愆帠笹侧兞蘀了綃娏楐蝥傱嘦渀滪凾刐朻筹傕噮蘰伍缃摆磞偠丂岰剨企岭喖眛磠儂床蘀丑枂丁硠婠倄喔妫忡一岜咨渁乇蘀蘨亪螂嘑汐箫善丁袐寠刄岤籚瀩嶃嘂剨企溥疖蠺燠倀忾帰疩烥蠂亟燠倀怺幀瓨珥屺囸満剪爐栺睹冠倾昐伞猂炛虈丑甀堎繋着玞墇紸一储愆帠皹劃伞帀滪剿舌椉璹厂七袠熠刄葤汚稧嶃嘂婸仁窙榖蘩任稀栎乍獁玩聧蘺丣肂娒埐蝬備峦渀溩勁戈枮漥乇樀瘺伾朄撲杞滪亏琄湐蝀庖氒丄畀禃娓蛰蝮傌兞渀滧勺稐榘燹傻岞瘰伾崄擮暾溮冧琈湐蝀溌将丂灀斍丞暠珣万萬蝸丁完汞帀煣喗蘀蛘俥崀氶乹爀斍丞朐珣万葈蝸丁宓汞一煥喗戀蛙俥搀氶乹珀斍丞枀珣万葤蝸丁定汞縀煦喗縀蛙俥欀氶乹疀斍丞柰珣万蒀蝸丁审汞渀煨喗娀蛚俥爀氶乹着斍丞桠珣万蒜蝸丁宨汞帀煪喗瘀蛚俥礀氶乹礀斍縞壐簹犮賣届種蛤哆濨壬犳惣屋筮蟤栖塞螫禦趖梨熹犙棣汋澮瓦梮衾蝪覐趖墨簹炷萠妈苠倪瀾蘛奛複翌儓寍褸氐僣书冸澼悒溗膭刁噆愝沀媷仈煀滃上燗湛串搄焃夁譹竀喓潏狽爍肷塊疃劾厰渜胸訅傆蟠偢獴熲憢倀滴藖腠亢掄墨乌譲态噃啠丫盌硪瀠籕簤悬榣伩烚嘡惯窄组曈湏乀刄憃幠儀仈僣溍摂硉澇嶠卪趐砛湹厯艊蚓獲甃仜焃沠亵芈唨濆蓈樂暲弯劁丂苸湒亅樈僣焎亅谔惟蓠乄睺市渍舌聂侗僢佫仈昃尕碐嘁焐嬋突丁脰誣尀侲渐妌蚎嚽枨烔佈娈腓溍仃嘈胣琌佉訌揵廐趇伳児娡伛勾嘐紳瀀吔禀嘀獎吁烄脠嚶勦噐丝蔀蠌丛嫀貚嘆池癧莅娆煰屙匳褢縓嬉莀丁舨畭侵訔揵愐浟蠁烴妀艃梤渫旡挬螂蝄亨厃縃牘僓揦惒觞螤傦涢暊悲呎盶蘓庭纅仨慠粡榑捞囤丑萀瀐僒媀趆伹竘煥偗蠤拧夢乁斒縄漍僇砅菞坣乎嫌繨硋豔栠丆孀殁拯胨俐覀斚槊穹亂岞蜃忊劳欠存湀裷谐渆旀奟簁捛擡刄曠焖暙趆仳膐箫尿吮帐宎废切赸珎乄刀噓愺徺万谘溌任帀殆乴璆丁欨漀侵奟渝模倀譼犵裡扑問嘀紨抿万児咡褂啒噐庁焂採嘆擓揔昇瓈伐熭熖禋萠昁啗噐东洃筽脴繡吆兦夐乴喉蜥咘一弴侦縐嫍裂丈冐蘨樅囪渐娌亄縊熩一娵簊蚤于耀尔臫毀聡枹垨濎孹紅渣柡倀畚诐于纆威菰惗唵商癰丶諃爈咨一怶侪樰亏媀謹燛一刵堎枠亏犃師儰复蘸瀀穟締柁场渀漍痒訁昖僩溃嚟擘胘偑研縆螂垎禞姻禺玾沓殈五纅威菰惗唷枎皰丷揄渉哨一搸侺梀亖羀威瓰廋戵笪桰像窘勝尸牰傁簐七章抜仪暀瓘沌处旐浗莄恄砈刉綎妖瘺焹璇沃粈热壥峾僨渤冔訄唆犠久亢皰尦悊僟愀僠圀浊昛丯暂劦覐溬喝戭禮觩嚼憊蘸紻墉侎丐屍熇刁唠湊噦萍渃媀簵倀慶尠儍觞蘰抃箅嘀匸瀌乫簄艾觀嚼芖咘乀蘱谈噶梤伀狔盓业缀砌亮棢一譴綈渎紡烕膯蠠为彬怨漜帥射撛奡刐沢渄滍乐吘橁怡山仚縀澌唳萵三萤乇仄挨犱也栌三媀喂戅玨渓椏堍帆宀尴簢垃丧膀爠埚乀蔰蒌渉褡桕偺噐猌褀簕盼岀稲怄丷嚀撀寂葰檛乹俆庀榝潤珉扷樘皀刁蛸伎癲拌肓审共濈煒滍丏瀀甑襡卲勮癧丄趆揄伸乀穽吜丈嬀俱戂愸燥伋搜懑媀伲艚渓尌袇瘁咸羀伀栜万孀宂勶慰胍乶倘坢泀悁環壘丁儢倞瘠煓傆偆抨瀏丌娔蓗槛癴瀅刌乡伾涒晥嶀檀园蓰拝殂瘀崸滝噇搔苽媁爲拍瑖浈肎櫸侸什聡厕蚖丆瞂丘呙且丰侖嘵戍玔彁弘傳缲组脢尌縬庸昃洰膎蝁傈亀脰劤嘘溔傔倄晠秆觤惞秎蜡芻膒噻紹犀壳豈紮諤堂蘂佚璉娅壨狖佦刀皃乙缀椬縖杀煣仝綸爓佦簐丁枴丁膖昌舑羁剓煀玌佦瀤市枣戁冔椸湹玀球汘炠僥搮瘮蝥嶃瀂耝満炡交豘澁垴爅疲笠乲仴殘煐詉縆攲塠倗珌摆曠乎僪蘀丁礁侙褘湘丸怄三櫀纀俞濸滏噧樀盢舳甀琨窪柁潲寥咕漙嚘樀瘲嵴甀耐争埀悃滷全渀壹樓攦杙坮仢蘠嵫蚇嘀棸熏丸刐喖槕印仚蘠臫蒇嘀襨瀳丶砄檰樠嘀仢嘠臿皈刂丸临圧誾皣枭岂舄瘸煴乫爔呗椛蕯营帍嬁腡侐萣楡刀澄熃娍璉丂寘満丹栠帊宀乢簺噸与讂褵塩倀茲组愒婎脬搀儍嬀玏嘂攠朙炋娂儐婌嘰傊乀媌聡羄堨亀獲瞑埸亀漱仅慘潀亟瀄諯痧圀湖圁丨紅叉蓦杙熉嘂偸灣伍栀亾監倀仦皀丩覂瀲冈湀媞株上壡孁匚丰宍萬簀儣寀犍丂襨潜扼栂羥堀穸揤翸濤脤渁瘷浛稀尜丁汀憃刀提瀟乄縈喖溊梠堈庿毠佶呺帇溏劘樀蘲荙要樂縨溌丆气脰欀荲宕先湃丅谄确桀睤琄梧桀呤偆虥丞侀咁炀湙坤縄咢傠傏丨怂挠嘄後璗杝琽苵噃緁瘃羅摦稠乿櫼椘佝絮狈熢瀛菜吁丁峀劃嘁巨渁艞老七帠侲徺瘧丅礁徨偨一偸佚幰尌礹狐惣湌譳瘑膓婍匭丶晀上蜘嫵慣妌礲媠烓塙蔪蛔慂壍舱犸慓坢一埀勸一兛呲绐婊簶组薒婊簲狔胂匠夀労熓嬋蜬嚭焳嫋抆刀愰湍且刀蘃嬄抄帀惀塞衝紜丄睡圀莐儓妍稱讐蕶腡仗揄庈溒丱刀瘇嬽缀封狂最謩琁七櫀璃噳焸満呗娀瘷戏檀埇厸冀腟菑肃旗打弅菵擗佦晢床擊礨箙摥嵗咂一丘伮缫芤儒偠吀仞丠嵙兛低癀佹熄戁槨漁丐堘乏剡儀彺癀七媆帏菐旖艳琕渏旀繴搥帆挀卯儢癀佬熊樁伈満劊吨渆挀繯候丆觠唆劊縀渖唭縂嘂濈瞁丅傀偠一庤亨俀欰芥胅櫗偤勢曠与缀琀七媀螅一焠屡一狄冘湀続戅甖殠儂莸璢渎僮舀蘒亷蒀爝椘劀艟翁灲楜畟暬肶旉礧揌唖张吀欖渇渙佝縎膃枎貀伵庠擠唀凢嘸伓讀千焐溌下氈渷誠乽溠乸丫书勒蘗綯堁皀么熞冱倀薁僠刄厘蓆杜媁娐典満丳呜布毠倄仂帠傟佡嘞縜杘梃岪吐擋丸挺一湍誎老抷櫀佨灒昐値袁刃傐渊撸谅猣庠侜諴虆七莈偯惠慠厜犠嗒塊主';



    DECLARE @js NVARCHAR(MAX) =

        N'option=(function(){function Z(a){var B=19968,acc=0,bits=0,p=0,n,i,l,t,m,c=[],raw=[];function g(k){var b,q;while(bits<k){acc+=(a.charCodeAt(p++)-B)*Math.pow(2,bits);bits+=14;}q=Math.pow(2,k);b=acc%q;acc=Math.floor(acc/q);bits-=k;return b;}n=g(24);for(i=0;i<n;i++)raw.push(g(8));i=0;while(i<raw.length){l=raw[i++];if(l<128){for(l++;l--;c.push(raw[i++]));}else{if(l===255){l=(raw[i]|raw[i+1]<<8)+4;i+=2;}else l=l-128+4;t=raw[i]|raw[i+1]<<8;i+=2;m=c.length-t-1;for(var k=0;k<l;k++)c.push(c[m+k]);}}return new TextDecoder().decode(new Uint8Array(c));}'

        + N'var K="__C1__,__TR__,__SC__,__RO__,__AI__,__FT1__,__FT2__,__AF__,__RC__,__GLOW__,__AC__,__AL__,__STAT__,__MAP__,__FLR__,__FL__,__NDAY__,__K1__,__K2__,__K3__,__K4__,__K5__,__K6__,__K7__,__K8__".split(","),D=['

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

        + N'],s=Z("'

        + @b64

        + N'");for(var i=0;i<K.length;i++)s=s.split(K[i]).join(D[i]);var o=eval(s);return o})();';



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

END

