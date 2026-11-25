-- =============================================
-- Author:<Wang AnLiang>
-- Create date: <2018.10.05>
-- Description:<MES看板-DIP产线报表>
-- Rev:1.00
-- =============================================

/*

 EXEC Kanban_SMT
    @UserName = 'SC1707' ,
    @KanbanItemName = 'SMT产线标准报表',
	@PageIndex  = 0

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
ALTER PROCEDURE [dbo].[Kanban_SMT_Test20240710]
    @UserName NVARCHAR(100) = '' ,
    @KanbanItemName NVARCHAR(100) = '' ,
    @PageIndex INT = 0 OUTPUT ,
    @HeaderShowText NVARCHAR(1000) = '' OUTPUT
AS
BEGIN




    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @NowDate DATETIME= '';
    DECLARE @WorkcenterName VARCHAR(20);
    DECLARE @WorkcenterCount INT= 0;
    DECLARE @Seq INT= 0;
    DECLARE @CurrTime DATETIME; 
    DECLARE @WorkTimeGroup VARCHAR(20)= 'SMT';
    DECLARE @ChgModelTime INT= 0;

    SELECT  @NowDate = CONVERT(VARCHAR(10), DATEADD(DAY, 0, GETDATE()), 120), @CurrTime = DATEADD(DAY, 0, GETDATE());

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
          LotId VARCHAR(20) ,
          LotSN VARCHAR(100) DEFAULT '' ,
          MOId VARCHAR(20) ,
          WorkcenterId VARCHAR(20) ,
          WorkcenterName VARCHAR(20) ,
          ProductId VARCHAR(30) ,
          SideType VARCHAR(10) ,
          CreateDate DATETIME ,
          DiffTime INT ,
          LastCreateDate DATETIME ,
          OutputQty INT DEFAULT 0 ,
          WorkStartTime DATETIME ,
          CurrWorkTime DATETIME ,
          SeqDesc INT DEFAULT 0 ,
          IsClear INT DEFAULT 0 ,
          DefectCode VARCHAR(50)
        );

    CREATE TABLE #TempCurrNG
        (
          Seq INT IDENTITY(1, 1) ,
          DCStoveStationScanId VARCHAR(50) ,
          LotId VARCHAR(20) ,
          LotSN VARCHAR(100) DEFAULT '' ,
          MOId VARCHAR(20) ,
          WorkcenterId VARCHAR(20) ,
          WorkcenterName VARCHAR(20) ,
          ProductId VARCHAR(30) ,
          SideType VARCHAR(10) ,
          CreateDate DATETIME ,
          DiffTime INT ,
          LastCreateDate DATETIME ,
          OutputQty INT DEFAULT 0 ,
          WorkStartTime DATETIME ,
          CurrWorkTime DATETIME ,
          SeqDesc INT DEFAULT 0 ,
          IsClear INT DEFAULT 0
        );

			-- 实际上线的记录
    CREATE TABLE #TempActualNG
        (
          Seq INT IDENTITY(1, 1)
                  PRIMARY KEY ,
          DCStoveStationScanId VARCHAR(50) ,
          LotId VARCHAR(20) ,
          LotSN VARCHAR(100) DEFAULT '' ,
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

    DECLARE @TempDisplay TABLE
        (
          Seq INT IDENTITY(1, 1) ,
          WorkcenterId VARCHAR(20) ,
          WorkcenterName VARCHAR(30) ,
          ProductName VARCHAR(50) ,
          WorkTime NVARCHAR(20) ,
          ActChgModelTime NVARCHAR(20) DEFAULT '' ,
          ActExceptionTime NVARCHAR(20) DEFAULT '' ,
          PlanQty INT ,
          OutputQty INT ,
          LineRate VARCHAR(20) ,
          PassRate VARCHAR(20)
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


    IF ISNULL(@UserName, '') = '1001714'
    BEGIN 
        INSERT  INTO @TempPage ( Page1, Page2, Page3, Page4 )
        VALUES  ( '线体', @WorkcenterName, '机型', '测试' );
        INSERT  INTO @TempPage ( Page1, Page2, Page3, Page4 )
        VALUES  ( '标产', '1000', '投入', '1000' );
        INSERT  INTO @TempPage ( Page1, Page2, Page3, Page4 )
        VALUES  ( '产出', '300', '效率', '92%' );
        INSERT  INTO @TempPage ( Page1, Page2, Page3, Page4 )
        VALUES  ( '转拉', '11', '状态', '计划停线' );
        INSERT  INTO @TempPage ( Page1, Page2, Page3, Page4 )
        VALUES  ( '异常', '当前未生产', '', '' );
        --SELECT  Page1, Page2, Page3, Page4
        --FROM    @TempPage; 	
        RETURN 0;
    END; 
	-- 实际上线的记录
    DECLARE @TempActualUpline TABLE
        (
          Seq INT IDENTITY(1, 1)
                  PRIMARY KEY ,
          DCStoveStationScanId VARCHAR(50) ,
          LotId VARCHAR(20) ,
          LotSN VARCHAR(100) DEFAULT '' ,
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
          ProductId VARCHAR(20) ,
          ProductName VARCHAR(50) ,
          ChangeModelTime INT ,
          LastCreateDate DATETIME ,
          PPModelFlag INT DEFAULT 0 ,
          OutputQty INT ,
          AllLossTime INT DEFAULT 0 ,
          RealLossTime INT DEFAULT 0 ,
          SeqGroup INT DEFAULT 0 ,
          FEVOR VARCHAR(20) DEFAULT ''
        );

    DECLARE @TempSOChangeModelDetail TABLE
        (
          Seq INT IDENTITY(1, 1) ,
          WorkcenterId VARCHAR(20) ,
          WorkcenterName VARCHAR(20) ,
          MOId VARCHAR(20) ,
          SideType VARCHAR(20) ,
          ProductId VARCHAR(20) ,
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
          ProductId VARCHAR(20) ,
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
          PureWorkTime INT DEFAULT 0 ,
          PPModelTime INT DEFAULT 0 ,
          ActPPModelTime INT DEFAULT 0 ,
          LossWorkTime INT ,
          ChangeModelTime INT DEFAULT 0 ,
          ExceptionTime INT DEFAULT 0 ,
          ActChgModelTime INT DEFAULT 0 ,
          ActExceptionTime INT DEFAULT 0 ,
          FirstCreateDate DATETIME
        );

	-- 用于保存异常停拉时间
    DECLARE @TempExceptionTime TABLE
        (
          ExceptionType VARCHAR(10) ,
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
          ExceptionDesc NVARCHAR(100) ,
          CreateDate DATETIME
        );

	-- 计划和实际 按工单
    DECLARE @TempMOPlanOutput TABLE
        (
          Seq INT IDENTITY(1, 1) ,
          WorkcenterId VARCHAR(20) ,
          WorkcenterName VARCHAR(20) ,
          MOId VARCHAR(20) ,
          MOName VARCHAR(20) ,
          ProductId VARCHAR(20) ,
          ProductName VARCHAR(30) ,
          Rhythm NUMERIC(18, 2) ,
          Capacity NUMERIC(18, 2) ,
          CreateDate DATETIME ,
          WorkTime INT ,
          InputTime INT ,
          ActChgModelTime INT DEFAULT 0 ,
          ActExceptionTime INT DEFAULT 0 ,
          PlanQty INT ,
          OutputQty INT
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
    --      [BSidePoint] INT ,
    --      [BOMReqQty] DECIMAL(18, 0) ,
    --      [ASidePoint] DECIMAL(18, 0) ,
    --      [WorkedPoint] DECIMAL(18, 0)
    --    );
		-- 按产能计算， 不再按点数计算
    DECLARE @TempProductCapacity TABLE
        (
          WorkcenterId VARCHAR(20) ,
          ProductId CHAR(12) ,
          ModelName NVARCHAR(50) ,
          Capacity DECIMAL(18, 2) ,
          Side VARCHAR(30) ,
          STTime DECIMAL(10, 0)
        );

    DECLARE @TempProductCapacity2 TABLE
        (
          WorkcenterId VARCHAR(20) ,
          ProductId CHAR(12) ,
          ModelName NVARCHAR(50) ,
          Capacity DECIMAL(18, 2) ,
          Side VARCHAR(30) ,
          STTime DECIMAL(10, 0)
        );

	-- 对应的生产线
    INSERT  INTO @TempWorkcenterName ( WorkcenterId, WorkcenterName )
            SELECT  f.WorkcenterId, f.WorkcenterName
            FROM    Kanban_User a ( NOLOCK )
            INNER JOIN SysUser b ( NOLOCK ) ON a.UserId = b.UserId
            INNER JOIN KanBan_KanBanItem c ( NOLOCK ) ON a.KanbanId = c.KanBanId
            INNER JOIN WorkCenterForKanban d ( NOLOCK ) ON a.KanbanGroupTypeId = d.KanbanGroupTypeId
            INNER JOIN KanBanItem e ( NOLOCK ) ON c.KanBanItemId = e.KanBanItemId
            LEFT JOIN dbo.Workcenter f ( NOLOCK ) ON f.WorkcenterId = d.WorkcenterId
            WHERE   b.UserName = @UserName AND e.ItemName = @KanbanItemName
            ORDER BY f.WorkcenterName;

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
                        UNION ALL
                        SELECT DISTINCT
                                WorkcenterId
                        FROM    DCBotMinScan(NOLOCK)
                        WHERE   CreateDate >= CONVERT(VARCHAR(10), DATEADD(DAY, -1, @NowDate), 120) AND CreateDate < @CurrTime
                      ) b ON b.WorkcenterId = a.WorkcenterId
            WHERE   b.WorkcenterId IS NULL
    OPTION  ( RECOMPILE );

    DELETE  a
    FROM    @TempWorkcenterName a
    INNER JOIN @TempNotOutputLine b ON b.WorkcenterId = a.WorkcenterId;

    UPDATE  @TempWorkcenterName
    SET     @Seq = @Seq + 1, PageIndex = @Seq;

    SELECT  @WorkcenterCount = COUNT(*)
    FROM    @TempWorkcenterName;

    IF @WorkcenterCount = 1
        SET @PageIndex = 0;

    SELECT  @WorkcenterName = WorkcenterName
    FROM    @TempWorkcenterName
    WHERE   PageIndex = @PageIndex + 1;

    IF @WorkcenterCount = 2
    BEGIN
        IF @PageIndex = 1
            SET @PageIndex = 0;
        ELSE
            SET @PageIndex = 1;
    END;    

    DECLARE @WorkcenterId VARCHAR(20);

    SELECT  @WorkcenterId = WorkcenterId
    FROM    dbo.Workcenter
    WHERE   WorkcenterName = @WorkcenterName;
	-- 今天上线的记录
    INSERT  INTO @TempCurrUpLine ( DCStoveStationScanId, LotId, LotSN, MOId, WorkcenterId, WorkcenterName, ProductId,
                                   SideType, CreateDate, DiffTime, LastCreateDate, OutputQty, SeqDesc, IsClear,
                                   DefectCode )
            SELECT  MIN(a.DCStoveStationScanId), a.LotId, a.LotSN, a.MOId, a.WorkcenterId, @WorkcenterName, a.ProductId,
                    a.Side, MIN(a.CreateDate), 0 AS DiffTime, CAST('' AS DATETIME) AS LastCreateDate,
                    -- 5JB (Jaguar): one barcode = 5 PCS
                    CASE WHEN a.LotSN LIKE N'5JB%' THEN 5 ELSE 1 END AS OutputQty,
                    ROW_NUMBER() OVER ( PARTITION BY a.MOId, a.WorkcenterId, a.ProductId, a.Side ORDER BY MIN(a.CreateDate) DESC ) SeqDesc,
                    ISNULL(a.IsClear, 0) AS IsClear, a.DefectCode
    --INTO    @TempCurrUpLine
            FROM    DCStoveStationScan a ( NOLOCK )
            --LEFT JOIN dbo.Workcenter b ( NOLOCK ) ON b.WorkcenterId = a.WorkcenterId
            WHERE   ISNULL(a.IsClear, 0) = 0 AND a.CreateDate >= CONVERT(VARCHAR(10), DATEADD(DAY, -1, @NowDate), 120) AND a.CreateDate < @CurrTime AND a.WorkcenterId = @WorkcenterId-- AND ISNULL(a.DefectCode, '') = ''
            GROUP BY a.LotId, a.LotSN, a.MOId, a.WorkcenterId, a.ProductId, a.Side, ISNULL(a.IsClear, 0), a.DefectCode
            ORDER BY MIN(a.CreateDate) ASC
    OPTION  ( RECOMPILE );

	-- B面生产记录
    INSERT  INTO @TempCurrUpLine ( DCStoveStationScanId, LotId, LotSN, MOId, WorkcenterId, WorkcenterName, ProductId,
                                   SideType, CreateDate, DiffTime, LastCreateDate, OutputQty, SeqDesc, IsClear,
                                   DefectCode )
            SELECT  a.DCBotMinScanId, a.LotId, a.LotSN, a.MOId, a.WorkcenterId, b.WorkcenterName, a.ProductId, a.Side,
                    a.CreateDate, 0 AS DiffTime, CAST('' AS DATETIME) AS LastCreateDate, a.FrameQnty AS OutputQty,
                    ROW_NUMBER() OVER ( PARTITION BY a.MOId, a.WorkcenterId, a.ProductId, a.Side ORDER BY a.CreateDate DESC ) SeqDesc,
                    0 AS IsClear, a.DefectCode
            FROM    DCBotMinScan a ( NOLOCK )
            LEFT JOIN dbo.Workcenter b ( NOLOCK ) ON b.WorkcenterId = a.WorkcenterId
            WHERE   a.CreateDate >= CONVERT(VARCHAR(10), DATEADD(DAY, -1, @NowDate), 120) AND a.CreateDate < @CurrTime AND b.WorkcenterName = @WorkcenterName -- AND ISNULL(a.DefectCode, '') = ''
            ORDER BY a.CreateDate ASC
    OPTION  ( RECOMPILE );


    INSERT  INTO #TempCurrNG ( DCStoveStationScanId, LotId, LotSN, MOId, WorkcenterId, WorkcenterName, ProductId,
                               SideType, CreateDate, DiffTime, LastCreateDate, OutputQty, SeqDesc, IsClear )
            SELECT  DCStoveStationScanId, LotId, LotSN, MOId, WorkcenterId, WorkcenterName, ProductId, SideType,
                    CreateDate, DiffTime, LastCreateDate, OutputQty, SeqDesc, IsClear
            FROM    @TempCurrUpLine
            WHERE   DefectCode <> '';

	
	---- 删除解封的数据
 --   DELETE  a
 --   FROM    @TempCurrUpLine a
 --   INNER JOIN (
 --                SELECT CreateDate
 --                FROM   @TempCurrUpLine
 --                GROUP BY CreateDate
 --                HAVING COUNT(CreateDate) > 10
 --              ) b ON b.CreateDate = a.CreateDate;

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
            ORDER BY b.WorkTimeSetId ASC
    OPTION  ( RECOMPILE );	

    -- 异常时间计算
    INSERT  INTO @TempExceptionTime ( ExceptionType, WorkcenterId, WorkcenterName, WorkStartTime, WorkEndTime,
                                      RestStartTime, RestEndTime, MOName, SOName, ExceptionStartTime, ExceptionEndTime,
                                      ExceptionTime, ExceptionDesc, CreateDate )
            SELECT DISTINCT
                    c.ExceptionType, a.WorkcenterId, a.WorkcenterName,
                    CONVERT(VARCHAR(10), @NowDate, 120) + ' ' + b.WorkStartTime + ':00' AS WorkStartTime,
                    CONVERT(VARCHAR(10), @NowDate, 120) + ' ' + b.WorkEndTime + ':00' AS WorkEndTime,
                    CONVERT(VARCHAR(10), @NowDate, 120) + ' ' + b.RestStartTime + ':00' AS RestStartTime,
                    CONVERT(VARCHAR(10), @NowDate, 120) + ' ' + b.RestEndTime + ':00' AS RestEndTime,
                    '00' + ISNULL(c.MOName, '') AS MOName, c.SOName,
                    CONVERT(VARCHAR(10), c.ExceptionDate, 120) + ' ' + c.ExceptionStartTime + ':00' AS ExceptionStartTime,
                    CONVERT(VARCHAR(10), c.ExceptionDate, 120) + ' ' + c.ExceptionEndTime + ':00' AS ExceptionEndTime,
                    0 AS ExceptionTime, c.ExceptionDesc, c.CreateDate
	--INTO    @TempExceptionTime
            FROM    dbo.Workcenter a ( NOLOCK )
            LEFT JOIN dbo.WorkTimeSet b ( NOLOCK ) ON b.WorkTimeGroup = @WorkTimeGroup
            LEFT JOIN dbo.ExceptionTimeSet c ON c.WorkcenterName = a.WorkcenterName
            WHERE   a.WorkcenterName = @WorkcenterName AND c.CheckFlag = 1 AND c.CreateDate >= CONVERT(VARCHAR(10), @NowDate, 120) AND c.CreateDate < @CurrTime AND c.ExceptionDesc NOT LIKE '打叉板数量%' AND b.WorkStartTime IS NOT NULL AND c.SOName IS NOT NULL
            ORDER BY a.WorkcenterName, c.SOName
    OPTION  ( RECOMPILE );	


	--计划停线的不算产出 add by 2021-06-05
    DELETE  b
    FROM    @TempExceptionTime a
    INNER JOIN @TempCurrUpLine b ON b.WorkcenterId = a.WorkcenterId
    WHERE   b.CreateDate >= a.ExceptionStartTime AND b.CreateDate < a.ExceptionEndTime AND a.ExceptionType = 0;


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

				---- 异常时间 
    --        UPDATE  @TempExceptionTime
    --        SET     WorkStartTime = CONVERT(VARCHAR(36), DATEADD(DAY, -1, WorkStartTime), 120)
    --        WHERE   WorkStartTime > CONVERT(VARCHAR(10), @CurrTime, 120) + ' 07:30:01';

    --        UPDATE  @TempExceptionTime
    --        SET     WorkEndTime = CONVERT(VARCHAR(36), DATEADD(DAY, -1, WorkEndTime), 120)
    --        WHERE   WorkEndTime > CONVERT(VARCHAR(10), @CurrTime, 120) + ' 07:30:01';
        END; 
    END;

	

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
    SET     ExceptionEndTime = @CurrTime
    WHERE   ExceptionEndTime > @CurrTime;

    UPDATE  b
    SET     b.WorkStartTime = a.WorkStartTime, b.WorkEndTime = a.WorkEndTime
    FROM    @TempActualWorkTime a
    INNER JOIN @TempExceptionTime b ON b.WorkcenterId = a.WorkcenterId;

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

	/*
		1.同机型同品号A转B面，扣除一次，如果B再转A，还需扣除一次
		2.批量小于50的也需要扣除一次
		3.X系列机器（27-30线）由于是双轨相当于同时转两条线，转线时间规定是扣除45分钟
			
	*/

    INSERT  INTO @TempSOChangeModelDetail ( WorkcenterId, WorkcenterName, MOId, SideType, ProductId, ChangeModelTime,
                                            LastCreateDate, OutputQty, SeqGroup )
            SELECT  a.WorkcenterId, a.WorkcenterName, a.MOId, a.SideType, a.ProductId, 0 AS ChangeModelTime,
                    a.CreateDate AS LastCreateDate, a.OutputQty OutputQty, a.Seq + a.SeqDesc AS SeqGroup
            FROM    @TempActualWorkTime b
            LEFT JOIN @TempCurrUpLine a ON a.CreateDate >= b.WorkStartTime AND a.CreateDate <= b.WorkEndTime
            WHERE   a.IsClear = 0 AND a.DCStoveStationScanId IS NOT NULL;

    INSERT  INTO @TempSOChangeModelTotal ( WorkcenterId, WorkcenterName, MOId, SideType, ProductId, SeqGroup,
                                           ChangeModelTime, LastCreateDate, OutputQty )
            SELECT  a.WorkcenterId, a.WorkcenterName, a.MOId, a.SideType, a.ProductId, SeqGroup,
                    60 * 60 AS ChangeModelTime, MIN(a.LastCreateDate) AS LastCreateDate, SUM(a.OutputQty) OutputQty
            FROM    @TempSOChangeModelDetail a
            GROUP BY a.WorkcenterId, a.WorkcenterName, a.MOId, a.SideType, a.ProductId, SeqGroup --HAVING  COUNT(a.LotId) >= 50		---- 首单转单  
            ORDER BY MIN(a.LastCreateDate) ASC;

	-- 2019.09.06 统一修改为扣除 30分钟。
    UPDATE  @TempSOChangeModelTotal
    SET     ChangeModelTime = 60 * 60
    WHERE   WorkcenterName IN ( 'S27', 'S28', 'S29', 'S30' ) AND ChangeModelTime > 0;

    INSERT  INTO @TempSOChangeModel ( WorkcenterId, WorkcenterName, MOId, SideType, ProductId, ChangeModelTime,
                                      LastCreateDate, OutputQty, AllLossTime, RealLossTime, SeqGroup )
            SELECT  a.WorkcenterId, a.WorkcenterName, a.MOId, a.SideType, a.ProductId,
                    SUM(ChangeModelTime) AS ChangeModelTime, MIN(a.LastCreateDate) AS LastCreateDate,
                    SUM(a.OutputQty) OutputQty, 0, 0, 0
            FROM    @TempSOChangeModelTotal a
            GROUP BY a.WorkcenterId, a.WorkcenterName, a.MOId, a.SideType, a.ProductId, SeqGroup
            ORDER BY MIN(a.LastCreateDate) ASC;

    DECLARE @WorkStartTime1 DATETIME= '' ,
        @CurrWorkTime1 DATETIME= '' ,
        @SideType VARCHAR(20)= '' ,
        @BSideEndTime DATETIME= '';

    SELECT TOP 1
            @SideType = ISNULL(SideType, ''), @BSideEndTime = CreateDate
    FROM    @TempCurrUpLine
    ORDER BY CreateDate DESC;

	-- 插入头尾上班的数量	B面生产的， 以最后产出时间为截止时间
    SELECT  @WorkStartTime1 = WorkStartTime, @CurrWorkTime1 = CASE WHEN @SideType = 'B' THEN @BSideEndTime
                                                                   ELSE CurrWorkTime
                                                              END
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
                SELECT  MIN(Seq) Seq, ProductId, WorkcenterId, SideType
                FROM    @TempSOChangeModel
                GROUP BY ProductId, WorkcenterId, SideType
              ) b ON b.Seq = a.Seq AND b.ProductId = a.ProductId AND b.WorkcenterId = a.WorkcenterId AND b.SideType = a.SideType
    WHERE   b.Seq IS NULL;

	-- 第一个生产的， 不算转拉时间
    UPDATE  @TempSOChangeModel
    SET     ChangeModelTime = 0
    WHERE   Seq = (
                    SELECT  MIN(Seq)
                    FROM    @TempSOChangeModel
                    WHERE   ChangeModelTime > 0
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
    WHERE   b.Seq IS NULL;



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

    INSERT  INTO @TempCurrUpLine ( DCStoveStationScanId, LotId, MOId, WorkcenterId, WorkcenterName, ProductId,
                                   CreateDate, DiffTime, LastCreateDate )
            SELECT DISTINCT
                    'ManualAdd_E' + CAST(a.Seq AS VARCHAR(30)), '' AS LotId, a.MOId, a.WorkcenterId, a.WorkcenterName,
                    a.ProductId, a.CreateDate, 0, a.LastCreateDate
            FROM    @TempManualAdd a;      

    DELETE  FROM @TempManualAdd;

	-- 上下班时间
    INSERT  INTO @TempCurrUpLine ( DCStoveStationScanId, LotId, MOId, WorkcenterId, WorkcenterName, ProductId, SideType,
                                   CreateDate, DiffTime, LastCreateDate )
            SELECT TOP 1
                    'ManualAdd_' + DCStoveStationScanId, '' AS LotId, MOId, WorkcenterId, WorkcenterName, ProductId,
                    SideType, @WorkStartTime1 AS CreateDate, DiffTime, CreateDate AS LastCreateDate
            FROM    @TempCurrUpLine
            WHERE   CreateDate > @WorkStartTime1 AND @WorkStartTime1 <> ''
            ORDER BY LastCreateDate ASC;

    INSERT  INTO @TempCurrUpLine ( DCStoveStationScanId, LotId, MOId, WorkcenterId, WorkcenterName, ProductId, SideType,
                                   CreateDate, DiffTime, LastCreateDate )
            SELECT TOP 1
                    'ManualAdd_' + DCStoveStationScanId, '' AS LotId, MOId, WorkcenterId, WorkcenterName, ProductId,
                    SideType, @CurrWorkTime1 AS CreateDate, DiffTime, CreateDate AS LastCreateDate
            FROM    @TempCurrUpLine
            WHERE   CreateDate > @WorkStartTime1 AND CreateDate < @CurrWorkTime1 AND @CurrWorkTime1 <> ''
            ORDER BY LastCreateDate DESC;


    INSERT  INTO @TempActualUpline ( DCStoveStationScanId, LotId, LotSN, MOId, WorkcenterId, WorkcenterName, ProductId,
                                     SideType, CreateDate, DiffTime, LastCreateDate, OutputQty )
            SELECT  a.DCStoveStationScanId, a.LotId, a.LotSN, a.MOId, a.WorkcenterId, a.WorkcenterName, a.ProductId,
                    ISNULL(a.SideType, '') SideType, a.CreateDate, a.DiffTime, a.LastCreateDate, a.OutputQty
			--INTO    @TempActualUpline
            FROM    @TempActualWorkTime b
            LEFT JOIN @TempCurrUpLine a ON a.CreateDate >= b.WorkStartTime AND a.CreateDate <= b.WorkEndTime
            WHERE   a.DCStoveStationScanId IS NOT NULL
            ORDER BY a.CreateDate ASC;

    INSERT  INTO #TempActualNG ( DCStoveStationScanId, LotId, LotSN, MOId, WorkcenterId, WorkcenterName, SideType,
                                 ProductId, CreateDate, DiffTime, LastCreateDate, OutputQty )
            SELECT  a.DCStoveStationScanId, a.LotId, a.LotSN, a.MOId, a.WorkcenterId, a.WorkcenterName,
                    ISNULL(a.SideType, '') SideType, a.ProductId, a.CreateDate, a.DiffTime, a.LastCreateDate,
                    a.OutputQty
			--INTO    #TempActualUpline
            FROM    @TempActualWorkTime b
            LEFT JOIN #TempCurrNG a ON a.CreateDate >= b.WorkStartTime AND a.CreateDate <= b.WorkEndTime AND a.WorkcenterId = b.WorkcenterId
            WHERE   a.DCStoveStationScanId IS NOT NULL
            ORDER BY a.WorkcenterId, a.CreateDate ASC;

	-- 去除维修的机器
    --DELETE  a
    --FROM    @TempActualUpline a
    --INNER JOIN WorkflowDefect b ON b.LotId = a.LotId;

    DELETE  FROM @TempActualUpline
    WHERE   CreateDate > @CurrTime;

    DELETE  FROM #TempActualNG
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
                                   MachinePoint, Rhythm, Capacity, WorkTime, LossWorkTime, PureWorkTime, FirstCreateDate )
            SELECT  a.WorkcenterId, b.WorkcenterName, a.MOId, c.MOName AS MOName, a.ProductId, p.ProductName, a.SideType,
                    ISNULL(SMTMachinePoint, 0) AS SMTMachinePoint, 0 Rhythm, 0 Capacity, 0 AS WorkTime,
                    0 AS LossWorkTime, 0 AS PureWorkTime, MIN(a.CreateDate) AS FirstCreateDate
            FROM    @TempActualUpline a
            LEFT JOIN dbo.Workcenter b ( NOLOCK ) ON b.WorkcenterId = a.WorkcenterId
            LEFT JOIN dbo.MO c ( NOLOCK ) ON c.MOId = a.MOId
            LEFT JOIN dbo.ProductRoot p ( NOLOCK ) ON p.DefaultProductId = a.ProductId
            GROUP BY a.WorkcenterId, b.WorkcenterName, a.MOId, c.MOName, a.ProductId, p.ProductName, a.SideType,
                    ISNULL(SMTMachinePoint, 0)
            ORDER BY FirstCreateDate ASC;


    --INSERT  INTO @TempProductCapacity ( MOId, MOName, WorkcenterId, WorkcenterName, ProductId, MachinePoint, SideType,
    --                                    BSidePoint, BOMReqQty, ASidePoint, WorkedPoint )
    --        SELECT  m.MOId, m.MOName, a.WorkcenterId, a.WorkcenterName, m.ProductId, a.MachinePoint,
    --                ISNULL(p.SideCount, '') AS SideType, ISNULL(p.BSidePoint, 0) AS BSidePoint,
    --                CEILING(SUM(md.BOMQtyRequired)) BOMReqQty,
    --                CEILING(SUM(md.BOMQtyRequired)) - ISNULL(p.BSidePoint, 0) AS ASidePoint,
    --                CASE WHEN ISNULL(p.SideCount, '') = 'D'   -- D为双面 , S为单面 双面需要扣除B面的点数
    --                          THEN ( CASE WHEN a.SideType = 'A'
    --                                      THEN CEILING(SUM(md.BOMQtyRequired)) - ISNULL(p.BSidePoint, 0)
    --                                      WHEN a.SideType = 'B' THEN ISNULL(p.BSidePoint, 0)
    --                                 END )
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
                    WHERE   ParentUserCodeId IN ( 'URC1000002FM', 'URC1000002FT' ) )
            GROUP BY d.WorkcenterId, c.ProductId, PCBModel, c.Side;

	-- Add NPM 机型 by Wang AL 2020.04.13

    INSERT  INTO @TempProductCapacity ( WorkcenterId, ProductId, ModelName, Capacity, Side, STTime )
            SELECT  d.WorkcenterId, c.ProductId, PCBModel AS ModelName, MAX(StandardCapacity) AS Capacity, c.Side,
                    3600 / MAX(StandardCapacity) AS STTime
            FROM    SMTCapacity c ( NOLOCK ) -- INNER JOIN @TempMasterInfo m ON m.ProductId = c.ProductId
            INNER JOIN Workcenter_Machine d ( NOLOCK ) ON c.WorkCenterModel = d.MachineModel
            INNER JOIN @TempWorkcenterName b ON d.WorkcenterId = b.WorkcenterId
            WHERE   ISNULL(StandardCapacity, 0) > 0 AND c.WorkCenterModel IN (
                    SELECT  UserCodeName
                    FROM    dbo.UserCode
                    WHERE   ParentUserCodeId IN ( 'URC1000002FM', 'URC1000002FT' ) )
            GROUP BY d.WorkcenterId, c.ProductId, PCBModel, c.Side;

			--SELECT d.WorkcenterId, c.ProductId, PCBModel AS ModelName, MAX(StandardCapacity) AS Capacity, c.Side,
            --        3600 / MAX(StandardCapacity) AS STTime
            --FROM    SMTCapacity c ( NOLOCK ) -- INNER JOIN @TempMasterInfo m ON m.ProductId = c.ProductId
            --INNER JOIN Workcenter_Machine d ( NOLOCK ) ON d.MachineModel = 'NPM'
            --INNER JOIN @TempWorkcenterName b ON d.WorkcenterId = b.WorkcenterId
            --WHERE   ISNULL(StandardCapacity, 0) > 0 AND c.WorkCenterModel = 'NPM'
            --GROUP BY d.WorkcenterId, c.ProductId, PCBModel, c.Side;

     
    DECLARE @MachineModel VARCHAR(100)= '';
        --SELECT  @MachineModel = @MachineModel + CASE WHEN CHARINDEX('/', a.MachineModel) > 0
        --                                             THEN LEFT(a.MachineModel, CHARINDEX('/', a.MachineModel) - 1)
        --                                             ELSE a.MachineModel
        --                                        END + '+'
        --FROM    dbo.Workcenter_Machine a ( NOLOCK )
        --INNER JOIN @TempWorkcenterName b ON b.WorkcenterId = a.WorkcenterId;
        --SELECT  @MachineModel = LEFT(@MachineModel, LEN(@MachineModel) - 1);

    IF @WorkcenterName IN ( 'S12', 'S14' )
        --SET @MachineModel = 'CM602+BM221+BM221';
        SET @MachineModel = 'CM602+BM221';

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

	-- 大线仅有的产能 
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

 --INSERT  INTO @TempPathWay ( MOId, WorkcenterId, PathWay, OutputQty )
 --           SELECT  a.MOId, a.WorkcenterId, ISNULL(c.PathWay, 1) AS PathWay, COUNT(a.LotSN) LotSNCnt
 --           FROM    DCStoveStationScan a ( NOLOCK )
 --           INNER JOIN @TempActualWorkTime d ON a.CreateDate >= d.WorkStartTime AND a.CreateDate <= d.WorkEndTime
 --           LEFT JOIN dbo.Workcenter b ( NOLOCK ) ON b.WorkcenterId = a.WorkcenterId
 --           LEFT JOIN dbo.AOIUploadData c ( NOLOCK ) ON c.PCB_SN = a.LotSN
 --           WHERE   b.WorkcenterName = @WorkcenterName
 --           GROUP BY a.MOId, a.WorkcenterId, ISNULL(c.PathWay, 1);

    INSERT  INTO @TempPathWay ( MOId, WorkcenterId, PathWay, OutputQty )
            SELECT  a.MOId, a.WorkcenterId, ISNULL(c.PathWay, 1) AS PathWay, COUNT(a.LotSN) LotSNCnt
            FROM    @TempActualUpline a
            LEFT JOIN dbo.AOIUploadData c ( NOLOCK ) ON c.PCB_SN = a.LotSN
            GROUP BY a.MOId, a.WorkcenterId, ISNULL(c.PathWay, 1);
				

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
  --  SET     a.Capacity = CASE WHEN b.WorkedPoint > 0 THEN CEILING(b.MachinePoint / b.WorkedPoint)
  --                            ELSE 0
  --                       END
  --  FROM    @TempMasterInfo a
  --  INNER JOIN @TempProductCapacity b ON b.MOId = a.MOId;

    UPDATE  a
    SET     a.Capacity = b.Capacity
    FROM    @TempMasterInfo a
    INNER JOIN @TempProductCapacity b ON b.WorkcenterId = a.WorkcenterId AND b.ProductId = a.ProductId AND b.Side = a.SideType;


    IF NOT EXISTS ( SELECT  1
                    FROM    @TempActualUpline
                    WHERE   WorkcenterName = @WorkcenterName )
    BEGIN 
        INSERT  INTO @TempPage ( Page1, Page2, Page3, Page4 )
        VALUES  ( '线体', @WorkcenterName, '机型', '______' );
        INSERT  INTO @TempPage ( Page1, Page2, Page3, Page4 )
        VALUES  ( '标产', '______', '投入', '______' );
        INSERT  INTO @TempPage ( Page1, Page2, Page3, Page4 )
        VALUES  ( '产出', '______', '效率', '______' );
        INSERT  INTO @TempPage ( Page1, Page2, Page3, Page4 )
        VALUES  ( '转拉', '______', '状态', '计划停线' );
        INSERT  INTO @TempPage ( Page1, Page2, Page3, Page4 )
        VALUES  ( '异常', '当前未生产', '', '' );

        IF EXISTS ( SELECT  ars.role_desc
                    FROM    sys.dm_hadr_availability_replica_states ars
                    INNER JOIN sys.availability_groups ag ON ars.group_id = ag.group_id
                    WHERE   ars.is_local = 1 AND ars.role_desc = 'PRIMARY' )
        BEGIN
            IF NOT EXISTS ( SELECT  1
                            FROM    dbo.KanbanEfficiency
                            WHERE   WorkcenterName = @WorkcenterName AND WorkTimeGroup = @WorkTimeGroup ) AND ISNULL(@WorkcenterName,
                                                                                                        '') <> ''
            BEGIN
                INSERT  INTO dbo.KanbanEfficiency ( WorkcenterName, WorkTimeGroup, MOName, ProductName, Model, InputTime,
                                                    Rhythm, StandardQty, PlanQty, OutputQty, Rate, ZTRate,
                                                    ChangeModelCount, ChangeModelTime, ExceptionCount, ExceptionTime,
                                                    ExceptionDesc, ModifyDate )
                VALUES  ( @WorkcenterName, @WorkTimeGroup, '', '', '', '', 0, 0, 0, 0, 0, 0, @ChgModelTime, '', 0, '',
                          '', GETDATE() );
            END;
            ELSE
                IF ISNULL(@WorkcenterName, '') <> ''
                BEGIN
                    UPDATE  dbo.KanbanEfficiency
                    SET     WorkTimeGroup = @WorkTimeGroup, MOName = '', ProductName = '', ZTRate = 0, Model = '',
                            InputTime = '', Rhythm = 0, StandardQty = 0, PlanQty = 0, OutputQty = 0, Rate = 0,
                            ChangeModelCount = 0, ChangeModelTime = '', ExceptionCount = 0, ExceptionTime = '',
                            ExceptionDesc = '', ModifyDate = GETDATE()
                    WHERE   WorkcenterName = @WorkcenterName AND WorkTimeGroup = @WorkTimeGroup;
                END;
        END; 

        --SELECT  Page1, Page2, Page3, Page4
        --FROM    @TempPage; 	
        RETURN 0;
    END; 

    DECLARE @PChangeModelTime INT= 0;
    IF @WorkTimeGroup <> 'SMT'
    BEGIN 
        SELECT  @PChangeModelTime = CASE WHEN DiffTime >= 60 * 60 * 1000 THEN 60 * 60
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
    LEFT JOIN @TempSOChangeModel b ON b.MOId = a.MOId AND b.ProductId = a.ProductId AND b.WorkcenterId = a.WorkcenterId AND b.SideType = a.SideType
    WHERE   b.PPModelFlag = 0;

		-- 试产时间
    UPDATE  a
    SET     a.PPModelTime = ISNULL(b.ChangeModelTime, 0)
    FROM    @TempMasterInfo a
    INNER JOIN @TempSOChangeModel b ON b.MOId = a.MOId AND b.ProductId = a.ProductId AND b.WorkcenterId = a.WorkcenterId AND b.SideType = a.SideType
    WHERE   b.PPModelFlag = 1;

		-- 扣除转拉时间
    UPDATE  @TempMasterInfo
    SET     PureWorkTime = CASE WHEN WorkTime - ChangeModelTime * 1000 > 0 THEN WorkTime - ChangeModelTime * 1000
                                ELSE 0 -- WorkTime
                           END,
            ActChgModelTime = CASE WHEN WorkTime - ChangeModelTime * 1000 > 0 THEN ChangeModelTime * 1000
                                   ELSE WorkTime
                              END;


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

	-- 异常时间
    UPDATE  a
    SET     a.ExceptionTime = ISNULL(b.ExceptionTime, 0)
    FROM    @TempMasterInfo a
    LEFT JOIN (
                SELECT  MOName, WorkcenterName, SideType, SUM(ExceptionTime) ExceptionTime
                FROM    @TempExceptionTime
                GROUP BY MOName, WorkcenterName, SideType
              ) b ON b.MOName = a.MOName AND b.WorkcenterName = a.WorkcenterName AND b.SideType = a.SideType;


	-- 扣除转拉时间
    UPDATE  @TempMasterInfo
    SET     PureWorkTime = CASE WHEN WorkTime - ChangeModelTime * 1000 > 0 THEN WorkTime - ChangeModelTime * 1000
                                ELSE 0 -- WorkTime
                           END;  
	-- 扣除异常时间
    UPDATE  @TempMasterInfo
    SET     PureWorkTime = CASE WHEN PureWorkTime - ExceptionTime > 0 THEN PureWorkTime - ExceptionTime
                                ELSE 0
                           END; 

	-- 试产时间扣除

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

	----扣除转班时间，如果够扣就扣除15分钟，如果不够扣就扣当前已生产时间 add by wangrt 2021-06-05
	--DECLARE @CreateDate DATETIME 
	--SELECT TOP 1 @CreateDate = FirstCreateDate FROM @TempMasterInfo ORDER BY FirstCreateDate ASC

	--UPDATE @TempMasterInfo 
	--SET PureWorkTime = IIF(PureWorkTime>=900000,PureWorkTime-900000,0),
	--	WorkTime = IIF(WorkTime>=900000,WorkTime-900000,0)--,
	--	--StdWorkTime = IIF(StdWorkTime>=900000,StdWorkTime-900000,0)
	--WHERE FirstCreateDate = @CreateDate

    DECLARE @MOName VARCHAR(20)= '' ,
        @ProductName VARCHAR(30)= '' ,
        @PlanQty INT= 0 ,
        @StdQty INT= 0 ,
        @CurProductQty INT = 0 ,
        @OutputQty INT= 0 ,
        @WorkRate VARCHAR(20)= '' ,
        @Rate NUMERIC(18, 2)= 0 ,
        @InputTime VARCHAR(20)= '' ,
        @ActualWorkTime INT = 0 ,
        @Rhythm NUMERIC(18, 2)= 0 ,
        @ManualAddQty INT= 0 ,
        @SMTMachinePoint INT = 0;

    SELECT  @ActualWorkTime = SUM(PureWorkTime) / 1000
    FROM    @TempMasterInfo;

    --SELECT  @ManualAddQty = ISNULL(COUNT(*), 0)
    --FROM    @TempActualUpline
    --WHERE   DCStoveStationScanId LIKE 'ManualAdd%';

    SELECT  @SMTMachinePoint = SMTMachinePoint
    FROM    dbo.Workcenter (NOLOCK)
    WHERE   WorkcenterName = @WorkcenterName;

    SELECT  @InputTime = CASE WHEN CEILING(@ActualWorkTime / 60) >= 60
                              THEN CAST(FLOOR(@ActualWorkTime / ( 60 * 60 )) AS VARCHAR(30)) + '小时' + CAST(CEILING(( @ActualWorkTime % ( 60 * 60 ) ) / 60) AS VARCHAR(30)) + '分'
                              ELSE CAST(CEILING(@ActualWorkTime * 1.0 / 60) AS VARCHAR(30)) + '分钟'
                         END;

    INSERT  INTO @TempMOPlanOutput ( WorkcenterId, WorkcenterName, MOId, MOName, WorkTime, InputTime, ActChgModelTime,
                                     ActExceptionTime, ProductId, ProductName, Rhythm, Capacity, CreateDate, PlanQty,
                                     OutputQty )
            SELECT  a.WorkcenterId, a.WorkcenterName, a.MOId, a.MOName, a.WorkTime, a.PureWorkTime, ActChgModelTime,
                    ActExceptionTime, a.ProductId, a.ProductName, a.Rhythm, a.Capacity, b.CreateDate,
                    CASE WHEN a.PureWorkTime > 0 AND a.Capacity > 0
                         THEN CEILING(( a.PureWorkTime ) / ( ( 3600 * 1.0 / a.Capacity ) * 1000 ))
                         ELSE 0
                    END AS PlanQty, b.OutputQty
    --INTO    @TempMOPlanOutput
            FROM    @TempMasterInfo a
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

    SELECT  @OutputQty = SUM(OutputQty) - @ManualAddQty, @PlanQty = CASE WHEN SUM(PlanQty) > 0 THEN SUM(PlanQty)
                                                                         ELSE 1
                                                                    END,
            @Rate = CAST(CASE WHEN SUM(PlanQty) > 0 THEN ( SUM(OutputQty) - @ManualAddQty ) * 100.0 / SUM(PlanQty)
                              ELSE 0
                         END AS NUMERIC(18, 2))
    FROM    @TempMOPlanOutput;
   
    
    
    DECLARE @ExceptionDesc NVARCHAR(100)= '' ,
        @ExceptionTime INT= 0;
    SELECT TOP 1
            @ExceptionDesc = ExceptionDesc
    FROM    @TempExceptionTime
    ORDER BY CreateDate DESC; 

    SELECT  @ExceptionTime = SUM(ExceptionTime)
    FROM    @TempExceptionTime;

    SELECT  @ChgModelTime = COUNT(*)
    FROM    @TempSOChangeModel
    WHERE   ChangeModelTime > 0;

    DECLARE @ChangeModelTime INT = 0;
    SELECT  @ChangeModelTime = SUM(ISNULL(ChangeModelTime, 0)) --换算成秒
    FROM    @TempSOChangeModel;

    IF ISNULL(@ExceptionDesc, '') = ''
        SET @ExceptionDesc = '正常生产';
       
    IF ISNULL(@OutputQty, 0) = 0
        SET @ExceptionDesc = '计划停线';

    IF ISNULL(@ExceptionTime, 0) > 0
        SET @ExceptionDesc = '损耗' + CAST(@ExceptionTime / 60000 AS VARCHAR(30)) + '分钟';
    SET @ExceptionDesc = LEFT(@ExceptionDesc, 7);

    SELECT  a.WorkcenterId, COUNT(a.DCStoveStationScanId) NGQty
    INTO    #TempDCDefectScanSum
    FROM    #TempActualNG a
    GROUP BY a.WorkcenterId;

	
    INSERT  INTO @TempDisplay ( WorkcenterId, WorkcenterName, ProductName, WorkTime, ActChgModelTime, ActExceptionTime,
                                PlanQty, OutputQty, LineRate, PassRate )
            SELECT  a.WorkcenterId, a.WorkcenterName, '' AS ProductName,
                    CASE WHEN CEILING(SUM(WorkTime) / 60) >= 60
                         THEN CAST(FLOOR(SUM(WorkTime) / ( 60 * 60 )) AS VARCHAR(30)) + '小时' + CAST(CEILING(( SUM(WorkTime) % ( 60 * 60 ) ) / 60) AS VARCHAR(30)) + '分'
                         ELSE CAST(CEILING(SUM(WorkTime) / 60) AS VARCHAR(30)) + '分钟'
                    END AS WorkTime,
                    CASE WHEN CEILING(SUM(ActChgModelTime) / 60) >= 60
                         THEN CAST(FLOOR(SUM(ActChgModelTime) / ( 60 * 60 )) AS VARCHAR(30)) + '小时' + CAST(CEILING(( SUM(ActChgModelTime) % ( 60 * 60 ) ) / 60) AS VARCHAR(30)) + '分'
                         ELSE CAST(CEILING(SUM(ActChgModelTime) / 60) AS VARCHAR(30)) + '分钟'
                    END AS ActChgModelTime,
                    CASE WHEN CEILING(SUM(ActExceptionTime) / 60) >= 60
                         THEN CAST(FLOOR(SUM(ActExceptionTime) / ( 60 * 60 )) AS VARCHAR(30)) + '小时' + CAST(CEILING(( SUM(ActExceptionTime) % ( 60 * 60 ) ) / 60) AS VARCHAR(30)) + '分'
                         ELSE CAST(CEILING(SUM(ActExceptionTime) / 60) AS VARCHAR(30)) + '分钟'
                    END AS ActExceptionTime, SUM(PlanQty) PlanQty, SUM(OutputQty) OutputQty,
                    CAST(CASE WHEN SUM(PlanQty) > 0 THEN SUM(a.OutputQty) * 100.0 / SUM(a.PlanQty)
                              ELSE 0
                         END AS NUMERIC(18, 2)) AS LineRate,
                    CAST(CASE WHEN SUM(OutputQty) > 0
                              THEN ( SUM(a.OutputQty) - ISNULL(SUM(b.NGQty), 0) ) * 100.0 / SUM(a.OutputQty)
                              ELSE 0
                         END AS NUMERIC(18, 2)) AS PassRate
            FROM    @TempMOPlanOutput a
            LEFT JOIN #TempDCDefectScanSum b ON b.WorkcenterId = a.WorkcenterId
            GROUP BY a.WorkcenterId, a.WorkcenterName
            ORDER BY a.WorkcenterName ASC;
	
	-- 最后一个生产的品名
    UPDATE  a
    SET     a.ProductName = b.ProductName
    FROM    @TempDisplay a
    INNER JOIN (
                 SELECT  DISTINCT
                        a.WorkcenterId, a.ProductName
                 FROM   @TempMOPlanOutput a
                 WHERE  a.CreateDate = (
                                         SELECT MAX(b.CreateDate)
                                         FROM   @TempMOPlanOutput b
                                         WHERE  b.WorkcenterId = a.WorkcenterId
                                       )
               ) b ON b.WorkcenterId = a.WorkcenterId; 
	
    DECLARE @ztrate NVARCHAR(20) = '';
    SELECT  @ztrate = PassRate
    FROM    @TempDisplay
    WHERE   WorkcenterId = @WorkcenterId;


	/* 

		产线电子看板生产效率状态以微信的方式推送给相关人员，每天推送时间上午8：30开始，每间隔一小时推送一次。
		DIP推送人员：王俊松、晏富键、宁伟丽
		SMT推送人员：王俊松、杨勇军、周甜甜、彭波
	
		生产异常时推送微信信息给管理者。  
		DIP生产效率≦70%，≧95%时需要分析异常原因

		SMT生产效率≦70%，≧100%时需要分析异常原因
	
	*/

    
    DECLARE @SendMsg NVARCHAR(200)= '' ,
        @I_ReturnMessage NVARCHAR(200)= '';
    DECLARE @TempSendTime TABLE
        (
          SendTime DATETIME ,
          CurrTime DATETIME
        );

    INSERT  INTO @TempSendTime ( SendTime, CurrTime )
            SELECT  DATEADD(HOUR, 1, @WorkStartTime1), GETDATE()
            UNION ALL
            SELECT  DATEADD(HOUR, 2, @WorkStartTime1), GETDATE()
            UNION ALL
            SELECT  DATEADD(HOUR, 3, @WorkStartTime1), GETDATE()
            UNION ALL
            SELECT  DATEADD(HOUR, 4, @WorkStartTime1), GETDATE()
            UNION ALL
            SELECT  DATEADD(HOUR, 6, @WorkStartTime1), GETDATE()
            UNION ALL
            SELECT  DATEADD(HOUR, 7, @WorkStartTime1), GETDATE()
            UNION ALL
            SELECT  DATEADD(HOUR, 8, @WorkStartTime1), GETDATE()
            UNION ALL
            SELECT  DATEADD(HOUR, 9, @WorkStartTime1), GETDATE()
            UNION ALL
            SELECT  DATEADD(HOUR, 10, @WorkStartTime1), GETDATE();        
	

	--SELECT * ,  ABS(DATEDIFF(MINUTE, SendTime, CurrTime)) 
	
	--FROM  @TempSendTime
	 --上班一小时之后， 每小时发一次。
    IF (
         @Rate >= 105 OR @Rate <= 80
       ) AND EXISTS ( SELECT    *
                      FROM      @TempSendTime
                      WHERE     ABS(DATEDIFF(MINUTE, SendTime, CurrTime)) < 5 )
    BEGIN
        SET @SendMsg = 'SMT生产线：' + @WorkcenterName + '，当前效率为：' + CONVERT(NVARCHAR(20), @Rate) + '，请分析原因。'; 

		-- 推送生产效率消息
        DECLARE @OAUserName VARCHAR(1000)= '';
        SELECT  @OAUserName = ISNULL(@OAUserName, '') + TypeCodeItemeType + '|'
        FROM    dbo.TypeCodeItem
        WHERE   TypeCodeId = 'TPCX00000018';

        EXEC SendMsgToOADoMethod
            @I_ReturnMessage = @I_ReturnMessage ,
            @SendMsg = @SendMsg ,
            @UserName = @OAUserName; 

    END; 
	

	-- Add by Wang AL 2021.01.19 增加异常显示原因
    DECLARE @ExceptionDescDisplay NVARCHAR(MAX)= '';

    IF EXISTS ( SELECT  *
                FROM    @TempExceptionTime )
    BEGIN 
        SELECT TOP 1
                @ExceptionDescDisplay = ExceptionDesc
        FROM    @TempExceptionTime
        ORDER BY ExceptionEndTime DESC;
    END; 
    ELSE
    BEGIN      
        SELECT TOP 1
                @ExceptionDescDisplay = c.ExceptionDesc
        FROM    ExceptionEnter a ( NOLOCK )
        INNER JOIN @TempActualWorkTime t ON t.WorkcenterId = a.WorkcenterId AND a.createdate >= t.WorkStartTime AND a.createdate < t.WorkEndTime
        INNER JOIN dbo.ExceptionMobileEnter c ( NOLOCK ) ON c.ExceptionMobileEnterId = a.ExceptionMobileEnterId
        ORDER BY a.createdate DESC;

        IF ISNULL(@ExceptionDesc, '') = ''
            SELECT  @ExceptionDescDisplay = 'SMT车间生产看板';
    END; 


    DECLARE @ExceptionCount INT = 0;
    SELECT  @ExceptionCount = COUNT(1)
    FROM    @TempExceptionTime
    WHERE   ExceptionTime > 0;

    DECLARE @ExceptionTimeDesc NVARCHAR(20)= '';
    SET @ExceptionTimeDesc = IIF(@ExceptionTime >= 3600, CAST(@ExceptionTime / 3600000 AS NVARCHAR(10)) + '小时' + CAST(( @ExceptionTime % 3600000 ) / 60000 AS NVARCHAR(10)) + '分钟', CAST(@ExceptionTime / 60000 AS NVARCHAR(10)) + '分钟');
    SET @ExceptionTimeDesc = ISNULL(@ExceptionTimeDesc, '');


	 -- Add by Wang AL 2021.01.20 添加QMS停线原因显示
    DECLARE @LineStopNo VARCHAR(39)= '';
    DECLARE @AlarmReasonDesc NVARCHAR(300)= '';
    DECLARE @ExceptionDescQMS NVARCHAR(1000)= '';   

    IF EXISTS ( SELECT  *
                FROM    dbo.QMSLineStop a ( NOLOCK )
                INNER JOIN (
                             SELECT MIN(WorkStartTime) WorkStartTime, MAX(WorkEndTime) WorkEndTime
                             FROM   @TempActualWorkTime
                           ) b ON a.CreateDate >= b.WorkStartTime AND a.CreateDate <= b.WorkEndTime
                WHERE   WorkcenterName = @WorkcenterName AND AlarmType IN ( '21' ) )
    BEGIN 
        SELECT TOP 1
                @LineStopNo = LineStopNo, @AlarmReasonDesc = AlarmReasonDesc
        FROM    dbo.QMSLineStop a ( NOLOCK )
        INNER JOIN (
                     SELECT MIN(WorkStartTime) WorkStartTime, MAX(WorkEndTime) WorkEndTime
                     FROM   @TempActualWorkTime
                   ) b ON a.CreateDate >= b.WorkStartTime AND a.CreateDate <= b.WorkEndTime
        WHERE   WorkcenterName = @WorkcenterName AND AlarmType IN ( '21' )
        ORDER BY CreateDate DESC;

        SET @ExceptionDescQMS = 'QMS系统发起停线，原因：[' + ISNULL(@AlarmReasonDesc, '') + ']';
    END; 


    IF EXISTS ( SELECT  *
                FROM    dbo.QMSLineStop a ( NOLOCK )
                INNER JOIN (
                             SELECT MIN(WorkStartTime) WorkStartTime, MAX(WorkEndTime) WorkEndTime
                             FROM   @TempActualWorkTime
                           ) b ON a.CreateDate >= b.WorkStartTime AND a.CreateDate <= b.WorkEndTime
                WHERE   a.MOName = '00' + @MOName AND AlarmType IN ( '21' ) )
    BEGIN 
        SELECT TOP 1
                @LineStopNo = LineStopNo, @AlarmReasonDesc = AlarmReasonDesc
        FROM    dbo.QMSLineStop a ( NOLOCK )
        INNER JOIN (
                     SELECT MIN(WorkStartTime) WorkStartTime, MAX(WorkEndTime) WorkEndTime
                     FROM   @TempActualWorkTime
                   ) b ON a.CreateDate >= b.WorkStartTime AND a.CreateDate <= b.WorkEndTime
        WHERE   a.MOName = '00' + @MOName AND AlarmType IN ( '21' )
        ORDER BY CreateDate DESC;

        SET @ExceptionDescQMS = 'QMS系统发起停线，原因：[' + ISNULL(@AlarmReasonDesc, '') + ']';

    END; 

    /*IF ISNULL(@ExceptionDescQMS, '') <> ''
        SET @ExceptionDescDisplay = @ExceptionDescQMS;*/

	-- 体现昨天的绩效情况 
    DECLARE @LineBonus INT = 0;
    DECLARE @LastOutputQty INT = 0;
    DECLARE @LastStdPlanQty INT = 0;

    SELECT  @LineBonus = DayBonus, @LastOutputQty = OutputQty, @LastStdPlanQty = StdPlanQty
    FROM    dbo.DailyReport (NOLOCK)
    WHERE   ReportDate = DATEADD(DAY, -1, @NowDate) AND WorkcenterName = @WorkcenterName AND WorkType = @WorkTimeGroup
    OPTION  ( RECOMPILE );

	-- 按职位获取奖金
    DECLARE @PositionBonusA INT= 0;
    DECLARE @PositionBonusB INT= 0;
    DECLARE @PositionBonusC INT= 0;
    DECLARE @PositionBonusD INT= 0;
    DECLARE @StdLineBonus INT= 0;

    DECLARE @TempLineBouns TABLE
        (
          LineBonus VARCHAR(20) ,
          PositionName VARCHAR(20) ,
          PositionBonus VARCHAR(20)
        );

    IF ISNULL(@LineBonus, 0) <> 0
    BEGIN 
		-- 昨日有产出才显示昨日绩效
        IF ISNULL(@LastStdPlanQty, 0) > 0 AND ISNULL(@LastOutputQty, 0) > 0
        BEGIN 
            INSERT  INTO @TempLineBouns ( LineBonus, PositionName, PositionBonus )
                    SELECT  LineBonus, PositionName, PositionBonus
                    FROM    dbo.GetLineBonus(( @LastOutputQty * 1.0 / @LastStdPlanQty * 100 ), @WorkcenterName);
        END; 

        SELECT  @StdLineBonus = LineBonus, @PositionBonusA = PositionBonus
        FROM    @TempLineBouns
        WHERE   PositionName = '生产拉长'; 
        SELECT  @PositionBonusB = PositionBonus
        FROM    @TempLineBouns
        WHERE   PositionName = 'AI拉长'; 
        SELECT  @PositionBonusC = PositionBonus
        FROM    @TempLineBouns
        WHERE   PositionName = 'SMT工程师'; 
        SELECT  @PositionBonusD = PositionBonus
        FROM    @TempLineBouns
        WHERE   PositionName = 'AI工程师'; 

		-- 计算转线奖金  
        SET @PositionBonusA = @PositionBonusA + ( ABS(@LineBonus) - ABS(@StdLineBonus) );

    END; 

    INSERT  INTO @TempPage ( Page1, Page2, Page3, Page4 )
    VALUES  ( '线体', @WorkcenterName, '机型', @ProductName );
    INSERT  INTO @TempPage ( Page1, Page2, Page3, Page4 )
    VALUES  ( '标产', CAST(@StdQty AS VARCHAR(30)), '投入', @InputTime );
    INSERT  INTO @TempPage ( Page1, Page2, Page3, Page4 )
    VALUES  ( '产出', CONVERT(NVARCHAR(20), @OutputQty), '效率', CONVERT(VARCHAR(50), @Rate) + '%' );
    INSERT  INTO @TempPage ( Page1, Page2, Page3, Page4 )
    VALUES  ( '转拉', CAST(@ChgModelTime AS VARCHAR(30)) + '次', '昨日绩效', ISNULL(@LineBonus, 0) );  -- @ExceptionDesc
    INSERT  INTO @TempPage ( Page1, Page2, Page3, Page4 )
    VALUES  ( '生产拉长', @PositionBonusA, 'AI拉长', @PositionBonusB );
    INSERT  INTO @TempPage ( Page1, Page2, Page3, Page4 )
    VALUES  ( 'SMT工程师', CONVERT(NVARCHAR(10), @PositionBonusC), 'AI工程师', @PositionBonusD );
    INSERT  INTO @TempPage ( Page1, Page2, Page3, Page4 )
    VALUES  ( '异常', ISNULL(@ExceptionDescDisplay, ''), '', '' );

    --SELECT  Page1, Page2, Page3, Page4
    --FROM    @TempPage; 	

    IF EXISTS ( SELECT  ars.role_desc
                FROM    sys.dm_hadr_availability_replica_states ars
                INNER JOIN sys.availability_groups ag ON ars.group_id = ag.group_id
                WHERE   ars.is_local = 1 AND ars.role_desc = 'PRIMARY' )
    BEGIN
        IF NOT EXISTS ( SELECT  1
                        FROM    dbo.KanbanEfficiency
                        WHERE   WorkcenterName = @WorkcenterName AND WorkTimeGroup = @WorkTimeGroup ) AND ISNULL(@WorkcenterName,
                                                                                                        '') <> ''
        BEGIN
            INSERT  INTO dbo.KanbanEfficiency ( WorkcenterName, WorkTimeGroup, MOName, ProductName, Model, InputTime,
                                                Rhythm, StandardQty, PlanQty, OutputQty, Rate, ZTRate, ChangeModelCount,
                                                ChangeModelTime, ExceptionCount, ExceptionTime, ExceptionDesc,
                                                ModifyDate )
            VALUES  ( @WorkcenterName, @WorkTimeGroup, @MOName, @ProductName, '', @InputTime, @Rhythm, @StdQty, @PlanQty,
                      @OutputQty, @Rate, TRY_CONVERT(DECIMAL(18, 2), @ztrate), @ChgModelTime, @ChangeModelTime,
                      @ExceptionCount, @ExceptionTimeDesc, @ExceptionDescDisplay, GETDATE() );
        END;
        ELSE
            IF ISNULL(@WorkcenterName, '') <> ''
            BEGIN
                UPDATE  dbo.KanbanEfficiency
                SET     WorkTimeGroup = @WorkTimeGroup, MOName = @MOName, ProductName = @ProductName,
                        ZTRate = TRY_CONVERT(DECIMAL(18, 2), @ztrate), Model = '', InputTime = @InputTime,
                        Rhythm = @Rhythm, StandardQty = @StdQty, PlanQty = @PlanQty, OutputQty = @OutputQty,
                        Rate = @Rate, ChangeModelCount = @ChgModelTime, ChangeModelTime = @ChangeModelTime,
                        ExceptionCount = @ExceptionCount, ExceptionTime = @ExceptionTimeDesc,
                        ExceptionDesc = @ExceptionDescDisplay, ModifyDate = GETDATE()
                WHERE   WorkcenterName = @WorkcenterName AND WorkTimeGroup = @WorkTimeGroup;
            END;
    END; 



    RETURN  0;
END;



