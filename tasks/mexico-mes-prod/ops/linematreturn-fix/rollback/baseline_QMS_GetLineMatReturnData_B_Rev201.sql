
-- =============================================
-- Author:		<1003351>
-- Create date: <2026-7-1>
-- Description:	<退料不良统计>
-- Rev: 2.01  2026-12-01 补漏：ROW_NUMBER 真正生效（每批次只计一次，取最新）+ 厂区过滤前置
-- =============================================
CREATE PROCEDURE [dbo].[QMS_GetLineMatReturnData_B]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,   --返回的信息,支持多语言
	@StartDate DATETIME = NULL,
	@EndDate DATETIME = NULL
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    BEGIN TRY

        SET @I_ReturnMessage = '';

        -- 参数：开始缺省为本年 1 月 1 日，结束缺省为开始日的次年 1 月 1 日（沿用历史口径）
        IF @StartDate IS NULL
            SET @StartDate = DATEFROMPARTS(YEAR(GETDATE()), 1, 1);

        IF @EndDate IS NULL
            SET @EndDate = DATEADD(YEAR, 1, @StartDate);

        IF @StartDate > @EndDate
        BEGIN
            SET @I_ReturnMessage = N'ServerMessage:开始日期不能大于结束日期!';
            RETURN -1;
        END;

        --月份/楼层/线体/尺寸投入数
        SELECT
		COUNT(1) InputQty,
		CONVERT( VARCHAR(7) ,a.CreateDate,120) YearMonth,
		f.WorkFloorName  ,w.WorkcenterName, CASE WHEN prdname LIKE '7%' THEN SUBSTRING(prdname,9,2) ELSE SUBSTRING(prdname,5,2) END MatSize
		INTO #RData
		FROM dbo.LotFirstMove a WITH(NOLOCK)
		INNER JOIN dbo.Workcenter w WITH (NOLOCK) ON w.WorkcenterId = a.WorkcenterId
		INNER JOIN dbo.WorkFloor F WITH(NOLOCK) on f.WorkFloorId = w.WorkFloorId
		INNER JOIN dbo.MO b ON b.MOId = a.MOId
		INNER JOIN dbo.Product p ON p.ProductId = b.ProductId
		WHERE a.CreateDate >= @StartDate AND  a.CreateDate < @EndDate
		  AND f.FactoryId = N'FAC1000000U9'   -- 墨西哥车间（AMTC BAJA IMMEX），本实例另含 VNTV1F / VNTVSC
		GROUP BY CONVERT( VARCHAR(7) ,a.CreateDate,120),f.WorkFloorName ,w.WorkcenterName,p.prdname
		OPTION (RECOMPILE);

		SELECT YearMonth,WorkFloorName , WorkcenterName,MatSize,SUM(InputQty) InputQty
		INTO #InputQty
		FROM #RData GROUP BY YearMonth,WorkFloorName , WorkcenterName,MatSize;

		--不良统计：按批次 LOTSN 去重（同一批次多次退料只取最新一条）
		;WITH RankedRecords AS (
			 SELECT
				ROW_NUMBER() OVER (PARTITION BY l.LotSN ORDER BY l.CreateDate DESC) AS RowNum,
				l.WorkcenterName,
				l.LotQty,
				l.CreateDate,
				LOTSN,
				l.NGType,
				l.MatSize,
				CONVERT( VARCHAR(7) ,l.CreateDate,120)  YearMonth
			FROM dbo.LineMatReturnLot l WITH (NOLOCK)
			INNER JOIN LineMatReturn m WITH(NOLOCK) ON m.LineMatReturnId = l.LineMatReturnId
			INNER JOIN dbo.Workcenter w WITH(NOLOCK) ON w.WorkcenterName = l.WorkcenterName
			INNER JOIN dbo.WorkFloor f WITH(NOLOCK) ON f.WorkFloorId = w.WorkFloorId
			WHERE l.NGType IN (
					N'来料不良',
					N'来料破屏',
					N'制程不良',
					N'制程破屏'
				)
			AND  l.CreateDate >= @StartDate AND  l.CreateDate < @EndDate   AND  l.IsCancel = 0   AND m.RtnSource='WIP'
			AND  f.FactoryId = N'FAC1000000U9'
		)
		SELECT YearMonth,
			f.WorkFloorName,
			a.WorkcenterName,
			NGType,
			MatSize,
			CAST(COUNT( DISTINCT LOTSN) AS DECIMAL(18,4)) NGQty
		INTO #NGQty
		FROM RankedRecords a
		INNER JOIN dbo.Workcenter w WITH(NOLOCK) ON w.WorkcenterName = a.WorkcenterName
		INNER JOIN dbo.WorkFloor f WITH(NOLOCK)  ON f.WorkFloorId = w.WorkFloorId
		WHERE a.RowNum = 1 AND f.FactoryId = N'FAC1000000U9'
		GROUP BY YearMonth,f.WorkFloorName,a.WorkcenterName, NGType,MatSize;

		--不良率：分子=同月同线体同尺寸同类型的不良批次数，分母=同月同线体同尺寸的投入批次数
		SELECT a.YearMonth,
			a.WorkFloorName,
			a.WorkcenterName,
			a.MatSize,
			a.NGType + N'率' AS NGType,
			CAST(
				ISNULL(
					SUM(a.NGQty) * 100.0 / NULLIF(SUM(b.InputQty), 0),  -- 分组汇总后再除法
					0
				) AS DECIMAL(18, 4)
			) AS NGQty
		INTO #NGRate
		FROM #NGQty a
		INNER JOIN #InputQty b
				ON b.YearMonth = a.YearMonth
			   AND b.WorkFloorName = a.WorkFloorName
			   AND b.WorkcenterName = a.WorkcenterName
			   AND b.MatSize = a.MatSize
		GROUP BY a.YearMonth,a.WorkFloorName,a.WorkcenterName,a.MatSize,a.NGType;

		--投入行 + 不良行 + 不良率行
		SELECT YearMonth,WorkFloorName,WorkcenterName,MatSize,N'投入' AS NGType,InputQty AS NGQty
		INTO #NGData
		FROM #InputQty WHERE WorkFloorName<>N'NPI'
		UNION ALL
		SELECT YearMonth,WorkFloorName,WorkcenterName,MatSize,NGType,NGQty FROM #NGQty
		UNION ALL
		SELECT YearMonth,WorkFloorName,WorkcenterName,MatSize,NGType,NGQty FROM #NGRate;

		IF NOT EXISTS (SELECT 1 FROM #NGData)
		BEGIN
			SELECT CAST(NULL AS NVARCHAR(100)) AS [楼层],
				CAST(NULL AS NVARCHAR(100)) AS [线体],
				CAST(NULL AS NVARCHAR(100)) AS [尺寸],
				CAST(NULL AS NVARCHAR(100)) AS [类型];
			SET @I_ReturnMessage = N'ServerMessage:查询区间内没有数据';
			DROP TABLE #RData;
			DROP TABLE #InputQty;
			DROP TABLE #NGQty;
			DROP TABLE #NGRate;
			DROP TABLE #NGData;
			RETURN 0;
		END;

		DECLARE @PivotColumns NVARCHAR(MAX);
		DECLARE @SQL NVARCHAR(MAX);

		-- 动态生成PIVOT列
		SELECT @PivotColumns = STUFF(
			(SELECT DISTINCT ',[' + LEFT(YearMonth, 4) + '年' + RIGHT(YearMonth, 2) + '月]'
				FROM #NGData
				ORDER BY 1
				FOR XML PATH('')),
			1, 1, '');

		-- 构建动态SQL
		SET @SQL = N'
	WITH BaseData AS (
			SELECT
				LEFT(YearMonth, 4) + ''年'' + RIGHT(YearMonth, 2) + ''月'' AS DisplayDate,
				REPLACE(WorkFloorName, ''TV'', '''')  AS FloorName,
				WorkcenterName,
				MatSize,
				NGType,
				NGQty
			FROM #NGData
		)
	SELECT
		FloorName AS [楼层],
		WorkcenterName as [线体],
		MatSize as [尺寸],
		NGType AS [类型],
		' + @PivotColumns + '
	FROM (
			SELECT
				FloorName,
				WorkcenterName,
				MatSize,
				NGType,
				DisplayDate,
				NGQty
			FROM BaseData
		) AS SourceTable
	PIVOT (
		SUM(NGQty)
		FOR DisplayDate IN (' + @PivotColumns + ')
	) AS PivotTable
	ORDER BY
		FloorName,
		WorkcenterName,
		MatSize,
		CASE
			WHEN NGType = ''投入'' THEN 0
			WHEN NGType LIKE ''%率'' THEN 2
			ELSE 1
		END,
		NGType;';

		-- 执行动态SQL
		EXEC sp_executesql @SQL;

		SET @I_ReturnMessage = N'ServerMessage:操作成功';

		DROP TABLE #RData;
		DROP TABLE #InputQty;
		DROP TABLE #NGQty;
		DROP TABLE #NGRate;
		DROP TABLE #NGData;

		RETURN 0;

	END TRY
	BEGIN CATCH

		DECLARE @ErrNum INT = ERROR_NUMBER();
		DECLARE @ErrLine INT = ERROR_LINE();
		DECLARE @ErrMsg NVARCHAR(4000) = ERROR_MESSAGE();

		INSERT INTO dbo.SqlProcedureIssueLog (
			ProcName,
			IssueType,
			StepCode,
			Message,
			ErrNumber,
			ErrLine,
			ErrMessage,
			ParamBrief
		)
		VALUES (
			N'QMS_GetLineMatReturnData_B',
			N'SQL_EXCEPTION',
			N'CATCH',
			N'退料不良统计异常',
			@ErrNum,
			@ErrLine,
			@ErrMsg,
			CONCAT(N'@StartDate=', ISNULL(CONVERT(NVARCHAR(30), @StartDate, 121), N'NULL'),
				N'; @EndDate=', ISNULL(CONVERT(NVARCHAR(30), @EndDate, 121), N'NULL'))
		);

		SET @I_ReturnMessage = N'ServerMessage:' + ERROR_MESSAGE();
		RETURN -1;

	END CATCH

END;
