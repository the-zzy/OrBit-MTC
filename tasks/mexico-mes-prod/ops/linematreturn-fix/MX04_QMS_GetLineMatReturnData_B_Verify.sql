-- 墨西哥 MES（[10.250.9.38].TV）· QMS_GetLineMatReturnData_B 部署后核对
-- 核心：直接拿「过程本体的输出」和「同口径基准」逐行双向差集比对，不用另一段 SQL 自说自话
-- 执行：SSMS 连 10.250.9.38，库选 TV 执行
--
-- 写法上的坑（本件 2026-12-01 首次实跑时踩过，已改）：
--   ① 动态 SQL 里创建的**临时表**（#xxx），动态批次一结束就被回收（子作用域）⇒
--      建表、INSERT … EXEC、UNPIVOT 比对必须写在**同一个动态批次**里。
--   ② 动态 SQL 里看不到外层的**表变量**（@Baseline）⇒ 基准改落 tempdb 临时核对表。
--   ③ UNPIVOT 的 FOR 列名必须是字面量 ⇒ 整段比对放在动态批次里，列名由外层拼进去。
--   ④ `sys.dm_exec_describe_first_result_set_for_object` 描述不了本过程
--      （最后一步是动态 PIVOT，DMF 只返回一行全 NULL）⇒ 列清单改为**独立重算月份集合**；
--      若过程实际列数/列序与算出来的不一致，`INSERT … EXEC` 会当场报错，不会静默错位。
--   ⑤ `SELECT DISTINCT … ORDER BY <非选择列>` 报 145；DMF 第一个参数要 OBJECT_ID()（报 245）。
--   ⑥ UNPIVOT 子句后面**必须带表别名**（AS unpvt），少了报「')' 附近有语法错误」
--      —— 墨西哥这套 SQL Server 2016 实例上实测，PIVOT 同样要带别名。
--
-- 产出两张 tempdb 临时核对表（事务结束随回滚消失，脚本末尾也显式 DROP）：
--   tempdb..MX04_Baseline —— 同口径基准长表（年月,楼层,线体,尺寸,类型,值）
--   tempdb..MX04_ProcOut  —— 过程本体的输出（同结构，按月展开成行）
SET NOCOUNT ON;

-- ① 对象状态：修改时间 / 会话设定 / 正文长度 / 特征串
SELECT o.name,
       CONVERT(VARCHAR(23), o.modify_date, 121) AS modify_date,
       m.uses_ansi_nulls,
       m.uses_quoted_identifier,
       LEN(m.definition) AS deflen,
       CHARINDEX('PARTITION BY l.LotSN', m.definition) AS pos_dedup_by_lot,   -- 期望 > 0
       CHARINDEX('PARTITION BY l.LineMatReturnId', m.definition) AS pos_dedup_by_rtn, -- 期望 0
       CHARINDEX('b.WorkcenterName = a.WorkcenterName', m.definition) AS pos_rate_join, -- 期望 > 0
       CHARINDEX('FAC1000000U9', m.definition) AS pos_mexico_factory,         -- 期望 > 0（CHARINDEX 返回位置，不是出现次数）
       CHARINDEX('BEGIN TRY', m.definition) AS pos_try                        -- 期望 > 0
FROM sys.objects o
JOIN sys.sql_modules m ON m.object_id = o.object_id
WHERE o.name = 'QMS_GetLineMatReturnData_B';

-- ② 同口径基准（按类型的批次数）
--    期望（2026 全年，工厂 FAC1000000U9）：来料不良 36 / 来料破屏 0 / 制程不良 218 / 制程破屏 268
;WITH Base AS (
    SELECT l.LotSN, l.NGType, l.MatSize, l.WorkcenterName,
           CONVERT(VARCHAR(7), l.CreateDate, 120) AS YearMonth,
           ROW_NUMBER() OVER (PARTITION BY l.LotSN ORDER BY l.CreateDate DESC) AS rn
    FROM dbo.LineMatReturnLot l WITH (NOLOCK)
    JOIN dbo.LineMatReturn m WITH (NOLOCK) ON m.LineMatReturnId = l.LineMatReturnId
    JOIN dbo.Workcenter w WITH (NOLOCK) ON w.WorkcenterName = l.WorkcenterName
    JOIN dbo.WorkFloor f WITH (NOLOCK) ON f.WorkFloorId = w.WorkFloorId
    WHERE l.NGType IN (N'来料不良', N'来料破屏', N'制程不良', N'制程破屏')
      AND l.CreateDate >= '2026-01-01' AND l.CreateDate < '2027-01-01'
      AND l.IsCancel = 0 AND m.RtnSource = 'WIP'
      AND f.FactoryId = N'FAC1000000U9'
)
SELECT NGType, COUNT(DISTINCT LotSN) AS NGQty
FROM Base
WHERE rn = 1
GROUP BY NGType
ORDER BY NGType;

-- ③-1 过程本体实跑一次，看返回码与消息（期望 0 / ServerMessage:操作成功）
DECLARE @msg NVARCHAR(MAX);
DECLARE @rc INT;

EXEC @rc = dbo.QMS_GetLineMatReturnData_B
     @I_ReturnMessage = @msg OUTPUT,
     @StartDate = '2026-01-01',
     @EndDate   = '2027-01-01';

SELECT @rc AS return_code, @msg AS return_message;

-- ③-2 基准长表 → tempdb..MX04_Baseline
--     口径逐条对齐过程内部实现（改任一处口径，这里必须同步改）：
--       · 去重键 = LotSN（ROW_NUMBER 取最新一条），且**先按厂区过滤、再排名**
--         （与 §② 和上一轮 mx_logic_new.sql 同口径；写在排名之后会与过程差 1 批/格）
--       · 投入侧尺寸来自 Product.prdname（7 开头取 9-10 位，否则 5-6 位）
--       · 不良侧尺寸来自 LineMatReturnLot.MatSize（与投入侧不是同一个来源）
--       · 投入行排除 NPI 楼层；但**不良率的分母（#InputQty）不排除 NPI**
--       · 不良率 = NGQty * 100.0 / InputQty，先 CAST 成 DECIMAL(18,4) 再进结果集
IF OBJECT_ID(N'tempdb..MX04_Baseline') IS NOT NULL DROP TABLE tempdb..MX04_Baseline;

CREATE TABLE tempdb..MX04_Baseline (
    楼层  NVARCHAR(100),
    线体  NVARCHAR(100),
    尺寸  NVARCHAR(100),
    类型  NVARCHAR(100),
    年月  VARCHAR(7),
    值    DECIMAL(38,4)
);

;WITH InputBase AS (
    SELECT CONVERT(VARCHAR(7), a.CreateDate, 120) AS ym,
           f.WorkFloorName AS 楼层,
           w.WorkcenterName AS 线体,
           CASE WHEN p.prdname LIKE '7%' THEN SUBSTRING(p.prdname, 9, 2)
                ELSE SUBSTRING(p.prdname, 5, 2) END AS 尺寸,
           COUNT(1) AS InputQty
    FROM dbo.LotFirstMove a WITH (NOLOCK)
    JOIN dbo.Workcenter w WITH (NOLOCK) ON w.WorkcenterId = a.WorkcenterId
    JOIN dbo.WorkFloor f WITH (NOLOCK) ON f.WorkFloorId = w.WorkFloorId
    JOIN dbo.MO b ON b.MOId = a.MOId
    JOIN dbo.Product p ON p.ProductId = b.ProductId
    WHERE a.CreateDate >= '2026-01-01' AND a.CreateDate < '2027-01-01'
      AND f.FactoryId = N'FAC1000000U9'
    GROUP BY CONVERT(VARCHAR(7), a.CreateDate, 120),
             f.WorkFloorName,
             w.WorkcenterName,
             CASE WHEN p.prdname LIKE '7%' THEN SUBSTRING(p.prdname, 9, 2)
                  ELSE SUBSTRING(p.prdname, 5, 2) END
),
InputQtyAll AS (
    SELECT ym, 楼层, 线体, 尺寸, SUM(InputQty) AS InputQty
    FROM InputBase
    GROUP BY ym, 楼层, 线体, 尺寸
),
RankedNG AS (
    SELECT l.LotSN, l.NGType, l.MatSize, l.WorkcenterName,
           CONVERT(VARCHAR(7), l.CreateDate, 120) AS ym,
           ROW_NUMBER() OVER (PARTITION BY l.LotSN ORDER BY l.CreateDate DESC) AS rn
    FROM dbo.LineMatReturnLot l WITH (NOLOCK)
    JOIN dbo.LineMatReturn m WITH (NOLOCK) ON m.LineMatReturnId = l.LineMatReturnId
    JOIN dbo.Workcenter w WITH (NOLOCK) ON w.WorkcenterName = l.WorkcenterName
    JOIN dbo.WorkFloor f WITH (NOLOCK) ON f.WorkFloorId = w.WorkFloorId
    WHERE l.NGType IN (N'来料不良', N'来料破屏', N'制程不良', N'制程破屏')
      AND l.CreateDate >= '2026-01-01' AND l.CreateDate < '2027-01-01'
      AND l.IsCancel = 0 AND m.RtnSource = 'WIP'
      AND f.FactoryId = N'FAC1000000U9'
),
NGQty AS (
    SELECT n.ym,
           f.WorkFloorName AS 楼层,
           n.WorkcenterName AS 线体,
           n.MatSize AS 尺寸,
           n.NGType AS 类型,
           CAST(COUNT(DISTINCT n.LotSN) AS DECIMAL(18,4)) AS NGQty
    FROM RankedNG n
    JOIN dbo.Workcenter w WITH (NOLOCK) ON w.WorkcenterName = n.WorkcenterName
    JOIN dbo.WorkFloor f WITH (NOLOCK) ON f.WorkFloorId = w.WorkFloorId
    WHERE n.rn = 1
    GROUP BY n.ym, f.WorkFloorName, n.WorkcenterName, n.MatSize, n.NGType
)
INSERT tempdb..MX04_Baseline (楼层, 线体, 尺寸, 类型, 年月, 值)
SELECT i.楼层, i.线体, i.尺寸, N'投入', i.ym, i.InputQty
FROM InputQtyAll i
WHERE i.楼层 <> N'NPI'
UNION ALL
SELECT g.楼层, g.线体, g.尺寸, g.类型, g.ym, g.NGQty
FROM NGQty g
UNION ALL
SELECT g.楼层, g.线体, g.尺寸, g.类型 + N'率', g.ym,
       CAST(ISNULL(g.NGQty * 100.0 / NULLIF(i.InputQty, 0), 0) AS DECIMAL(18,4))
FROM NGQty g
JOIN InputQtyAll i
  ON i.ym = g.ym AND i.楼层 = g.楼层 AND i.线体 = g.线体 AND i.尺寸 = g.尺寸;

SELECT COUNT(*) AS baseline_rows, SUM(值) AS baseline_value_sum FROM tempdb..MX04_Baseline;

-- ③-3 过程输出列清单：独立重算过程的月份集合
--     月份 = 投入侧月份（排除 NPI 楼层）∪ 不良侧月份（不排除 NPI）
DECLARE @months TABLE (ym VARCHAR(7));

-- 两路合并用 UNION（自带去重）；不要用「两路各 INSERT + 事后 DELETE 重复」
-- —— 那会把重复月份整行删掉，月份集合直接残缺
INSERT @months (ym)
SELECT ym FROM (
    SELECT DISTINCT CONVERT(VARCHAR(7), a.CreateDate, 120) AS ym
    FROM dbo.LotFirstMove a WITH (NOLOCK)
    JOIN dbo.Workcenter w WITH (NOLOCK) ON w.WorkcenterId = a.WorkcenterId
    JOIN dbo.WorkFloor f WITH (NOLOCK) ON f.WorkFloorId = w.WorkFloorId
    JOIN dbo.MO b ON b.MOId = a.MOId
    JOIN dbo.Product p ON p.ProductId = b.ProductId
    WHERE a.CreateDate >= '2026-01-01' AND a.CreateDate < '2027-01-01'
      AND f.FactoryId = N'FAC1000000U9' AND f.WorkFloorName <> N'NPI'
    UNION
    SELECT DISTINCT CONVERT(VARCHAR(7), l.CreateDate, 120)
    FROM dbo.LineMatReturnLot l WITH (NOLOCK)
    JOIN dbo.LineMatReturn m WITH (NOLOCK) ON m.LineMatReturnId = l.LineMatReturnId
    WHERE l.NGType IN (N'来料不良', N'来料破屏', N'制程不良', N'制程破屏')
      AND l.CreateDate >= '2026-01-01' AND l.CreateDate < '2027-01-01'
      AND l.IsCancel = 0 AND m.RtnSource = 'WIP'
) t;

DECLARE @monthnames NVARCHAR(MAX);
DECLARE @coldefs   NVARCHAR(MAX);

SELECT @monthnames = STUFF((
        SELECT ',' + QUOTENAME(LEFT(ym, 4) + N'年' + RIGHT(ym, 2) + N'月')
        FROM @months
        ORDER BY 1
        FOR XML PATH('')), 1, 1, '');

SELECT @coldefs = STUFF((
        SELECT ',' + QUOTENAME(LEFT(ym, 4) + N'年' + RIGHT(ym, 2) + N'月') + N' DECIMAL(38,4)'
        FROM @months
        ORDER BY 1
        FOR XML PATH('')), 1, 1, '');

SELECT @monthnames AS month_columns;

-- ③-4 过程输出 → tempdb..MX04_ProcOut → 摊平成行 → 与基准双向 EXCEPT（必须 0 行）
--     整段一个动态批次：建表、INSERT … EXEC、UNPIVOT、比对
IF OBJECT_ID(N'tempdb..MX04_ProcOut') IS NOT NULL DROP TABLE tempdb..MX04_ProcOut;

DECLARE @batch NVARCHAR(MAX) =
N'CREATE TABLE tempdb..MX04_ProcOut (楼层 NVARCHAR(100), 线体 NVARCHAR(100), 尺寸 NVARCHAR(100), 类型 NVARCHAR(100)'
+ CASE WHEN @coldefs = '' THEN N'' ELSE N', ' + @coldefs END + N');'
+ N'
INSERT INTO tempdb..MX04_ProcOut
EXEC dbo.QMS_GetLineMatReturnData_B @StartDate = ''2026-01-01'', @EndDate = ''2027-01-01'';
'
+ N'
;WITH ProcLong AS (
    SELECT 楼层, 线体, 尺寸, 类型,
           LEFT(ym, 4) + ''-'' + SUBSTRING(ym, 6, 2) AS 年月,
           val AS 值
    FROM tempdb..MX04_ProcOut
    UNPIVOT (val FOR ym IN (' + @monthnames + N')) AS unpvt
)
SELECT ''仅过程有'' AS 差异方向, x.楼层, x.线体, x.尺寸, x.类型, x.年月, x.值
FROM (
    SELECT 楼层, 线体, 尺寸, 类型, 年月, 值 FROM ProcLong
    EXCEPT
    SELECT 楼层, 线体, 尺寸, 类型, 年月, 值 FROM tempdb..MX04_Baseline
) x
UNION ALL
SELECT ''仅基准有'', y.楼层, y.线体, y.尺寸, y.类型, y.年月, y.值
FROM (
    SELECT 楼层, 线体, 尺寸, 类型, 年月, 值 FROM tempdb..MX04_Baseline
    EXCEPT
    SELECT 楼层, 线体, 尺寸, 类型, 年月, 值 FROM ProcLong
) y;
';

EXEC sp_executesql @batch;

-- ⑤ 异常日志：部署后不应有本过程的 CATCH 记录
SELECT TOP 20 SqlProcedureIssueLogId, ProcName, IssueType, StepCode, ErrNumber, ErrLine, ErrMessage, CreateDate
FROM dbo.SqlProcedureIssueLog
WHERE ProcName = N'QMS_GetLineMatReturnData_B'
ORDER BY SqlProcedureIssueLogId DESC;

-- 清理核对表（事务回滚也会带走，这里是显式兜底）
DROP TABLE tempdb..MX04_ProcOut;
DROP TABLE tempdb..MX04_Baseline;
