-- 总装正式 OrBitXIZC · QMS_GetLineMatReturnData_B 厂区判据修复
-- 源：库内原文（modify_date 2026-10-20 15:39:24 / 5,907 字符），只改厂区判据一处
-- 与 QMS_GetLineMatReturnData（2025-12-08 版）判据一致：LIKE 'Z%'
-- 执行：SSMS 连 172.16.8.31 的 OrBitXIZC 库，整份执行
--
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/*

EXEC dbo.QMS_GetScrnCheckList
    @I_ReturnMessage = N'' , -- nvarchar(max)
    @BeginDate = '2023-10-11' , -- datetime
    @EndDate = '2023-10-11' -- datetime

*/

-- =============================================
-- Author:		<1003351>
-- Create date: <2026-7-1>
-- Description:	<退料不良统计>
-- Rev: 1.00    
-- =============================================
ALTER PROCEDURE [dbo].[QMS_GetLineMatReturnData_B]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,   --返回的信息,支持多语言 
	@StartDate DATETIME=NULL,
	@EndDate DATETIME=NULL 
AS
BEGIN
	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--DECLARE @Ndtime DATETIME=GETDATE()

	--DECLARE @CurrentYear INT = YEAR(@Ndtime);
	--DECLARE @YearStart DATETIME = DATEFROMPARTS(@CurrentYear, 1, 1);
	--DECLARE @YearEnd DATETIME =  DATEADD(YEAR,1,@YearStart);
	 
	IF (@StartDate IS NULL or @StartDate='') AND (@EndDate IS NULL or @EndDate ='')
	BEGIN
		
		SET @StartDate= DATEFROMPARTS(YEAR(GETDATE()), 1, 1);
		SET @EndDate =  DATEADD(YEAR,1,@StartDate);

	END 


	--月份/楼层投入数  
	SELECT
	COUNT(1) InputQty,
	CONVERT( VARCHAR(7) ,a.CreateDate,120) YearMonth,
	f.WorkFloorName  ,w.WorkcenterName, CASE WHEN prdname LIKE '7%' THEN SUBSTRING(prdname,9,2) ELSE SUBSTRING(prdname,5,2) END MatSize
	INTO #RData 
	--FORAT (a. CreateDate, yyyy-m’), f. WorkFloorName, COUNT(DISTINCT a. LotId) InputQty
	FROM dbo.LotFirstMove a WITH(NOLOCK)
	INNER JOIN dbo.Workcenter w WITH (NOLOCK) ON w.WorkcenterId = a.WorkcenterId
	INNER JOIN dbo.WorkFloor F WITH(NOLOCK) on f.WorkFloorId = w.WorkFloorId
	INNER JOIN dbo.MO b ON b.MOId = a.MOId
	INNER JOIN dbo.Product p ON p.ProductId = b.ProductId
	WHERE a.CreateDate >= @StartDate AND  a.CreateDate < @EndDate
	GROUP BY CONVERT( VARCHAR(7) ,a.CreateDate,120),f.WorkFloorName ,w.WorkcenterName,p.prdname
	OPTION (RECOMPILE); 

	SELECT YearMonth,WorkFloorName , WorkcenterName,MatSize,SUM(InputQty) InputQty
	INTO #ResultData
	FROM #RData GROUP BY YearMonth,WorkFloorName , WorkcenterName,MatSize
	 
	--不良统计
	;WITH RankedRecords AS ( 
		 SELECT  
			ROW_NUMBER() OVER (PARTITION BY l.LineMatReturnId ORDER BY l.CreateDate DESC) AS RowNum, 
			l.WorkcenterName,
			l.LotQty, 
			l.CreateDate,
			LOTSN,
			l.NGType,
			l.MatSize,
			CONVERT( VARCHAR(7) ,l.CreateDate,120)  YearMonth 
		FROM dbo.LineMatReturnLot l WITH (NOLOCK) 
		INNER JOIN LineMatReturn m WITH(NOLOCK) ON m.LineMatReturnId = l.LineMatReturnId
		WHERE l.NGType IN (
				N'来料不良',
				N'来料破屏', 
				N'制程不良',
				N'制程破屏'
			) 
		-- 厂区判据：深圳线体 Z301-Z518（TV3F / TV4F / TV5F）；NPI 线体不计入不良
		AND l.WorkcenterName LIKE 'Z%'
		AND  l.CreateDate >= @StartDate AND  l.CreateDate < @EndDate   AND  l.IsCancel = 0   AND m.RtnSource='WIP' 
	)   
	SELECT YearMonth,
		f.WorkFloorName, 
		a.WorkcenterName,
		NGType,
		MatSize,
		CAST(COUNT( DISTINCT LOTSN) AS DECIMAL(18,4)) NGQty 
	INTO #NGData 
	FROM RankedRecords a
	INNER JOIN dbo.Workcenter w WITH(NOLOCK) ON w.WorkcenterName = a.WorkcenterName
	INNER JOIN dbo.WorkFloor f WITH(NOLOCK)  ON f.WorkFloorId = w.WorkFloorId 
	GROUP BY YearMonth,f.WorkFloorName,a.WorkcenterName, NGType,MatSize
	 
	  
	INSERT INTO #NGData
	(
		YearMonth,
	    WorkFloorName,
		WorkcenterName,
		MatSize,
	    NGType,
		NGQty 
	)  
	SELECT YearMonth,WorkFloorName,WorkcenterName,MatSize,'投入',InputQty FROM #ResultData  WHERE WorkFloorName<>'NPI'
	UNION 
	SELECT a.YearMonth,a.WorkFloorName,a.WorkcenterName,a.MatSize,NGType+'率', 
	CAST(
        ISNULL(
            SUM(a.NGQty) * 100.0 / NULLIF(SUM(b.InputQty), 0),  -- 分组汇总后再除法
            0
        ) AS DECIMAL(18, 4)
    ) AS NGRate
	FROM #NGData a 
	INNER JOIN #ResultData b ON b.YearMonth = a.YearMonth AND a.WorkFloorName=b.WorkFloorName AND b.MatSize = a.MatSize
	GROUP BY  a.YearMonth,a.WorkFloorName,a.WorkcenterName,a.MatSize,NGType 
	--UNION 
	--SELECT a.YearMonth,a.WorkFloorName,a.WorkcenterName,a.MatSize,'来料破屏率',CAST(a.NGQty/NULLIF(b.InputQty,0)*1.0*100   AS DECIMAL(18,4))
	--FROM #NGData a 
	--INNER JOIN #ResultData b ON b.YearMonth = a.YearMonth AND a.WorkFloorName=b.WorkFloorName AND b.MatSize = a.MatSize  WHERE NGType='来料破屏' 
	--UNION 
	--SELECT a.YearMonth,a.WorkFloorName,a.WorkcenterName,a.MatSize,'制程不良率',CAST(a.NGQty/NULLIF(b.InputQty,0)*1.0*100   AS DECIMAL(18,4))
	--FROM #NGData a 
	--INNER JOIN #ResultData b ON b.YearMonth = a.YearMonth AND a.WorkFloorName=b.WorkFloorName AND b.MatSize = a.MatSize  WHERE NGType='制程不良'  
	--UNION 
	--SELECT a.YearMonth,a.WorkFloorName,a.WorkcenterName,a.MatSize,'制程破屏率',CAST(a.NGQty/NULLIF(b.InputQty,0)*1.0*100   AS DECIMAL(18,4))
	--FROM #NGData a 
	--INNER JOIN #ResultData b ON b.YearMonth = a.YearMonth AND a.WorkFloorName=b.WorkFloorName AND b.MatSize = a.MatSize  WHERE NGType='制程破屏'   
	 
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
	 
    RETURN 0;
	
END;
