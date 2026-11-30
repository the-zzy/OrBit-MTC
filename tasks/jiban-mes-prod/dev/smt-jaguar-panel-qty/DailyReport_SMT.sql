
-- =============================================
-- Author:<Wang AnLiang>
-- Create date: <2019.01.07>
-- Description:<MES看板-DIP产线报表>
-- Rev:1.00
-- =============================================

/*

 EXEC DailyReport_SMT
    @WorkcenterName  = 'S08' ,
    @NowDate  = '2021-07-21' ,
    @CurrTime  = '2021-07-22 07:29:00'

	修改日志：

	2019.03.06 增加微信推送 异常效率 
	2019.05.22 产能计算方式， 从点数计划，变更为固定的产能
	2019.06.10 增加异常AB面计算， 异常AB面需要统计， 不然会多算。 
	2019.07.24 转线时间修改
	2019.09.02 自动扣减试产工时

	1. 同机型同品号A转B面，扣除一次，如果B再转A，还需扣除一次
	2. 批量小于50的也需要扣除一次
	3. X系列机器（27-30线）由于是双轨相当于同时转两条线，转线时间规定是扣除45分钟
	4. SMT/DIP白夜班交接班时间转线，当班和对班均需要计算转线时间，但转线时间总和不超过转线规定的工时，转线的补贴平均分配。

*/
ALTER PROCEDURE [dbo].[DailyReport_SMT]
    @WorkcenterName VARCHAR(30) = '' ,
    @NowDate DATETIME = '' ,
    @CurrTime DATETIME = ''
AS
BEGIN
	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    DECLARE @WorkcenterCount INT= 0;
    DECLARE @Seq INT= 0;
    DECLARE @WorkTimeGroup VARCHAR(20)= 'SMT';
    DECLARE @WorkcenterId VARCHAR(20)= '';
    DECLARE @WorkDate DATE= '';
    DECLARE @WorkStartTime DATETIME= '';
    DECLARE @WorkEndTime DATETIME= '';
    DECLARE @ChgModelTime INT= 0;
    DECLARE @ChgModelQty INT= 0;
    DECLARE @ChgModelCount INT= 0;
    DECLARE @ForkPlateQty INT = 0;

    IF @WorkcenterName IN ( 'S81', 'S82', 'S83', 'S84' )--试产线体
        RETURN 0;

	-- 生产线别
    DECLARE @TempWorkcenterName TABLE
        (
          PageIndex INT DEFAULT 0 ,
          Seq INT DEFAULT 0 ,
          WorkcenterId VARCHAR(20) ,
          WorkcenterName VARCHAR(20)
        );

	
	-- 电子看板数据表	
    DECLARE @TempPage TABLE
        (
          ID INT ,
          Page1 NVARCHAR(50) ,
          Page2 NVARCHAR(100) ,
          Page3 NVARCHAR(100) ,
          Page4 NVARCHAR(100)
        );   
	-- 当前生产线当天的产出
    DECLARE @TempCurrUpLine TABLE
        (
          Seq INT IDENTITY(1, 1) ,
          DCStoveStationScanId VARCHAR(50) ,
          LotId VARCHAR(20) DEFAULT '' ,
          MOId VARCHAR(20) ,
          WorkcenterId VARCHAR(20) ,
          WorkcenterName VARCHAR(20) ,
          ProductId VARCHAR(30) ,
          SideType VARCHAR(10) ,
          CreateDate DATETIME ,
          DiffTime INT ,
          LastCreateDate DATETIME ,
          OutputQty INT DEFAULT 0 ,
          SeqDesc INT DEFAULT 0 ,
          IsClear INT DEFAULT 0
        );

	-- 实际工作时间
    DECLARE @TempActualWorkTime TABLE
        (
          Seq INT IDENTITY(1, 1) ,
          WorkTimeSetId VARCHAR(20) ,
          WorkcenterId VARCHAR(20) ,
          WorkcenterName VARCHAR(20) ,
          WorkStartTime DATETIME ,
          WorkEndTime DATETIME ,
          ActualStartTime DATETIME ,
          ActualEndTime DATETIME ,
          CurrWorkTime DATETIME ,
          ActualWorkTime INT
        );

	-- 实际上线的记录
    DECLARE @TempActualUpline TABLE
        (
          Seq INT IDENTITY(1, 1)
                  PRIMARY KEY ,
          DCStoveStationScanId VARCHAR(50) ,
          LotId VARCHAR(20) ,
          MOId VARCHAR(20) ,
          WorkcenterId VARCHAR(20) ,
          WorkcenterName VARCHAR(30) ,
          SideType VARCHAR(10) ,
          ProductId VARCHAR(30) ,
          CreateDate DATETIME ,
          DiffTime INT ,
          LastCreateDate DATETIME DEFAULT '' ,
          OutputQty INT DEFAULT 0
        );
	-- 转拉时间 按品号不一致视为转拉一次
    DECLARE @TempSOChangeModel TABLE
        (
          Seq INT IDENTITY(1, 1) ,
          WorkcenterId VARCHAR(20) ,
          WorkcenterName VARCHAR(20) ,
          MOId VARCHAR(20) ,
          MOName VARCHAR(30) ,
          SideType VARCHAR(20) ,
          ModelName VARCHAR(30) ,
          ProductId VARCHAR(20) ,
          ProductName VARCHAR(50) ,
          ChangeModelType INT DEFAULT 0 ,
          ChangeModelTime INT ,
          PPModelFlag INT DEFAULT 0 ,
          LastCreateDate DATETIME ,
          OutputQty INT ,
          AllLossTime INT DEFAULT 0 ,
          RealLossTime INT DEFAULT 0 ,
          SeqGroup INT DEFAULT 0 ,
          FEVOR VARCHAR(20) DEFAULT '' ,
          ChgModelBonus INT DEFAULT 0
        );

    DECLARE @TempSOChangeModelDetail TABLE
        (
          Seq INT IDENTITY(1, 1) ,
          WorkcenterId VARCHAR(20) ,
          WorkcenterName VARCHAR(20) ,
          MOId VARCHAR(20) ,
          SideType VARCHAR(20) ,
          ProductId VARCHAR(50) DEFAULT '' ,
          ProductName VARCHAR(50) DEFAULT '' ,
          ChangeModelTime INT ,
          LastCreateDate DATETIME ,
          OutputQty INT ,
          AllLossTime INT DEFAULT 0 ,
          RealLossTime INT DEFAULT 0 ,
          SeqGroup INT DEFAULT 0
        );

    DECLARE @TempSOChangeModelTotal TABLE
        (
          Seq INT IDENTITY(1, 1) ,
          WorkcenterId VARCHAR(20) ,
          WorkcenterName VARCHAR(20) ,
          MOId VARCHAR(20) ,
          SideType VARCHAR(20) ,
          ProductId VARCHAR(50) DEFAULT '' ,
          ProductName VARCHAR(50) DEFAULT '' ,
          ChangeModelTime INT ,
          LastCreateDate DATETIME ,
          OutputQty INT ,
          AllLossTime INT DEFAULT 0 ,
          RealLossTime INT DEFAULT 0 ,
          SeqGroup INT DEFAULT 0
        );

	-- 长时间没有产出的时间
    DECLARE @TempLossWorkTime TABLE
        (
          Seq INT DEFAULT 0 ,
          WorkcenterId VARCHAR(20) ,
          WorkcenterName VARCHAR(20) ,
          WorkStartTime DATETIME ,
          WorkEndTime DATETIME ,
          MOId VARCHAR(20) ,
          MoStartTime DATETIME ,
          MoEndTime DATETIME ,
          LossWorkTime INT
        );

	-- 汇总信息
    DECLARE @TempMasterInfo TABLE
        (
          Seq INT IDENTITY(1, 1) ,
          WorkcenterId VARCHAR(20) ,
          WorkcenterName VARCHAR(20) ,
          MOId VARCHAR(20) ,
          MOName VARCHAR(20) ,
          ProductId VARCHAR(20) ,
          ProductName VARCHAR(30) ,
          SideType VARCHAR(10) ,
          MachinePoint INT ,
          Rhythm NUMERIC(18, 2) ,
          Capacity NUMERIC(18, 2) ,
          WorkTime INT ,
          StdWorkTime INT DEFAULT 0 ,
          LossWorkTime INT ,
          PPModelTime INT DEFAULT 0 ,
          ActPPModelTime INT DEFAULT 0 ,
          ChangeModelTime INT DEFAULT 0 ,  -- 转拉时间算入计划达成率
          ChangeModelType NVARCHAR(10) DEFAULT '' ,
          PlanStopLineTime INT DEFAULT 0 ,  -- 计划达成率算入计划达成率
          StdWorkTimePlus INT DEFAULT 0 ,   -- 转拉时间 和 计划达成率的和
          ActChgModelTime INT DEFAULT 0 ,
          ExceptionTime INT DEFAULT 0 ,
          ActExceptionTime INT DEFAULT 0 ,
          ExceptionTime0 INT DEFAULT 0 ,
          ExceptionTime1 INT DEFAULT 0 ,
          ExceptionTime2 INT DEFAULT 0 ,
          ExceptionTime3 INT DEFAULT 0 ,
          ExceptionTime4 INT DEFAULT 0 ,
          ExceptionTime5 INT DEFAULT 0 ,
          ExceptionTime6 INT DEFAULT 0 ,
          ExceptionTime7 INT DEFAULT 0 ,
          PureWorkTime INT ,
          FirstCreateDate DATETIME
        );

	-- 用于保存异常停拉时间
    DECLARE @TempExceptionTime TABLE
        (
          ExceptionTimeSetId VARCHAR(20) ,
          ExceptionType VARCHAR(10) ,
          ProductId VARCHAR(20) ,
          Capacity NUMERIC(18, 2) ,
          LossQty INT ,
          WorkcenterId VARCHAR(20) ,
          WorkcenterName VARCHAR(20) ,
          WorkStartTime VARCHAR(40) ,
          WorkEndTime VARCHAR(40) ,
          RestStartTime VARCHAR(40) ,
          RestEndTime VARCHAR(40) ,
          MOName VARCHAR(30) ,
          SOName VARCHAR(30) ,
          SideType VARCHAR(20) DEFAULT '' ,
          ExceptionStartTime DATETIME ,
          ExceptionEndTime DATETIME ,
          ExceptionTime INT DEFAULT 0 ,
          CreateDate DATETIME
        );

	-- 计划和实际 按工单
    DECLARE @TempMOPlanOutput TABLE
        (
          MOId VARCHAR(20) ,
          MOName VARCHAR(20) ,
          ProductId VARCHAR(20) ,
          ProductName VARCHAR(30) ,
          WorkTime INT ,
          StdWorkTime INT DEFAULT 0 ,
          InputTime INT ,
          ChgModelTime INT DEFAULT 0 ,
          ActChgModelTime INT DEFAULT 0 ,
          ActPPModelTime INT DEFAULT 0 ,
          ChgModelQty INT DEFAULT 0 ,
          Rhythm NUMERIC(18, 2) ,
          SideType VARCHAR(20) ,
          Capacity NUMERIC(18, 2) ,
          PCBPoint INT ,
          CreateDate DATETIME ,
          StdPlanQty NUMERIC(18, 2) DEFAULT 0 ,
          PlanQty NUMERIC(18, 2) ,
          OutputQty INT ,
          ForkPlateQty INT
        );
	-- 具体的产能
    --DECLARE @TempProductCapacity TABLE
    --    (
    --      [MOId] CHAR(12) ,
    --      [MOName] NVARCHAR(50) ,
    --      WorkcenterId VARCHAR(20) ,
    --      WorkcenterName VARCHAR(20) ,
    --      [ProductId] CHAR(12) ,
    --      [MachinePoint] INT ,
    --      [SideType] CHAR(1) ,
    --      [Side] VARCHAR(10) ,
    --      [BSidePoint] INT ,
    --      [BOMReqQty] DECIMAL(18, 0) ,
    --      [ASidePoint] DECIMAL(18, 0) ,
    --      [WorkedPoint] DECIMAL(18, 0)
    --    );

    DECLARE @TempProductCapacity TABLE
        (
          WorkcenterId VARCHAR(20) ,
          ProductId CHAR(12) ,
          ModelName NVARCHAR(50) ,
          Capacity DECIMAL(18, 2) ,
          Side VARCHAR(3) ,
          STTime DECIMAL(10, 0)
        );

    DECLARE @TempProductCapacity2 TABLE
        (
          WorkcenterId VARCHAR(20) ,
          ProductId CHAR(12) ,
          ModelName NVARCHAR(50) ,
          Capacity DECIMAL(18, 2) ,
          Side VARCHAR(3) ,
          STTime DECIMAL(10, 0)
        );

	-- 对应的生产线
    INSERT  INTO @TempWorkcenterName ( WorkcenterId, WorkcenterName )
            SELECT  WorkcenterId, WorkcenterName
            FROM    dbo.Workcenter
            WHERE   WorkcenterName = @WorkcenterName;

    SELECT  @WorkcenterId = WorkcenterId
    FROM    dbo.Workcenter(NOLOCK)
    WHERE   WorkcenterName = @WorkcenterName;

    DECLARE @TempNotOutputLine TABLE
        (
          WorkcenterId VARCHAR(20) ,
          WorkcenterName VARCHAR(20)
        );
            
    INSERT  INTO @TempNotOutputLine ( WorkcenterId, WorkcenterName )
            SELECT  DISTINCT
                    a.WorkcenterId, a.WorkcenterName
            FROM    @TempWorkcenterName a
            LEFT JOIN (
                        SELECT DISTINCT
                                WorkcenterId
                        FROM    DCStoveStationScan(NOLOCK)
                        WHERE   CreateDate >= CONVERT(VARCHAR(10), DATEADD(DAY, -1, @NowDate), 120) AND CreateDate < @CurrTime
                        UNION
                        SELECT DISTINCT
                                a.WorkcenterId
                        FROM    DCBotMinScan a ( NOLOCK )
                        INNER JOIN dbo.Product b ON b.ProductId = a.ProductId
                        WHERE   a.CreateDate >= CONVERT(VARCHAR(10), DATEADD(DAY, -1, @NowDate), 120) AND a.CreateDate < @CurrTime
                      ) b ON b.WorkcenterId = a.WorkcenterId
            WHERE   b.WorkcenterId IS NULL
    OPTION  ( RECOMPILE );

	-- 删除解封的数据
    --DELETE  a
    --FROM    @TempCurrUpLine a
    --INNER JOIN (
    --             SELECT CreateDate
    --             FROM   @TempCurrUpLine
    --             GROUP BY CreateDate
    --             HAVING COUNT(CreateDate) > 10
    --           ) b ON b.CreateDate = a.CreateDate;

    SELECT  @WorkTimeGroup = WorkTimeGroup
    FROM    dbo.Workcenter
    WHERE   WorkcenterName = @WorkcenterName;

    IF ( @CurrTime >= CONVERT(VARCHAR(10), @NowDate, 120) + ' 07:30:00' ) AND ( @CurrTime <= CONVERT(VARCHAR(10), @NowDate, 120) + ' 19:30:00' )
        SET @WorkTimeGroup = 'SMTD';
    ELSE
        SET @WorkTimeGroup = 'SMTN';


    INSERT  INTO @TempActualWorkTime ( WorkTimeSetId, WorkcenterId, WorkcenterName, WorkStartTime, WorkEndTime,
                                       ActualStartTime, ActualEndTime, CurrWorkTime, ActualWorkTime )
            SELECT DISTINCT
                    b.WorkTimeSetId, a.WorkcenterId, a.WorkcenterName,
                    CONVERT(VARCHAR(10), @CurrTime, 120) + ' ' + b.WorkStartTime + ':00' AS WorkStartTime,
                    CONVERT(VARCHAR(10), @CurrTime, 120) + ' ' + b.WorkEndTime + ':00' AS WorkEndTime,
                    CONVERT(VARCHAR(10), @CurrTime, 120) + ' ' + b.WorkStartTime + ':00' AS ActualStartTime,
                    @CurrTime AS ActualEndTime, @CurrTime AS CurrWorkTime, 0 AS ActualWorkTime
            --INTO    @TempActualWorkTime
            FROM    dbo.Workcenter a ( NOLOCK )
            LEFT JOIN dbo.WorkTimeSet b ( NOLOCK ) ON b.WorkTimeGroup = @WorkTimeGroup
            WHERE   a.WorkcenterName = @WorkcenterName AND b.WorkStartTime IS NOT NULL
            ORDER BY b.WorkTimeSetId ASC;	

    IF ( @WorkTimeGroup = 'SMTN' )	-- 夜班
    BEGIN 			
			---- 前一天晚上
        IF ( @CurrTime >= CONVERT(VARCHAR(10), @CurrTime, 120) + ' 19:30:00' ) AND ( @CurrTime < CONVERT(VARCHAR(10), DATEADD(DAY,
                                                                                                        1, @CurrTime), 120) )
        BEGIN 
            UPDATE  @TempActualWorkTime
            SET     WorkStartTime = CONVERT(VARCHAR(36), DATEADD(DAY, 1, WorkStartTime), 120)
            WHERE   WorkStartTime < CONVERT(VARCHAR(10), @CurrTime, 120) + ' 07:30:01';

            UPDATE  @TempActualWorkTime
            SET     WorkEndTime = CONVERT(VARCHAR(36), DATEADD(DAY, 1, WorkEndTime), 120)
            WHERE   WorkEndTime < CONVERT(VARCHAR(10), @CurrTime, 120) + ' 07:30:01';

            UPDATE  @TempActualWorkTime
            SET     ActualStartTime = CONVERT(VARCHAR(36), DATEADD(DAY, 1, ActualStartTime), 120)
            WHERE   ActualStartTime < CONVERT(VARCHAR(10), @CurrTime, 120) + ' 07:30:01';

				---- 异常时间 
    --        UPDATE  @TempExceptionTime
    --        SET     WorkStartTime = CONVERT(VARCHAR(36), DATEADD(DAY, 1, WorkStartTime), 120)
    --        WHERE   WorkStartTime < CONVERT(VARCHAR(10), @CurrTime, 120) + ' 07:30:01';

    --        UPDATE  @TempExceptionTime
    --        SET     WorkEndTime = CONVERT(VARCHAR(36), DATEADD(DAY, 1, WorkEndTime), 120)
    --        WHERE   WorkEndTime < CONVERT(VARCHAR(10), @CurrTime, 120) + ' 07:30:01';

        END; 
			-- 第二天早上
        IF ( @CurrTime >= CONVERT(VARCHAR(10), @CurrTime, 120) + ' 00:00:00' ) AND ( @CurrTime < CONVERT(VARCHAR(10), @CurrTime, 120) + ' 07:30:01' )
        BEGIN
            UPDATE  @TempActualWorkTime
            SET     WorkStartTime = CONVERT(VARCHAR(36), DATEADD(DAY, -1, WorkStartTime), 120)
            WHERE   WorkStartTime > CONVERT(VARCHAR(10), @CurrTime, 120) + ' 07:30:01';

            UPDATE  @TempActualWorkTime
            SET     WorkEndTime = CONVERT(VARCHAR(36), DATEADD(DAY, -1, WorkEndTime), 120)
            WHERE   WorkEndTime > CONVERT(VARCHAR(10), @CurrTime, 120) + ' 07:30:01';

            UPDATE  @TempActualWorkTime
            SET     ActualStartTime = CONVERT(VARCHAR(36), DATEADD(DAY, -1, ActualStartTime), 120)
            WHERE   ActualStartTime > CONVERT(VARCHAR(10), @CurrTime, 120) + ' 07:30:01'; 

				-- 异常时间 
            --UPDATE  @TempExceptionTime
            --SET     WorkStartTime = CONVERT(VARCHAR(36), DATEADD(DAY, -1, WorkStartTime), 120)
            --WHERE   WorkStartTime > CONVERT(VARCHAR(10), @CurrTime, 120) + ' 07:30:01';

            --UPDATE  @TempExceptionTime
            --SET     WorkEndTime = CONVERT(VARCHAR(36), DATEADD(DAY, -1, WorkEndTime), 120)
            --WHERE   WorkEndTime > CONVERT(VARCHAR(10), @CurrTime, 120) + ' 07:30:01';
        END; 
    END;

	-- 今天上线的记录
	--  a.CreateDate >= CONVERT(VARCHAR(10), DATEADD(DAY, -1, @NowDate), 120) AND a.CreateDate < DATEADD(HOUR,2, @CurrTime) AND b.WorkcenterName = @WorkcenterName AND

    INSERT  INTO @TempCurrUpLine ( DCStoveStationScanId, LotId, MOId, WorkcenterId, WorkcenterName, ProductId, SideType,
                                   CreateDate, DiffTime, LastCreateDate, OutputQty, SeqDesc, IsClear )
            SELECT  MIN(a.DCStoveStationScanId), a.LotId, a.MOId, a.WorkcenterId, t.WorkcenterName, a.ProductId, a.Side,
                    MIN(a.CreateDate), 0 AS DiffTime, CAST('' AS DATETIME) AS LastCreateDate,
                    -- 5JB (Jaguar): one barcode = 5 PCS
                    CASE WHEN MAX(a.LotSN) LIKE N'5JB%' THEN 5 ELSE 1 END AS OutputQty,
                    ROW_NUMBER() OVER ( PARTITION BY a.MOId, a.WorkcenterId, a.ProductId, a.Side ORDER BY MIN(a.CreateDate) ASC ) SeqDesc,
                    ISNULL(a.IsClear, 0) AS IsClear 
    --INTO    @TempCurrUpLine
            FROM    DCStoveStationScan a WITH ( INDEX ( IX_CreateDate ) NOLOCK )
            INNER JOIN @TempActualWorkTime t ON t.WorkcenterId = a.WorkcenterId
            WHERE   a.CreateDate >= t.WorkStartTime AND a.CreateDate <= t.WorkEndTime AND ISNULL(a.DefectCode, '') = ''
            GROUP BY a.DCStoveStationScanId, a.LotId, a.MOId, a.WorkcenterId, t.WorkcenterName, a.ProductId, a.Side,
                    ISNULL(a.IsClear, 0);

	-- B面生产记录
    INSERT  INTO @TempCurrUpLine ( DCStoveStationScanId, LotId, MOId, WorkcenterId, WorkcenterName, ProductId, SideType,
                                   CreateDate, DiffTime, LastCreateDate, OutputQty, SeqDesc, IsClear )
            SELECT  a.DCBotMinScanId, a.LotId, a.MOId, a.WorkcenterId, t.WorkcenterName, a.ProductId, a.Side,
                    a.CreateDate, 0 AS DiffTime, CAST('' AS DATETIME) AS LastCreateDate, a.FrameQnty AS OutputQty,
                    ROW_NUMBER() OVER ( PARTITION BY a.MOId, a.WorkcenterId, a.ProductId, a.Side ORDER BY a.CreateDate ASC ) SeqDesc,
                    0 AS IsClear
            FROM    DCBotMinScan a WITH ( INDEX ( IX_DCBotMinScan_CreateDate ) NOLOCK )
            INNER JOIN @TempActualWorkTime t ON t.WorkcenterId = a.WorkcenterId
            INNER JOIN dbo.Product c ON c.ProductId = a.ProductId
            WHERE   a.CreateDate >= t.WorkStartTime AND a.CreateDate <= t.WorkEndTime AND ISNULL(a.DefectCode, '') = '' AND (
                                                                                                        ISNULL(a.LotSN,
                                                                                                        '') <> '' OR c.prdname LIKE '511%'
                                                                                                        );

    IF NOT EXISTS ( SELECT  1
                    FROM    @TempCurrUpLine )
    BEGIN

        INSERT  INTO [172.16.9.111].OrBitXIZC.dbo.DailyReport ( ReportDate, WorkcenterName, WorkType, WorkStartTime,
                                                                WorkEndTime, WorkTime, StdWorkTime, StdWorkTimePlus,
                                                                InputTime, PPModelTime, ChgModelType1, ChgModelCount1,
                                                                ChgModelType2, ChgModelCount2, ChgModelType3,
                                                                ChgModelCount3, ChgModelTime, ChgModelCount, ChgModelQty,
                                                                ExceptionTime0, ExceptionTime1, ExceptionTime2,
                                                                ExceptionTime3, ExceptionTime4, ExceptionTime5,
                                                                ExceptionTime6, ExceptionTime7, LossTime, LossQty,
                                                                StdPlanQty, PlanQty, OutputQty, CreateDate, DayBonus )
        VALUES  ( CONVERT(VARCHAR(10), @NowDate, 120), @WorkcenterName, @WorkTimeGroup, '', '', 0, 0, 0, 0, 0, '', 0, '',
                  0, '', 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, GETDATE(), 0 );	

        RETURN 0;
    END;

    DECLARE @MaxSeq INT= 0;
    SELECT  @MaxSeq = MAX(Seq)
    FROM    @TempCurrUpLine; 

    UPDATE  @TempCurrUpLine
    SET     SeqDesc = @MaxSeq - SeqDesc;

    -- 异常时间计算
    INSERT  INTO @TempExceptionTime ( ExceptionTimeSetId, ExceptionType, WorkcenterId, WorkcenterName, WorkStartTime,
                                      WorkEndTime, RestStartTime, RestEndTime, MOName, SOName, ExceptionStartTime,
                                      ExceptionEndTime, ExceptionTime, CreateDate )
            SELECT DISTINCT
                    c.ExceptionTimeSetId, c.ExceptionType, a.WorkcenterId, a.WorkcenterName,
                    CONVERT(VARCHAR(10), @NowDate, 120) + ' ' + b.WorkStartTime + ':00' AS WorkStartTime,
                    CONVERT(VARCHAR(10), @NowDate, 120) + ' ' + b.WorkEndTime + ':00' AS WorkEndTime,
                    CONVERT(VARCHAR(10), @NowDate, 120) + ' ' + b.RestStartTime + ':00' AS RestStartTime,
                    CONVERT(VARCHAR(10), @NowDate, 120) + ' ' + b.RestEndTime + ':00' AS RestEndTime,
                    '00' + ISNULL(c.MOName, '') AS MOName, c.SOName,
                    CONVERT(VARCHAR(10), c.ExceptionDate, 120) + ' ' + c.ExceptionStartTime + ':00' AS ExceptionStartTime,
                    CONVERT(VARCHAR(10), c.ExceptionDate, 120) + ' ' + c.ExceptionEndTime + ':00' AS ExceptionEndTime,
                    0 AS ExceptionTime, c.CreateDate
    --INTO    @TempExceptionTime
            FROM    dbo.Workcenter a ( NOLOCK )
            LEFT JOIN dbo.WorkTimeSet b ( NOLOCK ) ON b.WorkTimeGroup = @WorkTimeGroup
            LEFT JOIN dbo.ExceptionTimeSet c ON c.WorkcenterName = a.WorkcenterName
            WHERE   a.WorkcenterName = @WorkcenterName AND c.CheckFlag = 1 AND c.CreateDate >= CONVERT(VARCHAR(10), @NowDate, 120) AND c.ExceptionType IN (
                    '0', '2' ) AND c.CreateDate < @CurrTime AND b.WorkStartTime IS NOT NULL AND c.SOName IS NOT NULL
            ORDER BY a.WorkcenterName, c.SOName;	


	--计划停线的不算产出 add by 2021-06-05
    DELETE  b
    FROM    @TempExceptionTime a
    INNER JOIN @TempCurrUpLine b ON b.WorkcenterId = a.WorkcenterId
    WHERE   b.CreateDate >= a.ExceptionStartTime AND b.CreateDate < a.ExceptionEndTime AND a.ExceptionType = 0;

    UPDATE  b
    SET     b.WorkStartTime = a.WorkStartTime, b.WorkEndTime = a.WorkEndTime
    FROM    @TempActualWorkTime a
    INNER JOIN @TempExceptionTime b ON b.WorkcenterId = a.WorkcenterId;

    -- 没有加班满4小时的情况
    --DECLARE @WorkEndDate DATETIME= '' ,
    --    @ActualEndTime DATETIME= '';
    --SELECT TOP 1
    --        @WorkEndDate = CreateDate
    --FROM    @TempCurrUpLine
    --ORDER BY CreateDate DESC;

    --SELECT  @ActualEndTime = WorkEndTime
    --FROM    @TempActualWorkTime
    --WHERE   Seq = 3;

    --SELECT  @WorkEndDate = ExceptionEndTime
    --FROM    @TempExceptionTime
    --WHERE   ExceptionEndTime >= @WorkEndDate;

    --IF @CurrTime > DATEADD(HOUR, -1, @ActualEndTime)
    --    UPDATE  @TempActualWorkTime
    --    SET     WorkEndTime = DATEADD(HOUR, -DATEDIFF(HOUR, @WorkEndDate, WorkEndTime), WorkEndTime)
    --    WHERE   Seq = 3;

    UPDATE  @TempActualWorkTime
    SET     ActualWorkTime = CASE WHEN ActualStartTime < ActualEndTime AND ActualStartTime <= WorkStartTime AND ActualEndTime > WorkStartTime AND ActualEndTime < WorkEndTime
                                  THEN DATEDIFF(MILLISECOND, WorkStartTime, ActualEndTime)
                                  WHEN ActualStartTime < ActualEndTime AND ActualStartTime <= WorkStartTime AND ActualEndTime >= WorkEndTime
                                  THEN DATEDIFF(MILLISECOND, WorkStartTime, WorkEndTime)
                                  WHEN ActualStartTime < ActualEndTime AND ActualStartTime >= WorkStartTime AND ActualEndTime < WorkEndTime
                                  THEN DATEDIFF(MILLISECOND, ActualStartTime, ActualEndTime)
                                  WHEN ActualStartTime < ActualEndTime AND ActualStartTime >= WorkStartTime AND ActualStartTime < WorkEndTime AND ActualEndTime >= WorkEndTime
                                  THEN DATEDIFF(MILLISECOND, ActualStartTime, WorkEndTime)
                                  WHEN ActualStartTime < ActualEndTime AND ActualStartTime > WorkEndTime AND ActualEndTime > WorkEndTime
                                  THEN 0
                                  WHEN ActualStartTime < ActualEndTime AND ActualStartTime < WorkStartTime AND ActualEndTime < WorkStartTime
                                  THEN 0
                                  ELSE 0
                             END,
            CurrWorkTime = CASE WHEN CurrWorkTime >= WorkStartTime AND CurrWorkTime <= WorkEndTime THEN CurrWorkTime
                                WHEN CurrWorkTime > WorkEndTime THEN WorkEndTime
                                WHEN CurrWorkTime < WorkStartTime THEN CAST('' AS DATETIME)
                           END; 

    UPDATE  @TempExceptionTime
    SET     ExceptionTime = CASE WHEN ExceptionStartTime < ExceptionEndTime AND ExceptionStartTime <= WorkStartTime AND ExceptionEndTime > WorkStartTime AND ExceptionEndTime < WorkEndTime
                                 THEN DATEDIFF(MILLISECOND, WorkStartTime, ExceptionEndTime)
                                 WHEN ExceptionStartTime < ExceptionEndTime AND ExceptionStartTime <= WorkStartTime AND ExceptionEndTime >= WorkEndTime
                                 THEN DATEDIFF(MILLISECOND, WorkStartTime, WorkEndTime)
                                 WHEN ExceptionStartTime < ExceptionEndTime AND ExceptionStartTime >= WorkStartTime AND ExceptionEndTime < WorkEndTime
                                 THEN DATEDIFF(MILLISECOND, ExceptionStartTime, ExceptionEndTime)
                                 WHEN ExceptionStartTime < ExceptionEndTime AND ExceptionStartTime >= WorkStartTime AND ExceptionStartTime < WorkEndTime AND ExceptionEndTime >= WorkEndTime
                                 THEN DATEDIFF(MILLISECOND, ExceptionStartTime, WorkEndTime)
                                 WHEN ExceptionStartTime < ExceptionEndTime AND ExceptionStartTime > WorkEndTime AND ExceptionEndTime > WorkEndTime
                                 THEN 0
                                 WHEN ExceptionStartTime < ExceptionEndTime AND ExceptionStartTime < WorkStartTime AND ExceptionEndTime < WorkStartTime
                                 THEN 0
                                 ELSE 0
                            END;

--    INSERT  INTO @TempSOChangeModel ( WorkcenterId, WorkcenterName, MOId, ProductId, ChangeModelTime, LastCreateDate,
--                                      OutputQty )
--            SELECT  a.WorkcenterId, a.WorkcenterName, a.MOId, a.ProductId, 30 * 60 AS ChangeModelTime,
--                    MIN(a.CreateDate) AS LastCreateDate, SUM(a.OutputQty) OutputQty
----INTO    @TempSOChangeModel
--            FROM    @TempActualWorkTime b
--            LEFT JOIN @TempCurrUpLine a ON a.CreateDate >= b.WorkStartTime AND a.CreateDate <= b.WorkEndTime
--            WHERE   a.DCStoveStationScanId IS NOT NULL
--            GROUP BY a.WorkcenterId, a.WorkcenterName, a.MOId, a.ProductId --HAVING  COUNT(a.LotId) >= 50		---- 首单转单  
--            ORDER BY MIN(a.CreateDate) ASC;

/*
		1.同机型同品号A转B面，扣除一次，如果B再转A，还需扣除一次
		2.批量小于50的也需要扣除一次
		3.X系列机器（27-30线）由于是双轨相当于同时转两条线，转线时间规定是扣除45分钟
			
	*/

    INSERT  INTO @TempSOChangeModelDetail ( WorkcenterId, WorkcenterName, MOId, SideType, ProductId, ProductName,
                                            ChangeModelTime, LastCreateDate, OutputQty, SeqGroup )
            SELECT  a.WorkcenterId, a.WorkcenterName, a.MOId, a.SideType, a.ProductId, c.prdname AS ProductName,
                    0 AS ChangeModelTime, a.CreateDate AS LastCreateDate, a.OutputQty OutputQty,
                    a.Seq + a.SeqDesc AS SeqGroup
            FROM    @TempActualWorkTime b
            LEFT JOIN @TempCurrUpLine a ON a.CreateDate >= b.WorkStartTime AND a.CreateDate <= b.WorkEndTime
            LEFT JOIN dbo.Product c ( NOLOCK ) ON c.ProductId = a.ProductId
            WHERE   a.IsClear = 0 AND a.DCStoveStationScanId IS NOT NULL;

    INSERT  INTO @TempSOChangeModelTotal ( WorkcenterId, WorkcenterName, MOId, SideType, ProductName, SeqGroup,
                                           ChangeModelTime, LastCreateDate, OutputQty )
            SELECT  a.WorkcenterId, a.WorkcenterName, a.MOId, a.SideType, a.ProductName, SeqGroup,
                    60 * 60 AS ChangeModelTime, MIN(a.LastCreateDate) AS LastCreateDate, SUM(a.OutputQty) OutputQty
            FROM    @TempSOChangeModelDetail a
            GROUP BY a.WorkcenterId, a.WorkcenterName, a.MOId, a.SideType, a.ProductName, SeqGroup --HAVING  COUNT(a.LotId) >= 50		---- 首单转单  
            ORDER BY MIN(a.LastCreateDate) ASC;

    UPDATE  @TempSOChangeModelTotal
    SET     ChangeModelTime = 60 * 60
    WHERE   WorkcenterName IN ( 'S27', 'S28', 'S29', 'S30' ) AND ChangeModelTime > 0;

    INSERT  INTO @TempSOChangeModel ( WorkcenterId, WorkcenterName, MOId, SideType, ModelName, ProductName,
                                      ChangeModelType, ChangeModelTime, LastCreateDate, OutputQty, AllLossTime,
                                      RealLossTime, SeqGroup )
            SELECT  a.WorkcenterId, a.WorkcenterName, a.MOId, a.SideType,
                    LEFT(a.ProductName, LEN(a.ProductName) - 3) AS ModelName, a.ProductName, 0 AS ChangeModelType,
                    SUM(ChangeModelTime) AS ChangeModelTime, MIN(a.LastCreateDate) AS LastCreateDate,
                    SUM(a.OutputQty) OutputQty, 0, 0, a.SeqGroup
            FROM    @TempSOChangeModelTotal a
            GROUP BY a.WorkcenterId, a.WorkcenterName, a.MOId, a.SideType, a.ProductName, SeqGroup
            ORDER BY MIN(a.LastCreateDate) ASC;

    UPDATE  a
    SET     a.MOName = RIGHT(b.MOName, 10)
    FROM    @TempSOChangeModel a
    INNER JOIN dbo.MO b ON b.MOId = a.MOId;

    DECLARE @WorkStartTime1 DATETIME= '' ,
        @CurrWorkTime1 DATETIME= '' ,
        @SideType VARCHAR(20)= '' ,
        @BSideEndTime DATETIME= '';

    SELECT TOP 1
            @SideType = ISNULL(SideType, ''), @BSideEndTime = CreateDate
    FROM    @TempCurrUpLine
    ORDER BY CreateDate DESC;

	-- 插入头尾上班的数量	B面生产的， 以最后产出时间为截止时间
    --SELECT  @WorkStartTime1 = WorkStartTime, @CurrWorkTime1 = CASE WHEN @SideType = 'B' THEN @BSideEndTime
    --                                                               ELSE CurrWorkTime
    --                                                          END
    --FROM    @TempActualWorkTime
    --WHERE   Seq = 1;

	-- 报表按实际时间计算， 不以最后投入时间计划
    SELECT  @WorkStartTime1 = WorkStartTime, @CurrWorkTime1 = CurrWorkTime
    FROM    @TempActualWorkTime
    WHERE   Seq = 1;

	-- 删除开始班次前的转拉
    DELETE  FROM @TempSOChangeModel
    WHERE   LastCreateDate < @WorkStartTime1;

	-- 删除不是当前班次的异常
    DELETE  FROM @TempExceptionTime
    WHERE   CreateDate < @WorkStartTime1;

    DELETE  FROM @TempExceptionTime
    WHERE   CreateDate > @CurrWorkTime1;

    --DELETE  FROM @TempSOChangeModel
    --WHERE   Seq > 1 AND OutputQty < 50;

	-- 同一个品号， 只留一条记录。
    DELETE  a
    FROM    @TempSOChangeModel a
    LEFT JOIN (
                SELECT  MIN(Seq) Seq, ProductName, WorkcenterId, SideType
                FROM    @TempSOChangeModel a
                WHERE   OutputQty = (
                                      SELECT    MAX(b.OutputQty)
                                      FROM      @TempSOChangeModel b
                                      WHERE     b.ProductName = a.ProductName AND b.WorkcenterId = a.WorkcenterId AND b.SideType = a.SideType
                                    )
                GROUP BY ProductName, WorkcenterId, SideType
              ) b ON b.Seq = a.Seq AND b.ProductName = a.ProductName AND b.WorkcenterId = a.WorkcenterId AND b.SideType = a.SideType
    WHERE   a.MOName NOT LIKE '105%' AND b.Seq IS NULL;

    UPDATE  a
    SET     a.ProductId = b.ProductId
    FROM    @TempSOChangeModel a
    INNER JOIN @TempSOChangeModelDetail b ON b.ProductName = a.ProductName;

    UPDATE  a
    SET     a.ProductId = b.ProductId
    FROM    @TempSOChangeModelTotal a
    INNER JOIN @TempSOChangeModelDetail b ON b.ProductName = a.ProductName;

    DECLARE @LProuductName VARCHAR(50)= '' ,
        @LModelName VARCHAR(50)= '' ,
        @ModelFlag INT= 0 ,
        @LSideType VARCHAR(20)= '';

    UPDATE  @TempSOChangeModel
			-- 同机型同品号之间 转线不需要转线时间， 同机型不同品号扣15分钟转线时间 不同机型不同品号扣30分钟
    SET     @ModelFlag = CASE WHEN @LModelName <> '' AND @LModelName = ModelName AND @LProuductName = ProductName AND @LSideType = SideType
                              THEN 0
                              WHEN @LModelName <> '' AND @LModelName = ModelName AND @LSideType = SideType AND @LProuductName <> ProductName
                              THEN 1 -- 同机型同AB面不同品号
                              WHEN @LModelName <> '' AND @LModelName = ModelName AND @LSideType <> SideType AND @LProuductName = ProductName
                              THEN 2 -- 同机型同品号不同AB面
                              WHEN @LModelName <> '' AND @LModelName <> ModelName AND @LProuductName <> ProductName
                              THEN 2 -- 不同机型不同品号
                              WHEN @LModelName = '' AND @LProuductName = '' THEN 0
                              ELSE 0
                         END, @LProuductName = ProductName, @LModelName = ModelName, @LSideType = SideType,
            ChangeModelType = @ModelFlag;

    DECLARE @FirstOutTime DATETIME = '';
    DECLARE @FirstSideType VARCHAR(20) = '';
    DECLARE @FirstOutProductId VARCHAR(20)= ''; 
	
    DECLARE @LastOutTime DATETIME= '';	
    DECLARE @LastSideType VARCHAR(20) = '';
    DECLARE @LastOutProductId VARCHAR(50)= '';

    DECLARE @NFirstOutTime DATETIME = '';
    DECLARE @NFirstSideType VARCHAR(20)  = '';
    DECLARE @NFirstOutProductId VARCHAR(50)= ''; 
	
    DECLARE @PLastOutTime DATETIME= '';	
    DECLARE @PLastSideType VARCHAR(20) = '';
    DECLARE @PLastOutProductId VARCHAR(50)= '';

    DECLARE @FirstChgTime INT= 0;
    DECLARE @LastChgTime INT= 0;

    SELECT TOP 1
            @FirstOutTime = ISNULL(LastCreateDate, ''), @FirstSideType = SideType, @FirstOutProductId = ProductId
    FROM    @TempSOChangeModelDetail
    ORDER BY LastCreateDate ASC;

    SELECT TOP 1
            @LastOutTime = ISNULL(LastCreateDate, ''), @LastSideType = SideType, @LastOutProductId = ProductId
    FROM    @TempSOChangeModelDetail
    ORDER BY LastCreateDate DESC;
	
    SELECT TOP 1
            @PLastOutTime = CreateDate, @PLastSideType = SideType, @PLastOutProductId = ProductId
    FROM    @TempCurrUpLine
    WHERE   CreateDate < @FirstOutTime
    ORDER BY CreateDate DESC;

    SELECT TOP 1
            @NFirstOutTime = CreateDate, @NFirstSideType = SideType, @NFirstOutProductId = ProductId
    FROM    @TempCurrUpLine
    WHERE   CreateDate > @LastOutTime
    ORDER BY CreateDate ASC;
	

	-- 如果本班次 第一个产出的品名和上一个班次最后一个产出的品名 不同， 则扣转线时间15分钟。 
    IF ISNULL(@PLastOutProductId, '') <> '' AND ISNULL(@PLastOutProductId, '') <> ISNULL(@FirstOutProductId, '') AND ISNULL(@PLastSideType,
                                                                                                        '') <> '' AND ISNULL(@PLastSideType,
                                                                                                        '') <> ISNULL(@FirstSideType,
                                                                                                        '')
    BEGIN 
        SET @FirstChgTime = 60 * 60; 
    END; 
    ELSE
    BEGIN 
        SET @FirstChgTime = 0; 
    END; 

	-- 如果本班次 最后产出的品名和下一个班次最先产出的品名 不同， 则扣转线时间15分钟。 
    IF ISNULL(@NFirstOutProductId, '') <> '' AND ISNULL(@NFirstOutProductId, '') <> ISNULL(@LastOutProductId, '') AND ISNULL(@NFirstSideType,
                                                                                                        '') <> '' AND ISNULL(@NFirstSideType,
                                                                                                        '') <> ISNULL(@LastSideType,
                                                                                                        '')
    BEGIN 
        SET @LastChgTime = 60 * 60; 
    END; 
    ELSE
    BEGIN 
        SET @LastChgTime = 0; 
    END; 


	-- 第一个生产的， 不算转拉时间, 如果交接班有转线， 则需要计算 
    UPDATE  @TempSOChangeModel
    SET     ChangeModelTime = @FirstChgTime
    WHERE   Seq = (
                    SELECT  MIN(Seq)
                    FROM    @TempSOChangeModel
                  );
	
	-- 最后一个生产的， 如果交接班有转线， 则需要扣15分钟
    UPDATE  @TempSOChangeModel
    SET     ChangeModelTime = ChangeModelTime + @LastChgTime
    WHERE   Seq = (
                    SELECT  MAX(Seq)
                    FROM    @TempSOChangeModel
                  );

	-- 2019.09.06 增加试产时间
    UPDATE  a
    SET     a.MOName = RIGHT(b.MOName, 10), a.ProductName = p.prdname, a.FEVOR = ISNULL(b.FEVOR, '')
    FROM    @TempSOChangeModel a
    INNER JOIN dbo.MO b ( NOLOCK ) ON b.MOId = a.MOId
    INNER JOIN dbo.Product p ( NOLOCK ) ON p.ProductId = a.ProductId;
	/*
		2019.09.06 增加试产时间 以105开头的试产物料组， 为515、514开头的给4H试产时间，
		物料组为515、514之外的给2H试产时间，每个工单号当天试产，只给一次试产工时。	
	*/
    DECLARE @TempPPMoName TABLE
        (
          Seq INT DEFAULT 0 ,
          MOId VARCHAR(20) ,
          SideType VARCHAR(20) ,
          MOName VARCHAR(30) ,
          IsCancel INT DEFAULT 0
        );

    INSERT  INTO @TempPPMoName ( Seq, MOId, SideType, MOName )
            SELECT  MIN(Seq), b.MOId, b.SideType, b.MOName
            FROM    @TempSOChangeModel b
            WHERE   LEFT(b.MOName, 3) = '105' AND LEFT(b.ProductName, 3) IN ( '515', '514' )
            GROUP BY b.MOId, b.MOName, b.SideType;

    UPDATE  a
    SET     ChangeModelTime = 4 * 60 * 60, PPModelFlag = 1
    FROM    @TempSOChangeModel a
    INNER JOIN @TempPPMoName b ON b.MOId = a.MOId AND b.Seq = a.Seq AND b.SideType = a.SideType;

    UPDATE  a
    SET     ChangeModelTime = 0
    FROM    @TempSOChangeModel a
    INNER JOIN @TempPPMoName b ON b.MOId = a.MOId AND b.Seq <> a.Seq AND b.SideType = a.SideType;

    UPDATE  @TempPPMoName
    SET     IsCancel = 1;

    INSERT  INTO @TempPPMoName ( Seq, MOId, SideType, MOName )
            SELECT  MIN(Seq), b.MOId, b.SideType, b.MOName
            FROM    @TempSOChangeModel b
            WHERE   LEFT(b.MOName, 3) = '105' AND LEFT(b.ProductName, 3) NOT  IN ( '515', '514' )
            GROUP BY b.MOId, b.MOName, b.SideType;

    UPDATE  a
    SET     ChangeModelTime = 2 * 60 * 60, PPModelFlag = 1
    FROM    @TempSOChangeModel a
    INNER JOIN @TempPPMoName b ON b.MOId = a.MOId AND b.Seq = a.Seq AND b.SideType = a.SideType
    WHERE   b.IsCancel = 0; 

    UPDATE  a
    SET     ChangeModelTime = 0
    FROM    @TempSOChangeModel a
    INNER JOIN @TempPPMoName b ON b.MOId = a.MOId AND b.Seq <> a.Seq AND b.SideType = a.SideType
    WHERE   b.IsCancel = 0; 

	-- 生产管理员为304的物料组为511的小板给15分钟转线时间
    UPDATE  @TempSOChangeModel
    SET     ChangeModelTime = 60 * 60
    WHERE   FEVOR = '304' AND ChangeModelTime > 0 AND LEFT(ProductName, 3) = '511';

	-- 试产的同一个品号， 只留一条记录。
    DELETE  a
    FROM    @TempSOChangeModel a
    INNER JOIN @TempPPMoName t ON t.MOId = a.MOId
    LEFT JOIN (
                SELECT  a.WorkcenterId, a.ProductId, a.ProductName, MIN(a.Seq) AS Seq
                FROM    @TempSOChangeModel a
                INNER JOIN @TempPPMoName t ON t.MOId = a.MOId
                WHERE   OutputQty = (
                                      SELECT    MAX(b.OutputQty)
                                      FROM      @TempSOChangeModel b
                                      WHERE     b.ProductId = a.ProductId AND b.WorkcenterName = a.WorkcenterName
                                    )
                GROUP BY a.WorkcenterId, a.ProductId, a.ProductName
              ) b ON b.Seq = a.Seq AND b.ProductId = a.ProductId AND b.WorkcenterId = a.WorkcenterId
    WHERE   a.MOName NOT LIKE '105%' AND b.Seq IS NULL;

    DECLARE @TempManualAdd TABLE
        (
          Seq INT ,
          CreateDate DATETIME ,
          WorkcenterId VARCHAR(20) ,
          WorkcenterName VARCHAR(20) ,
          ProductId VARCHAR(20) ,
          MOId VARCHAR(30) ,
          MOName VARCHAR(30) ,
          Rhythm NUMERIC(18, 2) DEFAULT 0 ,
          LastCreateDate DATETIME
        );

	-- 插入异常生产时间
    INSERT  INTO @TempManualAdd ( Seq, CreateDate, WorkcenterId, WorkcenterName, ProductId, MOId, MOName, LastCreateDate )
            SELECT DISTINCT
                    0 AS Seq, DATEADD(SECOND, 1, ExceptionStartTime) AS ExceptionStartTime, b.WorkcenterId,
                    b.WorkcenterName, c.ProductId, c.MOId, a.MOName,
                    DATEADD(SECOND, 1, ExceptionStartTime) AS LastCreateDate
            FROM    @TempExceptionTime a
            LEFT JOIN dbo.Workcenter b ON b.WorkcenterName = a.WorkcenterName
            LEFT JOIN dbo.MO c ( NOLOCK ) ON c.MOName = a.MOName
            UNION ALL
            SELECT DISTINCT
                    0 AS Seq, DATEADD(SECOND, -1, ExceptionEndTime) AS ExceptionEndTime, b.WorkcenterId,
                    b.WorkcenterName, c.ProductId, c.MOId, a.MOName,
                    DATEADD(SECOND, -1, ExceptionEndTime) AS LastCreateDate
            FROM    @TempExceptionTime a
            LEFT JOIN dbo.Workcenter b ON b.WorkcenterName = a.WorkcenterName
            LEFT JOIN dbo.MO c ( NOLOCK ) ON c.MOName = a.MOName;

    DECLARE @Seq2 INT= 0;

 	-- 根据订单号得到产能
    UPDATE  a
    SET     @Seq2 = @Seq2 + 1, a.Seq = @Seq2
    FROM    @TempManualAdd a;

    INSERT  INTO @TempCurrUpLine ( DCStoveStationScanId, MOId, WorkcenterId, WorkcenterName, ProductId, CreateDate,
                                   DiffTime, LastCreateDate )
            SELECT DISTINCT
                    'ManualAdd_E' + CAST(a.Seq AS VARCHAR(30)), a.MOId, a.WorkcenterId, a.WorkcenterName, a.ProductId,
                    a.CreateDate, 0, a.LastCreateDate
            FROM    @TempManualAdd a;      

    DELETE  FROM @TempManualAdd;

	-- 插入上班时间
    INSERT  INTO @TempCurrUpLine ( DCStoveStationScanId, MOId, WorkcenterId, WorkcenterName, ProductId, SideType,
                                   CreateDate, DiffTime, LastCreateDate )
            SELECT TOP 1
                    'ManualAdd_' + DCStoveStationScanId, MOId, WorkcenterId, WorkcenterName, ProductId, SideType,
                    @WorkStartTime1 AS CreateDate, DiffTime, CreateDate AS LastCreateDate
            FROM    @TempCurrUpLine
            WHERE   CreateDate > @WorkStartTime1 AND @WorkStartTime1 <> ''
            ORDER BY LastCreateDate ASC;

    INSERT  INTO @TempCurrUpLine ( DCStoveStationScanId, MOId, WorkcenterId, WorkcenterName, ProductId, SideType,
                                   CreateDate, DiffTime, LastCreateDate )
            SELECT TOP 1
                    'ManualAdd_' + DCStoveStationScanId, MOId, WorkcenterId, WorkcenterName, ProductId, SideType,
                    @CurrWorkTime1 AS CreateDate, DiffTime, CreateDate AS LastCreateDate
            FROM    @TempCurrUpLine
            WHERE   CreateDate > @WorkStartTime1 AND CreateDate < @CurrWorkTime1 AND @CurrWorkTime1 <> ''
            ORDER BY LastCreateDate DESC;


    INSERT  INTO @TempActualUpline ( DCStoveStationScanId, LotId, MOId, WorkcenterId, WorkcenterName, ProductId,
                                     SideType, CreateDate, DiffTime, LastCreateDate, OutputQty )
            SELECT  a.DCStoveStationScanId, a.LotId, a.MOId, a.WorkcenterId, a.WorkcenterName, a.ProductId,
                    ISNULL(a.SideType, ''), a.CreateDate, a.DiffTime, a.LastCreateDate, a.OutputQty
			--INTO    @TempActualUpline
            FROM    @TempActualWorkTime b
            LEFT JOIN @TempCurrUpLine a ON a.CreateDate >= b.WorkStartTime AND a.CreateDate <= b.WorkEndTime
            WHERE   a.DCStoveStationScanId IS NOT NULL
            ORDER BY a.CreateDate ASC;

	-- 删除维修的机器，    
	--DELETE  a
 --   FROM    @TempActualUpline a
 --   INNER JOIN WorkflowDefect b(NOLOCK) ON b.LotId = a.LotId;

    DELETE  FROM @TempActualUpline
    WHERE   CreateDate > @CurrTime;

    DECLARE @LastDateTime DATETIME= '' ,
        @LastDCStoveStationScanId VARCHAR(50)= '' ,
        @CurrCreateDate DATETIME ,
        @Flag INT= 0;
	--- 生产时间累计计算
    UPDATE  @TempActualUpline
    SET     @Flag = CASE WHEN @LastDCStoveStationScanId <> DCStoveStationScanId THEN 1
                         ELSE 0
                    END, @LastDCStoveStationScanId = DCStoveStationScanId,
            @CurrCreateDate = CASE WHEN @Flag = 1 THEN @LastDateTime
                                   ELSE ''
                              END, @LastDateTime = CreateDate, LastCreateDate = CASE WHEN @Flag = 1 THEN @CurrCreateDate
                                                                                     ELSE ''
                                                                                END; 

    UPDATE  @TempActualUpline
    SET     LastCreateDate = CreateDate
    WHERE   LastCreateDate = '';

    UPDATE  @TempActualUpline
    SET     DiffTime = DATEDIFF(MILLISECOND, LastCreateDate, CreateDate);


    DECLARE @TempPureWorkTime TABLE
        (
          MOId VARCHAR(20) ,
          WorkcenterName VARCHAR(20) ,
          SideType VARCHAR(20) ,
          NormalTime INT ,
          LossWorkTime INT
        );

    UPDATE  a
    SET     a.SideType = b.SideType
    FROM    @TempActualUpline a
    INNER JOIN (
                 SELECT DISTINCT
                        a.MOId, a.ProductId, a.SideType
                 FROM   @TempActualUpline a
                 WHERE  a.SideType IS NOT NULL
               ) b ON b.MOId = a.MOId AND b.ProductId = a.ProductId
    WHERE   a.SideType IS NULL;

    DECLARE @TempSideType TABLE
        (
          MOId VARCHAR(20) ,
          SideType VARCHAR(20) ,
          OutputQty INT
        );

	-- 个别生产的A,B面， 统一算成一面
    INSERT  INTO @TempSideType ( MOId, SideType, OutputQty )
            SELECT  MOId, SideType, COUNT(*) OutputQty
            FROM    @TempActualUpline
            GROUP BY MOId, SideType;	
	
    UPDATE  a
    SET     a.SideType = b.SideType
    FROM    @TempSideType a
    INNER JOIN (
                 SELECT MOId, SideType
                 FROM   @TempSideType
                 WHERE  OutputQty > 30
               ) b ON b.MOId = a.MOId AND b.SideType <> a.SideType
    WHERE   a.OutputQty <= 30 AND a.SideType = '';


    UPDATE  a
    SET     a.SideType = b.SideType
    FROM    @TempActualUpline a
    INNER JOIN (
                 SELECT DISTINCT
                        MOId, SideType
                 FROM   @TempSideType
               ) b ON b.MOId = a.MOId AND b.SideType <> a.SideType
    WHERE   a.SideType = '';


    UPDATE  @TempActualUpline
    SET     SideType = (
                         SELECT SideType
                         FROM   @TempSideType a
                         WHERE  a.OutputQty = (
                                                SELECT  MAX(OutputQty)
                                                FROM    @TempSideType
                                              )
                       )
    WHERE   SideType = '';

	-- 总的工作时间
    INSERT  INTO @TempPureWorkTime ( MOId, WorkcenterName, SideType, NormalTime, LossWorkTime )
            SELECT  MOId, WorkcenterName, SideType, SUM(DiffTime) NormalTime, 0 AS LossWorkTime
    --INTO    @TempPureWorkTime
            FROM    @TempActualUpline
            WHERE   DiffTime > 0
            GROUP BY MOId, SideType, WorkcenterName;

	-- 主数据
    INSERT  INTO @TempMasterInfo ( WorkcenterId, WorkcenterName, MOId, MOName, ProductId, ProductName, SideType,
                                   MachinePoint, Rhythm, Capacity, WorkTime, PPModelTime, LossWorkTime, PureWorkTime,
                                   FirstCreateDate )
            SELECT  a.WorkcenterId, b.WorkcenterName, a.MOId, c.MOName AS MOName, a.ProductId, p.ProductName, a.SideType,
                    ISNULL(SMTMachinePoint, 0) AS SMTMachinePoint, 0 Rhythm, 0 Capacity, 0 AS WorkTime, 0 AS PPModelTime,
                    0 AS LossWorkTime, 0 AS PureWorkTime, MIN(a.CreateDate) AS FirstCreateDate
            FROM    @TempActualUpline a
            LEFT JOIN dbo.Workcenter b ( NOLOCK ) ON b.WorkcenterId = a.WorkcenterId
            LEFT JOIN dbo.MO c ( NOLOCK ) ON c.MOId = a.MOId
            LEFT JOIN dbo.ProductRoot p ( NOLOCK ) ON p.DefaultProductId = a.ProductId
            GROUP BY a.WorkcenterId, b.WorkcenterName, a.MOId, c.MOName, a.ProductId, p.ProductName, a.SideType,
                    ISNULL(SMTMachinePoint, 0)
            ORDER BY FirstCreateDate ASC;

		
	-- 按点数计算产能
    --INSERT  INTO @TempProductCapacity ( MOId, MOName, WorkcenterId, WorkcenterName, ProductId, MachinePoint, SideType,
    --                                    Side, BSidePoint, BOMReqQty, ASidePoint, WorkedPoint )
    --        SELECT  m.MOId, m.MOName, a.WorkcenterId, a.WorkcenterName, m.ProductId, a.MachinePoint,
    --                ISNULL(p.SideCount, '') AS SideType, a.SideType, ISNULL(p.BSidePoint, 0) AS BSidePoint,
    --                CEILING(SUM(md.BOMQtyRequired)) BOMReqQty,
    --                CEILING(SUM(md.BOMQtyRequired)) - ISNULL(p.BSidePoint, 0) AS ASidePoint,
    --                CASE WHEN ISNULL(p.SideCount, '') = 'D'
    --                     THEN ( CASE WHEN a.SideType = 'A'
    --                                 THEN CEILING(SUM(md.BOMQtyRequired)) - ISNULL(p.BSidePoint, 0)
    --                                 WHEN a.SideType = 'B' THEN ISNULL(p.BSidePoint, 0)
    --                            END )
    --                     ELSE CEILING(SUM(md.BOMQtyRequired))
    --                END AS WorkedPoint
    ----INTO    #TempProductCapacity
    --        FROM    @TempMasterInfo a
    --        LEFT JOIN dbo.MO m ( NOLOCK ) ON m.MOId = a.MOId
    --        LEFT JOIN dbo.MOItem md ( NOLOCK ) ON md.MOId = m.MOId
    --        LEFT JOIN dbo.Product p ( NOLOCK ) ON p.ProductId = m.ProductId
    --        WHERE   md.ItemQtyRequired > 0 AND md.BOMQtyRequired >= 1 AND ISNULL(md.DeleteFlag, '') = ''
    --        GROUP BY m.MOId, m.MOName, m.ProductId, a.WorkcenterId, a.WorkcenterName, a.MachinePoint, a.SideType,
    --                ISNULL(p.SideCount, ''), ISNULL(p.BSidePoint, 0);

    --INSERT  INTO @TempProductCapacity ( WorkcenterId, ProductId, ModelName, Capacity, Side, STTime )
    --        SELECT  d.WorkcenterId, c.ProductId, PCBModel AS ModelName, MAX(StandardCapacity) AS Capacity, c.Side,
    --                3600 / MAX(StandardCapacity) AS STTime
    --        FROM    SMTCapacity c ( NOLOCK ) -- INNER JOIN @TempMasterInfo m ON m.ProductId = c.ProductId
    --        INNER JOIN Workcenter_Machine d ( NOLOCK ) ON d.MachineModel = LEFT(c.WorkCenterModel,
    --                                                                            CHARINDEX('+', c.WorkCenterModel) - 1) OR d.MachineModel = RIGHT(c.WorkCenterModel,
    --                                                                                                    CHARINDEX('+',
    --                                                                                                    c.WorkCenterModel) - 1)
    --        INNER JOIN @TempWorkcenterName b ON d.WorkcenterId = b.WorkcenterId
    --        WHERE   ISNULL(StandardCapacity, 0) > 0 AND c.WorkCenterModel <> 'CM602+BM221+BM221'
    --        GROUP BY d.WorkcenterId, c.ProductId, PCBModel, c.Side; 

    INSERT  INTO @TempProductCapacity ( WorkcenterId, ProductId, ModelName, Capacity, Side, STTime )
            SELECT  d.WorkcenterId, c.ProductId, PCBModel AS ModelName, MAX(StandardCapacity) AS Capacity, c.Side,
                    3600 / MAX(StandardCapacity) AS STTime
            FROM    SMTCapacity c ( NOLOCK ) -- INNER JOIN @TempMasterInfo m ON m.ProductId = c.ProductId
            INNER JOIN Workcenter_Machine d ( NOLOCK ) ON d.MachineModel = LEFT(c.WorkCenterModel,
                                                                                CHARINDEX('+', c.WorkCenterModel) - 1) OR d.MachineModel = RIGHT(c.WorkCenterModel,
                                                                                                        CHARINDEX('+',
                                                                                                        c.WorkCenterModel) - 1)
            INNER JOIN @TempWorkcenterName b ON d.WorkcenterId = b.WorkcenterId
            WHERE   CHARINDEX('+', c.WorkCenterModel) > 1 AND ISNULL(StandardCapacity, 0) > 0 AND c.WorkCenterModel NOT IN (
                    SELECT  UserCodeName
                    FROM    dbo.UserCode
                    WHERE   ParentUserCodeId IN ( 'URC1000002FM', 'URC1000002FT' ) AND UserCodeName <> '' )
            GROUP BY d.WorkcenterId, c.ProductId, PCBModel, c.Side;

	-- Add NPM 机型 by Wang AL 2020.04.13

    INSERT  INTO @TempProductCapacity ( WorkcenterId, ProductId, ModelName, Capacity, Side, STTime )
            SELECT  d.WorkcenterId, c.ProductId, PCBModel AS ModelName, MAX(StandardCapacity) AS Capacity, c.Side,
                    3600 / MAX(StandardCapacity) AS STTime
            FROM    SMTCapacity c ( NOLOCK ) -- INNER JOIN @TempMasterInfo m ON m.ProductId = c.ProductId
            INNER JOIN Workcenter_Machine d ( NOLOCK ) ON d.MachineModel = c.WorkCenterModel
            INNER JOIN @TempWorkcenterName b ON d.WorkcenterId = b.WorkcenterId
            WHERE   ISNULL(StandardCapacity, 0) > 0 AND c.WorkCenterModel IN (
                    SELECT  UserCodeName
                    FROM    dbo.UserCode
                    WHERE   ParentUserCodeId IN ( 'URC1000002FM', 'URC1000002FT' ) AND UserCodeName <> '' )
            GROUP BY d.WorkcenterId, c.ProductId, PCBModel, c.Side;


     
    DECLARE @MachineModel VARCHAR(100)= '';
        --SELECT  @MachineModel = @MachineModel + CASE WHEN CHARINDEX('/', a.MachineModel) > 0
        --                                             THEN LEFT(a.MachineModel, CHARINDEX('/', a.MachineModel) - 1)
        --                                             ELSE a.MachineModel
        --                                        END + '+'
        --FROM    dbo.Workcenter_Machine a ( NOLOCK )
        --INNER JOIN @TempWorkcenterName b ON b.WorkcenterId = a.WorkcenterId;
        --SELECT  @MachineModel = LEFT(@MachineModel, LEN(@MachineModel) - 1);

    IF @WorkcenterName IN ( 'S12', 'S14' )
        SET @MachineModel = 'CM602+BM221';
        --SET @MachineModel = 'CM602+BM221+BM221';

    INSERT  INTO @TempProductCapacity2 ( WorkcenterId, ProductId, ModelName, Capacity, Side, STTime )
            SELECT  @WorkcenterId AS WorkcenterId, c.ProductId, c.PCBModel AS ModelName,
                    MAX(c.StandardCapacity) AS Capacity, c.Side, 3600 / MAX(c.StandardCapacity) AS STTime
            FROM    SMTCapacity c ( NOLOCK ) -- INNER JOIN @TempMasterInfo m ON m.ProductId = c.ProductId
            WHERE   WorkCenterModel = @MachineModel AND ISNULL(StandardCapacity, 0) > 0
            GROUP BY c.ProductId, PCBModel, c.Side;  

	-- 如果有大线的产能， 就把小线产能更新为大线。
    UPDATE  a
    SET     a.Capacity = b.Capacity
    FROM    @TempProductCapacity a
    INNER JOIN @TempProductCapacity2 b ON b.ProductId = a.ProductId AND b.WorkcenterId = a.WorkcenterId AND b.Side = a.Side
    WHERE   a.Capacity <> b.Capacity;	

    INSERT  INTO @TempProductCapacity ( WorkcenterId, ProductId, ModelName, Capacity, Side, STTime )
            SELECT  a.WorkcenterId, a.ProductId, a.ModelName, a.Capacity, a.Side, a.STTime
            FROM    @TempProductCapacity2 a
            LEFT JOIN @TempProductCapacity b ON b.ProductId = a.ProductId AND b.WorkcenterId = a.WorkcenterId AND b.Side = a.Side
            WHERE   b.ProductId IS  NULL; 

    DECLARE @TempPathWay TABLE
        (
          [MOId] VARCHAR(20) ,
          [WorkcenterId] VARCHAR(20) ,
          [PathWay] VARCHAR(20) ,	-- 两个轨道都在产出， 则生产的是A面， 一个轨道在产出， 生产的是A,B两面
          [OutputQty] INT ,
          [SideType] INT DEFAULT 0 -- 0是A、B面都在生产， 1是只有A面在生产
        );

		
    SELECT  @WorkStartTime = MIN(WorkStartTime), @WorkEndTime = MAX(WorkEndTime)
    FROM    @TempActualWorkTime;
		

    INSERT  INTO @TempPathWay ( MOId, WorkcenterId, PathWay, OutputQty )
            SELECT  a.MOId, a.WorkcenterId, ISNULL(c.PathWay, 1) AS PathWay, COUNT(a.LotSN) LotSNCnt
            FROM    DCStoveStationScan a ( NOLOCK )
            LEFT JOIN dbo.Workcenter b ( NOLOCK ) ON b.WorkcenterId = a.WorkcenterId
            LEFT JOIN dbo.AOIUploadData c ( NOLOCK ) ON c.PCB_SN = a.LotSN
            WHERE   a.CreateDate >= @WorkStartTime AND a.CreateDate < @WorkEndTime AND b.WorkcenterName = @WorkcenterName
            GROUP BY a.MOId, a.WorkcenterId, ISNULL(c.PathWay, 1)
    OPTION  ( RECOMPILE );

    UPDATE  a
    SET     a.SideType = 1
    FROM    @TempPathWay a
    INNER JOIN (
                 SELECT MOId
                 FROM   @TempPathWay
                 WHERE  OutputQty >= 50
                 GROUP BY MOId
                 HAVING COUNT(PathWay) > 1
               ) b ON b.MOId = a.MOId;

  --  IF @WorkcenterName IN ( 'S27', 'S28', 'S29', 'S30' )
  --  BEGIN
		---- 生产A,B面的时候， 算上A,B面的共同点数。
  --      UPDATE  a
  --      SET     a.WorkedPoint = a.BOMReqQty
  --      FROM    @TempProductCapacity a
  --      INNER JOIN (
  --                   SELECT DISTINCT
  --                          MOId
  --                   FROM   @TempPathWay
  --                   WHERE  SideType = 0
  --                 ) b ON b.MOId = a.MOId;
  --  END; 

  --  UPDATE  a
  --  SET     a.Capacity = CEILING(b.MachinePoint / CASE WHEN b.WorkedPoint > 0 THEN b.WorkedPoint
  --                                                     ELSE 1
  --                                                END)
  --  FROM    @TempMasterInfo a
  --  INNER JOIN @TempProductCapacity b ON b.MOId = a.MOId;
  
    UPDATE  a
    SET     a.Capacity = b.Capacity
    FROM    @TempMasterInfo a
    INNER JOIN @TempProductCapacity b ON b.WorkcenterId = a.WorkcenterId AND b.ProductId = a.ProductId AND b.Side = a.SideType;

    IF NOT EXISTS ( SELECT  1
                    FROM    @TempCurrUpLine
                    WHERE   WorkcenterName = @WorkcenterName )
    BEGIN 
        SELECT  @WorkDate = CONVERT(VARCHAR(10), WorkStartTime, 120)
        FROM    @TempActualWorkTime
        WHERE   Seq = 1;

        INSERT  INTO [172.16.9.111].OrBitXIZC.dbo.DailyReport ( ReportDate, WorkcenterName, WorkType, InputTime, PlanQty,
                                                                OutputQty, CreateDate )
        VALUES  ( @WorkDate, @WorkcenterName, @WorkTimeGroup, 0, 0, 0, GETDATE() );
        RETURN 0;
    END; 

    DECLARE @PChangeModelTime INT= 0;
    IF @WorkTimeGroup <> 'SMT'
    BEGIN 
        SELECT  @PChangeModelTime = CASE WHEN DiffTime >= 30 * 60 * 1000 THEN 30 * 60
                                         ELSE DiffTime / 1000
                                    END
        FROM    @TempActualUpline
        WHERE   Seq = 2;
    END; 

	-- 所有的工作时间
    UPDATE  a
    SET     a.WorkTime = b.NormalTime, a.LossWorkTime = b.LossWorkTime, a.PureWorkTime = b.NormalTime
    FROM    @TempMasterInfo a
    INNER JOIN @TempPureWorkTime b ON b.MOId = a.MOId AND b.WorkcenterName = a.WorkcenterName AND b.SideType = a.SideType;
	-- 转拉时间
    UPDATE  a
    SET     a.ChangeModelTime = ISNULL(b.ChangeModelTime, 0)
    FROM    @TempMasterInfo a
    INNER JOIN @TempSOChangeModel b ON b.MOId = a.MOId AND b.ProductId = a.ProductId AND b.WorkcenterId = a.WorkcenterId AND b.SideType = a.SideType
    WHERE   b.PPModelFlag = 0;

	-- 试产时间
    UPDATE  a
    SET     a.PPModelTime = ISNULL(b.ChangeModelTime, 0)
    FROM    @TempMasterInfo a
    INNER JOIN @TempSOChangeModel b ON b.MOId = a.MOId AND b.ProductId = a.ProductId AND b.WorkcenterId = a.WorkcenterId AND b.SideType = a.SideType
    WHERE   b.PPModelFlag = 1;

	-- 添加早上转班时间
    --UPDATE  @TempMasterInfo
    --SET     ChangeModelTime = ChangeModelTime + @PChangeModelTime
    --WHERE   Seq = 1;

-- 异常时间也需要分AB面
    UPDATE  a
    SET     a.SideType = b.SideType
    FROM    @TempExceptionTime a
    INNER JOIN @TempActualUpline b ON b.WorkcenterId = a.WorkcenterId AND b.CreateDate = DATEADD(SECOND, 1,
                                                                                                 a.ExceptionStartTime)
    WHERE   b.DCStoveStationScanId LIKE 'ManualAdd_E%';

	-- 扣除转拉时间 如果生产够转拉时间就扣， 不够就扣为 0 
    UPDATE  @TempMasterInfo
    SET     PureWorkTime = CASE WHEN WorkTime - ChangeModelTime * 1000 > 0 THEN WorkTime - ChangeModelTime * 1000
                                ELSE 0 --  WorkTime
                           END,
            ActChgModelTime = CASE WHEN WorkTime + LossWorkTime - ChangeModelTime * 1000 > 0 THEN ChangeModelTime
                                   ELSE CEILING(( WorkTime + LossWorkTime ) * 1.0 / 1000)
                              END;

	
	-- 试产时间扣除 2019.09.23
    DECLARE @TempPPTime TABLE
        (
          ProductId VARCHAR(20) ,
          PPModelTime BIGINT
        );
    INSERT  INTO @TempPPTime ( ProductId, PPModelTime )
            SELECT  ProductId, PPModelTime * 1000 AS PPModelTime
    --INTO    @TempPPTime
            FROM    @TempMasterInfo
            WHERE   PPModelTime > 0;

    UPDATE  b
    SET     b.PPModelTime = a.PPModelTime
    FROM    @TempPPTime a
    INNER JOIN @TempMasterInfo b ON b.ProductId = a.ProductId
    WHERE   b.MOName LIKE '00105%';

    DECLARE @TempActPPTime TABLE
        (
          [Seq] INT ,
          [PPSeq] INT ,
          [ProductId] VARCHAR(20) ,
          [NeedTime] INT ,
          [PPModelTime] INT ,
          [ActPPModelTime] INT
        );
		
    INSERT  INTO @TempActPPTime ( Seq, PPSeq, ProductId, NeedTime, PPModelTime, ActPPModelTime )
            SELECT  ROW_NUMBER() OVER ( PARTITION BY a.ProductId ORDER BY Seq ) Seq, a.Seq AS PPSeq, a.ProductId,
                    PureWorkTime AS NeedTime, a.PPModelTime, 0 AS ActPPModelTime
            FROM    @TempMasterInfo a
            INNER JOIN @TempPPTime b ON b.ProductId = a.ProductId
            WHERE   a.PPModelTime > 0 AND a.MOName LIKE '00105%';
	
    DECLARE @LProuductidCX VARCHAR(20)= '' ,
        @FlagCX INT= 0 ,
        @LNeedTimeCX INT= 0 ,
        @CurrNeedTimeCX INT= 0;  
    UPDATE  @TempActPPTime
    SET     @FlagCX = CASE WHEN @LProuductidCX = ProductId THEN 1
                           ELSE 0
                      END, @CurrNeedTimeCX = CASE WHEN @FlagCX = 1 THEN @LNeedTimeCX
                                                  ELSE ( CASE WHEN NeedTime >= PPModelTime THEN PPModelTime
                                                              ELSE NeedTime
                                                         END )
                                             END, @LProuductidCX = ProductId,
            @LNeedTimeCX = CASE WHEN @FlagCX = 0 THEN ( CASE WHEN PPModelTime > NeedTime THEN PPModelTime - NeedTime
                                                             ELSE 0
                                                        END )
                                ELSE ( CASE WHEN @CurrNeedTimeCX > NeedTime THEN @CurrNeedTimeCX - NeedTime
                                            ELSE 0
                                       END )
                           END,
            ActPPModelTime = CASE WHEN Seq <> 1 THEN ( CASE WHEN @CurrNeedTimeCX > NeedTime THEN NeedTime
                                                            ELSE @CurrNeedTimeCX
                                                       END )
                                  ELSE @CurrNeedTimeCX
                             END;
						  
    UPDATE  b
    SET     b.ActPPModelTime = a.ActPPModelTime
    FROM    @TempActPPTime a
    INNER JOIN @TempMasterInfo b ON b.Seq = a.PPSeq;


	-- 扣除试产时间 如果生产够试产时间就扣， 不够就扣为 0 
    UPDATE  @TempMasterInfo
    SET     PureWorkTime = CASE WHEN PureWorkTime - ActPPModelTime > 0 THEN PureWorkTime - ActPPModelTime
                                ELSE 0 --  WorkTime
                           END;

	-- 异常时间
    UPDATE  a
    SET     a.ExceptionTime = ISNULL(b.ExceptionTime, 0)
    FROM    @TempMasterInfo a
    LEFT JOIN (
                SELECT  MOName, WorkcenterName, SideType, SUM(ExceptionTime) ExceptionTime
                FROM    @TempExceptionTime
                GROUP BY MOName, WorkcenterName, SideType
              ) b ON b.MOName = a.MOName AND b.WorkcenterName = a.WorkcenterName AND b.SideType = a.SideType;


	-- 计划停线时间
    UPDATE  a
    SET     a.ExceptionTime0 = CASE WHEN PureWorkTime - ISNULL(b.ExceptionTime, 0) > 0 THEN ISNULL(b.ExceptionTime, 0)
                                    ELSE PureWorkTime
                               END
    FROM    @TempMasterInfo a
    INNER JOIN (
                 SELECT MOName, WorkcenterName, SideType, SUM(ExceptionTime) ExceptionTime
                 FROM   @TempExceptionTime
                 WHERE  ExceptionType = '0'
                 GROUP BY MOName, WorkcenterName, SideType
               ) b ON b.MOName = a.MOName AND b.WorkcenterName = a.WorkcenterName AND b.SideType = a.SideType; 

    UPDATE  a
    SET     a.ExceptionTime1 = CASE WHEN PureWorkTime - a.ExceptionTime0 - ISNULL(b.ExceptionTime, 0) > 0
                                    THEN ISNULL(b.ExceptionTime, 0)
                                    ELSE ( PureWorkTime - a.ExceptionTime0 )
                               END
    FROM    @TempMasterInfo a
    INNER JOIN (
                 SELECT MOName, WorkcenterName, SideType, SUM(ExceptionTime) ExceptionTime
                 FROM   @TempExceptionTime
                 WHERE  ExceptionType = '1'
                 GROUP BY MOName, WorkcenterName, SideType
               ) b ON b.MOName = a.MOName AND b.WorkcenterName = a.WorkcenterName AND b.SideType = a.SideType;

    UPDATE  a
    SET     a.ExceptionTime2 = CASE WHEN PureWorkTime - a.ExceptionTime0 - a.ExceptionTime1 - ISNULL(b.ExceptionTime, 0) > 0
                                    THEN ISNULL(b.ExceptionTime, 0)
                                    ELSE ( PureWorkTime - a.ExceptionTime0 - a.ExceptionTime1 )
                               END
    FROM    @TempMasterInfo a
    INNER JOIN (
                 SELECT MOName, WorkcenterName, SideType, SUM(ExceptionTime) ExceptionTime
                 FROM   @TempExceptionTime
                 WHERE  ExceptionType = '2'
                 GROUP BY MOName, WorkcenterName, SideType
               ) b ON b.MOName = a.MOName AND b.WorkcenterName = a.WorkcenterName AND b.SideType = a.SideType;

    UPDATE  a
    SET     a.ExceptionTime3 = CASE WHEN PureWorkTime - a.ExceptionTime0 - a.ExceptionTime1 - a.ExceptionTime2 - ISNULL(b.ExceptionTime,
                                                                                                        0) > 0
                                    THEN ISNULL(b.ExceptionTime, 0)
                                    ELSE ( PureWorkTime - a.ExceptionTime0 - a.ExceptionTime1 - a.ExceptionTime2 )
                               END
    FROM    @TempMasterInfo a
    INNER JOIN (
                 SELECT MOName, WorkcenterName, SideType, SUM(ExceptionTime) ExceptionTime
                 FROM   @TempExceptionTime
                 WHERE  ExceptionType = '3'
                 GROUP BY MOName, WorkcenterName, SideType
               ) b ON b.MOName = a.MOName AND b.WorkcenterName = a.WorkcenterName AND b.SideType = a.SideType;

    UPDATE  a
    SET     a.ExceptionTime4 = CASE WHEN PureWorkTime - a.ExceptionTime0 - a.ExceptionTime1 - a.ExceptionTime2 - a.ExceptionTime3 - ISNULL(b.ExceptionTime,
                                                                                                        0) > 0
                                    THEN ISNULL(b.ExceptionTime, 0)
                                    ELSE ( PureWorkTime - a.ExceptionTime0 - a.ExceptionTime1 - a.ExceptionTime2 - a.ExceptionTime3 )
                               END
    FROM    @TempMasterInfo a
    INNER JOIN (
                 SELECT MOName, WorkcenterName, SideType, SUM(ExceptionTime) ExceptionTime
                 FROM   @TempExceptionTime
                 WHERE  ExceptionType = '4'
                 GROUP BY MOName, WorkcenterName, SideType
               ) b ON b.MOName = a.MOName AND b.WorkcenterName = a.WorkcenterName AND b.SideType = a.SideType;

    UPDATE  a
    SET     a.ExceptionTime5 = CASE WHEN PureWorkTime - a.ExceptionTime0 - a.ExceptionTime1 - a.ExceptionTime2 - a.ExceptionTime3 - a.ExceptionTime4 - ISNULL(b.ExceptionTime,
                                                                                                        0) > 0
                                    THEN ISNULL(b.ExceptionTime, 0)
                                    ELSE ( PureWorkTime - a.ExceptionTime0 - a.ExceptionTime1 - a.ExceptionTime2 - a.ExceptionTime3 - a.ExceptionTime4 )
                               END
    FROM    @TempMasterInfo a
    INNER JOIN (
                 SELECT MOName, WorkcenterName, SideType, SUM(ExceptionTime) ExceptionTime
                 FROM   @TempExceptionTime
                 WHERE  ExceptionType = '5'
                 GROUP BY MOName, WorkcenterName, SideType
               ) b ON b.MOName = a.MOName AND b.WorkcenterName = a.WorkcenterName AND b.SideType = a.SideType;

    UPDATE  a
    SET     a.ExceptionTime6 = CASE WHEN PureWorkTime - a.ExceptionTime0 - a.ExceptionTime1 - a.ExceptionTime2 - a.ExceptionTime3 - a.ExceptionTime4 - a.ExceptionTime5 - ISNULL(b.ExceptionTime,
                                                                                                        0) > 0
                                    THEN ISNULL(b.ExceptionTime, 0)
                                    ELSE ( PureWorkTime - a.ExceptionTime0 - a.ExceptionTime1 - a.ExceptionTime2 - a.ExceptionTime3 - a.ExceptionTime4 - a.ExceptionTime5 )
                               END
    FROM    @TempMasterInfo a
    INNER JOIN (
                 SELECT MOName, WorkcenterName, SideType, SUM(ExceptionTime) ExceptionTime
                 FROM   @TempExceptionTime
                 WHERE  ExceptionType = '6'
                 GROUP BY MOName, WorkcenterName, SideType
               ) b ON b.MOName = a.MOName AND b.WorkcenterName = a.WorkcenterName AND b.SideType = a.SideType;

    UPDATE  a
    SET     a.ExceptionTime7 = CASE WHEN PureWorkTime - a.ExceptionTime0 - a.ExceptionTime1 - a.ExceptionTime2 - a.ExceptionTime3 - a.ExceptionTime4 - a.ExceptionTime5 - a.ExceptionTime6 - ISNULL(b.ExceptionTime,
                                                                                                        0) > 0
                                    THEN ISNULL(b.ExceptionTime, 0)
                                    ELSE ( PureWorkTime - a.ExceptionTime0 - a.ExceptionTime1 - a.ExceptionTime2 - a.ExceptionTime3 - a.ExceptionTime4 - a.ExceptionTime5 - a.ExceptionTime6 )
                               END
    FROM    @TempMasterInfo a
    INNER JOIN (
                 SELECT MOName, WorkcenterName, SideType, SUM(ExceptionTime) ExceptionTime
                 FROM   @TempExceptionTime
                 WHERE  ExceptionType = ''
                 GROUP BY MOName, WorkcenterName, SideType
               ) b ON b.MOName = a.MOName AND b.WorkcenterName = a.WorkcenterName AND b.SideType = a.SideType;

    UPDATE  @TempMasterInfo
    SET     ExceptionTime = ExceptionTime0 + ExceptionTime1 + ExceptionTime2 + ExceptionTime3 + ExceptionTime4 + ExceptionTime5 + ExceptionTime6 + ExceptionTime7;

	-- 扣除异常时间
    UPDATE  @TempMasterInfo
    SET     PureWorkTime = CASE WHEN PureWorkTime - ExceptionTime > 0 THEN PureWorkTime - ExceptionTime
                                ELSE 0
                           END, ActExceptionTime = CASE WHEN PureWorkTime - ExceptionTime > 0 THEN ExceptionTime
                                                        ELSE PureWorkTime
                                                   END;
	--  达成 时间
    UPDATE  @TempMasterInfo
    SET     StdWorkTimePlus = ActChgModelTime * 1000,
            StdWorkTime = PureWorkTime + ExceptionTime0 + ExceptionTime1 + ExceptionTime2 + ExceptionTime3 + ExceptionTime4 + ExceptionTime5 + ExceptionTime6 + ExceptionTime7;

    --UPDATE  @TempMasterInfo
    --SET     StdWorkTimePlus = ActChgModelTime * 1000 + ExceptionTime0,
    --        StdWorkTime = PureWorkTime + ExceptionTime1 + ExceptionTime2 + ExceptionTime3 + ExceptionTime4 + ExceptionTime5 + ExceptionTime6 + ExceptionTime7;
	
    DECLARE @MOName VARCHAR(20)= '' ,
        @ProductName VARCHAR(30)= '' ,
        @PlanQty NUMERIC(18, 2)= 0 ,
        @StdQty INT= 0 ,
        @CurProductQty INT = 0 ,
        @OutputQty INT= 0 ,
        @WorkRate VARCHAR(20)= '' ,
        @Rate VARCHAR(20) ,
        @InputTime VARCHAR(20)= '' ,
        @ActualWorkTime INT = 0 ,
        @Rhythm NUMERIC(18, 2)= 0 ,
        @ManualAddQty INT= 0 ,
        @SMTMachinePoint INT = 0 ,
        @AllWorkTime INT= 0;

    DECLARE @ExceptionTime0 INT= 0;
    DECLARE @ExceptionTime1 INT= 0;
    DECLARE @ExceptionTime2 INT= 0;
    DECLARE @ExceptionTime3 INT= 0;
    DECLARE @ExceptionTime4 INT= 0;
    DECLARE @ExceptionTime5 INT= 0;
    DECLARE @ExceptionTime6 INT= 0;
    DECLARE @ExceptionTime7 INT= 0;
    DECLARE @StdWorkTime INT = 0;
    DECLARE @StdWorkTimePlus INT = 0;
    DECLARE @StdPlanQty INT = 0;
    DECLARE @ActPPModelTime INT = 0;
    DECLARE @ChgModelType1 NVARCHAR(20)= '不同品号';
    DECLARE @ChgModelCount1 INT = 0;
    DECLARE @ChgModelType2 NVARCHAR(20)= '不同机型';
    DECLARE @ChgModelCount2 INT = 0;
    DECLARE @ChgModelType3 NVARCHAR(20)= '';
    DECLARE @ChgModelCount3 INT = 0;
                                 

    SELECT  @ActualWorkTime = SUM(PureWorkTime) / 1000, @ActPPModelTime = SUM(ActPPModelTime) / 1000,
            @ChgModelTime = SUM(ActChgModelTime), @ChgModelQty = CEILING(SUM(Capacity * ( ActChgModelTime / 3600.00 ))),
            @AllWorkTime = SUM(WorkTime) / 1000, @StdWorkTimePlus = SUM(ISNULL(StdWorkTimePlus, 0)) / 1000,
            @StdWorkTime = SUM(ISNULL(StdWorkTime, 0)) / 1000
    FROM    @TempMasterInfo;

    SELECT  @ManualAddQty = ISNULL(COUNT(*), 0)
    FROM    @TempActualUpline
    WHERE   DCStoveStationScanId LIKE 'ManualAdd%';

    SELECT  @SMTMachinePoint = SMTMachinePoint
    FROM    dbo.Workcenter (NOLOCK)
    WHERE   WorkcenterName = @WorkcenterName;

	-- 增加异常时间
    UPDATE  a
    SET     a.ProductId = b.ProductId
    FROM    @TempExceptionTime a
    INNER JOIN dbo.MO b ( NOLOCK ) ON b.MOName = a.MOName;


    UPDATE  a
    SET     a.Capacity = b.Capacity, a.LossQty = CEILING(( a.ExceptionTime / 3600000.00 * b.Capacity ))
    FROM    @TempExceptionTime a
    INNER JOIN (
                 SELECT DISTINCT
                        ProductId, SideType, Capacity
                 FROM   @TempMasterInfo
               ) b ON b.ProductId = a.ProductId AND b.SideType = a.SideType
    WHERE   b.Capacity > 0;

    UPDATE  b
    SET     b.LossQty = CASE WHEN ISNULL(a.LossQty, 0) > 0 THEN ISNULL(a.LossQty, 0)
                             ELSE 0
                        END, b.Capacity = ISNULL(a.Capacity, 0),
            b.KillTime = ISNULL(a.ExceptionTime, 0) * 1.0 / 1000 / 60, b.WorkType = @WorkTimeGroup
    FROM    (
              SELECT    ExceptionTimeSetId, ISNULL(Capacity, 0) AS Capacity, SUM(ISNULL(LossQty, 0)) LossQty,
                        SUM(ExceptionTime) AS ExceptionTime
              FROM      @TempExceptionTime
              WHERE     ISNULL(Capacity, 0) > 0
              GROUP BY  ExceptionTimeSetId, ISNULL(Capacity, 0)
            ) a
    INNER JOIN [172.16.9.111].OrBitXIZC.dbo.ExceptionTimeSet b ON b.ExceptionTimeSetId = a.ExceptionTimeSetId;

    --SELECT  @InputTime = CASE WHEN CEILING(@ActualWorkTime / 60) >= 60
    --                          THEN CAST(FLOOR(@ActualWorkTime / ( 60 * 60 )) AS VARCHAR(30)) + '小时' + CAST(CEILING(( @ActualWorkTime % ( 60 * 60 ) ) / 60) AS VARCHAR(30)) + '分'
    --    ELSE CAST(CEILING(@ActualWorkTime / 60) AS VARCHAR(30)) + '分钟'
    --                     END;

    --INSERT  INTO @TempMOPlanOutput ( MOId, MOName, ProductId, ProductName, InputTime, Rhythm, SideType, Capacity,
    --                                 PCBPoint, CreateDate, PlanQty, OutputQty )
    --        SELECT  a.MOId, a.MOName, a.ProductId, a.ProductName, a.PureWorkTime, a.Rhythm, a.SideType, a.Capacity,
    --                p.WorkedPoint, b.CreateDate,
    --                CASE WHEN a.PureWorkTime > 0 AND a.Capacity > 0
    --                     THEN CEILING(( a.PureWorkTime ) / ( ( 3600 * 1.0 / a.Capacity ) * 1000 ))
    --                     ELSE 0
    --                END AS PlanQty, b.OutputQty
    ----INTO    @TempMOPlanOutput
    --        FROM    @TempMasterInfo a
    --        LEFT JOIN @TempProductCapacity p ON p.WorkcenterId = a.WorkcenterId AND p.MOId = a.MOId AND p.Side = a.SideType
    --        LEFT JOIN (
    --                    SELECT  MOId, WorkcenterName, SideType, MAX(CreateDate) CreateDate, SUM(OutputQty) OutputQty
    --                    FROM    @TempActualUpline
    --                    GROUP BY MOId, WorkcenterName, SideType
    --                  ) b ON b.MOId = a.MOId AND b.WorkcenterName = a.WorkcenterName AND b.SideType = a.SideType;


	----扣除转班时间，如果够扣就扣除15分钟，如果不够扣就扣当前已生产时间 add by wangrt 2021-06-05
	--DECLARE @CreateDate DATETIME 
	--SELECT TOP 1 @CreateDate = FirstCreateDate FROM @TempMasterInfo ORDER BY FirstCreateDate ASC

	--UPDATE @TempMasterInfo 
	--SET PureWorkTime = IIF(PureWorkTime>=900000,PureWorkTime-900000,0),
	--	WorkTime = IIF(WorkTime>=900000,WorkTime-900000,0),
	--	StdWorkTime = IIF(StdWorkTime>=900000,StdWorkTime-900000,0)
	--WHERE FirstCreateDate = @CreateDate


    INSERT  INTO @TempMOPlanOutput ( MOId, MOName, ProductId, ProductName, StdWorkTime, WorkTime, InputTime,
                                     ActPPModelTime, ChgModelTime, ActChgModelTime, ChgModelQty, Rhythm, SideType,
                                     Capacity, PCBPoint, CreateDate, StdPlanQty, PlanQty, OutputQty )
            SELECT  a.MOId, a.MOName, a.ProductId, a.ProductName, a.StdWorkTime, a.WorkTime, a.PureWorkTime,
                    a.ActPPModelTime, a.ChangeModelTime, a.ActChgModelTime,
                    CASE WHEN a.Capacity > 0 THEN ( a.ActChgModelTime / 3600.00 ) * a.Capacity
                         ELSE 0
                    END, a.Rhythm, a.SideType, a.Capacity, 100 AS WorkedPoint, b.CreateDate,
                    CASE WHEN a.StdWorkTime * a.Capacity > 0
                         THEN CAST(( a.StdWorkTime ) / ( ( 3600 * 1.0 / a.Capacity ) * 1000 ) AS NUMERIC(18, 2))
                         ELSE 0
                    END AS StdPlanQty,
                    CASE WHEN a.PureWorkTime * a.Capacity > 0
                         THEN CAST(( a.PureWorkTime ) / ( ( 3600 * 1.0 / a.Capacity ) * 1000 ) AS NUMERIC(18, 2))
                         ELSE 0
                    END AS PlanQty, b.OutputQty
    --INTO    @TempMOPlanOutput
            FROM    @TempMasterInfo a --LEFT JOIN @TempProductCapacity p ON p.WorkcenterId = a.WorkcenterId AND p.MOId = a.MOId AND p.Side = a.SideType
            LEFT JOIN (
                        SELECT  MOId, WorkcenterName, SideType, MAX(CreateDate) CreateDate, SUM(OutputQty) OutputQty
                        FROM    @TempActualUpline
                        GROUP BY MOId, WorkcenterName, SideType
                      ) b ON b.MOId = a.MOId AND b.WorkcenterName = a.WorkcenterName AND b.SideType = a.SideType;

    SELECT TOP 1
            @MOName = MOName, @ProductName = ProductName, @StdQty = Capacity,
            @Rhythm = CASE WHEN Capacity > 0 THEN 3600.00 / Capacity
                           ELSE 0
                      END, @CurProductQty = OutputQty
    FROM    @TempMOPlanOutput
    ORDER BY CreateDate DESC;

    SELECT  @OutputQty = SUM(OutputQty) - @ManualAddQty,
            @PlanQty = CASE WHEN SUM(PlanQty) > 0 THEN CEILING(SUM(PlanQty))
                            ELSE 0
                       END, @StdPlanQty = CASE WHEN SUM(StdPlanQty) > 0 THEN SUM(StdPlanQty)
                                               ELSE 0
                                          END,
            @Rate = CAST(CASE WHEN SUM(PlanQty) > 0 THEN ( SUM(OutputQty) - @ManualAddQty ) * 100.0 / SUM(PlanQty)
                              ELSE 0
                         END AS NUMERIC(18, 2))
    FROM    @TempMOPlanOutput;
   
    IF ISNULL(@OutputQty, 0) < 100
        RETURN 0;

    SELECT  @WorkDate = CONVERT(VARCHAR(10), WorkStartTime, 120)
    FROM    @TempActualWorkTime
    WHERE   Seq = 1;

    SELECT  @WorkStartTime = MIN(WorkStartTime), @WorkEndTime = MAX(WorkEndTime)
    FROM    @TempActualWorkTime;

    SELECT  @ChgModelCount = COUNT(*)
    FROM    @TempSOChangeModel
    WHERE   ChangeModelTime > 0; -- AND PPModelFlag = 0; 

    SELECT  @ChgModelCount1 = COUNT(*)
    FROM    @TempSOChangeModel
    WHERE   ChangeModelTime > 0 AND ChangeModelType = 1;
    SELECT  @ChgModelCount2 = COUNT(*)
    FROM    @TempSOChangeModel
    WHERE   ChangeModelTime > 0 AND ChangeModelType = 2;	

	-- 转线奖金 同一机型不同品号 6 不同机型不同品号 10 
    UPDATE  @TempSOChangeModel
    SET     ChgModelBonus = 6
    WHERE   ChangeModelTime > 0 AND ChangeModelType = 1;
    UPDATE  @TempSOChangeModel
    SET     ChgModelBonus = 10
    WHERE   ChangeModelTime > 0 AND ChangeModelType = 2;

    IF @CurrTime < @WorkEndTime
        SET @WorkEndTime = @CurrTime;	
		
    DECLARE @AllLossTime INT= 0 ,
        @AllLossQty INT= 0;

    SELECT  @AllLossTime = SUM(ExceptionTime) / 1000,
            @AllLossQty = CEILING(SUM(ExceptionTime / ( 3600000.00 / Capacity )))
    FROM    @TempMasterInfo
    WHERE   ExceptionTime > 0 AND Capacity > 0;

    SELECT  @ExceptionTime0 = SUM(ExceptionTime)
    FROM    @TempExceptionTime
    WHERE   ExceptionType = '0';
    SELECT  @ExceptionTime1 = SUM(ExceptionTime)
    FROM    @TempExceptionTime
    WHERE   ExceptionType = '1';
    SELECT  @ExceptionTime2 = SUM(ExceptionTime)
    FROM    @TempExceptionTime
    WHERE   ExceptionType = '2';
    SELECT  @ExceptionTime3 = SUM(ExceptionTime)
    FROM    @TempExceptionTime
    WHERE   ExceptionType = '3';
    SELECT  @ExceptionTime4 = SUM(ExceptionTime)
    FROM    @TempExceptionTime
    WHERE   ExceptionType = '4';
    SELECT  @ExceptionTime5 = SUM(ExceptionTime)
    FROM    @TempExceptionTime
    WHERE   ExceptionType = '5';
    SELECT  @ExceptionTime6 = SUM(ExceptionTime)
    FROM    @TempExceptionTime
    WHERE   ExceptionType = '6';
    SELECT  @ExceptionTime7 = SUM(ExceptionTime)
    FROM    @TempExceptionTime
    WHERE   ExceptionType = ''; -- 空为其他

	-- Add by Wang AL 2020.04.04 增加生产线奖金显示
    DECLARE @DayBonus INT = 0;
    DECLARE @LineRate NUMERIC(18, 2)= 0;
    DECLARE @ChgLineBonus INT = 0;
    SELECT  @LineRate = CASE WHEN ISNULL(@StdPlanQty, 0) > 0
                             THEN ISNULL(@OutputQty, 0) * 1.0 / CEILING(ISNULL(@StdPlanQty, 0)) * 100
                             ELSE 0
                        END; 
    SELECT  @DayBonus = dbo.GetLineDayBonus(@LineRate, @WorkcenterName);

    SELECT  @ChgLineBonus = SUM(ChgModelBonus)
    FROM    @TempSOChangeModel
    WHERE   ChangeModelTime > 0;

    SELECT  @DayBonus = ISNULL(@DayBonus, 0) + ISNULL(@ChgLineBonus, 0);
   
    -- alter by LZH 增加打叉板计算逻辑，按班次+线体汇总
    SELECT  @ForkPlateQty = ISNULL(SUM(c.LotQty), 0)
    FROM    dbo.MOLotOnRecord a
    INNER JOIN dbo.Workcenter b ON a.WorkcenterId = b.WorkcenterId
    INNER JOIN dbo.WW_RMInventory c ON a.LotSN = c.LotSN
    WHERE   a.CreateDate >= @WorkStartTime AND a.CreateDate < @WorkEndTime AND b.WorkcenterName = @WorkcenterName AND RIGHT(c.ProductionLotNO,
                                                                                                        3) = '{X}';
   
    SELECT  MOId, ISNULL(SUM(c.LotQty), 0) AS ForkPlateQty
    INTO    #Temp_MOFormPlate
    FROM    dbo.MOLotOnRecord a
    INNER JOIN dbo.Workcenter b ON a.WorkcenterId = b.WorkcenterId
    INNER JOIN dbo.WW_RMInventory c ON a.LotSN = c.LotSN
    WHERE   a.CreateDate >= @WorkStartTime AND a.CreateDate < @WorkEndTime AND b.WorkcenterName = @WorkcenterName AND RIGHT(c.ProductionLotNO,
                                                                                                        3) = '{X}'
    GROUP BY a.MOId;
   	
    UPDATE  a
    SET     a.ForkPlateQty = b.ForkPlateQty
    FROM    @TempMOPlanOutput a
    LEFT JOIN #Temp_MOFormPlate b ON a.MOId = b.MOId;

    INSERT  INTO dbo.DailyReport ( DailyReportId, ReportDate, WorkcenterName, WorkType, WorkStartTime, WorkEndTime,
                                   WorkTime, StdWorkTime, StdWorkTimePlus, InputTime, PPModelTime, ChgModelType1,
                                   ChgModelCount1, ChgModelType2, ChgModelCount2, ChgModelType3, ChgModelCount3,
                                   ChgModelTime, ChgModelCount, ChgModelQty, ExceptionTime0, ExceptionTime1,
                                   ExceptionTime2, ExceptionTime3, ExceptionTime4, ExceptionTime5, ExceptionTime6,
                                   ExceptionTime7, LossTime, LossQty, StdPlanQty, PlanQty, OutputQty, CreateDate,
                                   DayBonus, ForkPlateQty )
    VALUES  ( dbo.Fn_GetObjectPKId(12, 'DailyReport',NEXT VALUE FOR dbo.DailyReport_PK), @WorkDate, @WorkcenterName,
              @WorkTimeGroup, @WorkStartTime, @WorkEndTime, ISNULL(@AllWorkTime, 0), ISNULL(@StdWorkTime, 0),
              ISNULL(@StdWorkTimePlus, 0), ISNULL(@ActualWorkTime, 0), ISNULL(@ActPPModelTime, 0),
              ISNULL(@ChgModelType1, ''), ISNULL(@ChgModelCount1, 0), ISNULL(@ChgModelType2, ''),
              ISNULL(@ChgModelCount2, 0), ISNULL(@ChgModelType3, ''), ISNULL(@ChgModelCount3, 0),
              ISNULL(@ChgModelTime, 0), ISNULL(@ChgModelCount, 0), ISNULL(@ChgModelQty, 0),
              ISNULL(@ExceptionTime0, 0) / 1000, ISNULL(@ExceptionTime1, 0) / 1000, ISNULL(@ExceptionTime2, 0) / 1000,
              ISNULL(@ExceptionTime3, 0) / 1000, ISNULL(@ExceptionTime4, 0) / 1000, ISNULL(@ExceptionTime5, 0) / 1000,
              ISNULL(@ExceptionTime6, 0) / 1000, ISNULL(@ExceptionTime7, 0) / 1000, ISNULL(@AllLossTime, 0),
              ISNULL(@AllLossQty, 0), ISNULL(@StdPlanQty, 0), ISNULL(@PlanQty, 0), ISNULL(@OutputQty, 0), GETDATE(),
              ISNULL(@DayBonus, 0), @ForkPlateQty );	

	-- 把数据插入生产明细表
    INSERT  INTO dbo.DailyReportDetail ( DailyReportDetailId, ReportDate, WorkcenterName, MOId, ProductId, WorkType,
                                         WorkStartTime, WorkEndTime, Capacity, PCBPoint, SideType, StdWorkTime, WorkTime,
                                         InputTime, PPModelTime, ChgModelTime, ChgModelQty, LossTime, LossQty,
                                         StdPlanQty, PlanQty, OutputQty, FEVOR, CreateDate, ForkPlateQty )
            SELECT  dbo.Fn_GetObjectPKId(12, 'DailyReportDetail',NEXT VALUE FOR dbo.DailyReportDetail_PK), @WorkDate,
                    @WorkcenterName, a.MOId, a.ProductId, @WorkTimeGroup, @WorkStartTime, @WorkEndTime, a.Capacity,
                    dbo.GetProductSidePoints(a.ProductId, a.SideType, b.FactoryId), a.SideType, a.StdWorkTime / 1000,
                    a.WorkTime / 1000, a.InputTime / 1000, ISNULL(a.ActPPModelTime, 0), ISNULL(a.ActChgModelTime, 0),
                    ISNULL(a.ChgModelQty, 0), 0, 0, CEILING(a.StdPlanQty), CEILING(a.PlanQty), ISNULL(a.OutputQty, 0),
                    b.FEVOR, GETDATE(), ForkPlateQty
            FROM    @TempMOPlanOutput a
            LEFT JOIN dbo.MO b ( NOLOCK ) ON b.MOId = a.MOId

    DROP TABLE #Temp_MOFormPlate;
    
    INSERT  INTO APS_DailyReportLot ( LotId, LotSN, ProductName, WorkShop, OffLineDate )
            SELECT  a.DCStoveStationScanId, b.LotSN, d.prdname, 'SMT', a.CreateDate
            FROM    @TempActualUpline a
            INNER JOIN Lot b ON a.LotId = b.LotId
            INNER JOIN MO c ON a.MOId = c.MOId
            INNER JOIN Product d ON c.ProductId = d.ProductId
            WHERE   RIGHT(a.WorkcenterName, 1) <> 'B' 
    --AND a.SideType = 'A'
                    AND LEFT(c.SOName, 3) NOT IN ( '203', '205', '206' ) AND LEFT(d.prdname, 3) IN ( '514', '515' );
    
   
    --RETURN 0;

    --add by LZH 2023.07.25 有打叉板时生成停线报告
    IF EXISTS ( SELECT  1
                FROM    @TempMOPlanOutput
                WHERE   ISNULL(ForkPlateQty, 0) <> 0 )
    BEGIN
        DECLARE @TX_ExceptionTimeSetId CHAR(12);
        DECLARE @TX_ExceptionDesc NVARCHAR(100);
        DECLARE @TX_ExceptionDate DATE = CONVERT(VARCHAR(10), @WorkStartTime, 23);
        DECLARE @TX_ExceptionStartTime VARCHAR(20) = FORMAT(@WorkStartTime, 'HH:mm');
        DECLARE @TX_ExceptionEndTime VARCHAR(20);
        DECLARE @TX_SOName VARCHAR(50);
        DECLARE @TX_MOName VARCHAR(50);
        DECLARE @TX_MOId CHAR(12);
        DECLARE @TX_ExceptionType CHAR(1) = '5';
        DECLARE @TX_ApplyPersonId VARCHAR(20) = '1001317';
        DECLARE @TX_BatchQty DECIMAL(18, 4);
        DECLARE @TX_CustName NVARCHAR(20);
        DECLARE @TX_ExceptionSort NVARCHAR(20) = '耽产';
        DECLARE @TX_LineStaffQty INT = 2;
        DECLARE @TX_ExceptionTimes NVARCHAR(20) = '首次发生';
        DECLARE @TX_StaffArrange NVARCHAR(50) = '跟线生产';
        DECLARE @TX_Operator VARCHAR(20) = 'SUR100000373';
        DECLARE @TX_CreateDate DATETIME = GETDATE();
        DECLARE @TX_IsSendToOA BIT = 1;
        DECLARE @TX_IsMove BIT = 0;
        DECLARE @TX_MoveDept NVARCHAR(50) = '';
        DECLARE @TX_MoveUser NVARCHAR(50) = '';
        DECLARE @TX_DutyDept NVARCHAR(50) = '基板品质来料检验组';
        DECLARE @TX_DutyUser NVARCHAR(50) = '李文浩';
        DECLARE @TX_MoveDeptId INT = 0;
        DECLARE @TX_MoveUserId INT = 0;
        DECLARE @TX_DutyDeptId INT = 7230;
        DECLARE @TX_DutyUserId INT = 1003144;--49211
        DECLARE @TX_ProductName VARCHAR(50);
	    
        DECLARE @TX_ForkPlateQty INT;
        DECLARE @TX_PlanQty INT;
        DECLARE @TX_OutputQty INT;
        DECLARE @TX_Capacity INT;
	    
        DECLARE cursor_tx CURSOR
        FOR
        SELECT  MOId, ForkPlateQty, CEILING(PlanQty), ISNULL(OutputQty, 0), Capacity
        FROM    @TempMOPlanOutput
        WHERE   ISNULL(ForkPlateQty, 0) <> 0;

        OPEN cursor_tx;
        FETCH NEXT FROM cursor_tx INTO @TX_MOId, @TX_ForkPlateQty, @TX_PlanQty, @TX_OutputQty, @TX_Capacity;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            EXEC SysGetObjectPKId
                '' ,
                'ExceptionTimeSet' ,
                @TX_ExceptionTimeSetId OUTPUT;
               
            SET @TX_ExceptionEndTime = FORMAT(DATEADD(MINUTE, CEILING(@TX_ForkPlateQty * 1.00 / @TX_Capacity * 60 * 0.5),
                                                      @TX_ExceptionStartTime), 'HH:mm');

            --打叉板大于100或损耗时间大于15分钟时生成停线报告
            IF @TX_ForkPlateQty >= 100 OR CEILING(@TX_ForkPlateQty * 1.00 / @TX_Capacity * 60 * 0.50) >= 15
            BEGIN
	           	/*SET @TX_ExceptionDesc = '打叉板数量：' + CAST(@TX_ForkPlateQty AS VARCHAR(10) ) + 'PCS,生产效率：' + 
	            CAST(CAST(CAST(CASE WHEN @TX_PlanQty > 0 THEN @TX_OutputQty * 100.00 / @TX_PlanQty ELSE 0 END 
	            AS NUMERIC(18, 2)) * (@TX_PlanQty / (@TX_PlanQty * 1.00 -  @TX_ForkPlateQty)) AS NUMERIC(18, 2)) AS VARCHAR(100))+ '%';*/
	           
                SET @TX_ExceptionDesc = '打叉板数量：' + CAST(@TX_ForkPlateQty AS VARCHAR(10)) + 'PCS,损耗时间：' + CAST(CEILING(@TX_ForkPlateQty * 1.00 / @TX_Capacity * 60 * 0.50) AS VARCHAR(10)) + '分钟。';
	            
	           
                SELECT  @TX_SOName = SOName, @TX_MOName = RIGHT(MOName, 10), @TX_BatchQty = MOQtyRequired,
                        @TX_CustName = ISNULL(b.CustomerAbbr, ''), @TX_ProductName = c.ProductName
                FROM    dbo.MO a
                LEFT JOIN dbo.Customer b ON a.CustomerId = b.CustomerId
                LEFT JOIN dbo.ProductRoot c ON a.ProductId = c.DefaultProductId
                WHERE   MOId = @TX_MOId;
	           
			    
                INSERT  INTO ExceptionTimeSet ( ExceptionDesc, WorkcenterName, ExceptionDate, ExceptionTimeSetId, SOName,
                                                ExceptionStartTime, MOName, ExceptionType, ExceptionEndTime,
                                                ApplyPersonId, BatchQty, CustName, ExceptionSort, LineStaffQty,
                                                ExceptionTimes, StaffArrange, Operator, CreateDate, NeedSendToOA, IsMove,
                                                MoveDept, MoveUser, DutyDept, DutyUser, MoveDeptId, MoveUserId,
                                                DutyDeptId, DutyUserId, ProductName )--, IsOffDuty, OffDutyReason )
                VALUES  ( @TX_ExceptionDesc, @WorkcenterName, @TX_ExceptionDate, @TX_ExceptionTimeSetId, @TX_SOName,
                          @TX_ExceptionStartTime, @TX_MOName, @TX_ExceptionType, @TX_ExceptionEndTime, @TX_ApplyPersonId,
                          @TX_BatchQty, @TX_CustName, @TX_ExceptionSort, @TX_LineStaffQty, @TX_ExceptionTimes,
                          @TX_StaffArrange, @TX_Operator, @TX_CreateDate, @TX_IsSendToOA, @TX_IsMove, @TX_MoveDept,
                          @TX_MoveUser, @TX_DutyDept, @TX_DutyUser, ISNULL(@TX_MoveDeptId, 0), ISNULL(@TX_MoveUserId, 0),
                          ISNULL(@TX_DutyDeptId, 0), ISNULL(@TX_DutyUserId, 0), @TX_ProductName );
	                      
                EXEC [dbo].[SDExceptionTimeSetCheckDoMethod]
                    @I_Sender = 'ExceptionTimeSetCheck' , --客户端执行按钮
                    @I_LanguageId = '1' ,				--客户端传入的语言ID
                    @I_PlugInCommand = 'EXTS2' ,		--插件命令
                    @I_OrBitUserId = 'SUR100000373' , 			--用户ID / SUR1000004P7 SC1907 王俊松
                    @I_OrBitUserName = 'SC1901' ,	--用户名
                    @I_ResourceId = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
                    @I_ResourceName = '' ,	--资源名
                    @I_PKid = @TX_ExceptionTimeSetId ,				--主键
                    @I_ParentPKId = '' ,			--父级主键
                    @I_Parameter = '' ,
                    @ExceptionDate = NULL ,
                    @IsOffDuty = 1 ,
                    @OffDutyReason = ''; 
            END;
 
		    -- 获取下一行数据
            FETCH NEXT FROM cursor_tx INTO @TX_MOId, @TX_ForkPlateQty, @TX_PlanQty, @TX_OutputQty, @TX_Capacity;
        END;		
        CLOSE cursor_tx;
        DEALLOCATE cursor_tx;
    END;    
    

    RETURN  0;
END;



