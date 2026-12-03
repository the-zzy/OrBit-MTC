CREATE PROCEDURE [dbo].[ConvertMOAndQCResultDoMethod]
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
    @I_Parameter NVARCHAR(100) = '' ,       --插件参数

--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @MOName NVARCHAR(20) = '' ,
    @StartTime DATE = NULL ,
    @EndTime DATE = NULL ,
    @WorkCenterName NVARCHAR(20) = '' ,
    @SoName NVARCHAR(50) = '' ,
    @Side NVARCHAR(10) = ''
AS
BEGIN 
    SET NOCOUNT ON; 
    DECLARE @Moid CHAR(12)= '';  
    SET @EndTime = DATEADD(DAY, 1, @StartTime); 

    IF ISNULL(@MOName, '') = '' AND ISNULL(@SoName, '') = '' AND ISNULL(@Side, '') = '' AND ISNULL(@WorkCenterName, '') = '' AND ISNULL(@StartTime,
                                                                                                        '') = '' AND ISNULL(@EndTime,
                                                                                                        '') = ''
    BEGIN  
        SET @I_ReturnMessage = '请输入查询条件！';
        RETURN -1; 
    END; 

    IF ISNULL(@MOName, '') <> ''
    BEGIN 
        IF LEFT(@MOName, 2) <> '00'
        BEGIN 
            SET @MOName = '00' + @MOName;
        END; 
    END;   

    CREATE TABLE #FilterData
        (
          MoId CHAR(12) ,
          NewMoId CHAR(12) ,
          Side NVARCHAR(10) ,
          WorkCenterName NVARCHAR(50) ,
          CreateDate DATETIME ,
        -- MachineNumber NVARCHAR(50) ,
          WorkCenterId CHAR(12)
        );  
	CREATE TABLE #ResultData 
        (
          MoId CHAR(12) ,
          NewMoId CHAR(12) ,
          Side NVARCHAR(10) ,
          WorkCenterName NVARCHAR(50) ,
          CreateDate DATETIME , 
          WorkCenterId CHAR(12),
		  InsResult NVARCHAR(10)
        );  


	-- 改为使用参数化查询
    DECLARE @Params NVARCHAR(500) = N'@Moid CHAR(12), @Side NVARCHAR(10), @WorkCenterName NVARCHAR(20), @SoName NVARCHAR(50), @StartTime DATETIME, @EndTime DATETIME';
    DECLARE @SelectStr NVARCHAR(MAX) = 'SELECT A.MOId,A.NewMOId,A.Side,W.WorkcenterName,MAX(A.CreateDate) CreateDate,W.WorkCenterId  
	FROM dbo.SMTConvertRecord A WITH(NOLOCK)
	INNER JOIN Workcenter_Machine M WITH(NOLOCK) ON A.MachineNumber = M.MachineNumber
	INNER JOIN Workcenter W WITH(NOLOCK) ON W.WorkcenterId = M.WorkcenterId
	INNER JOIN mo ON MO.MOId = A.NewMOId WHERE 1=1 ';

    IF ISNULL(@MOName, '') <> ''
    BEGIN  
        SELECT  @Moid = MOId
        FROM    MO WITH ( NOLOCK )
        WHERE   MOName = @MOName;
        SET @SelectStr += ' AND A.NewMOId = @Moid';
    END;
    IF ISNULL(@Side, '') <> ''
    BEGIN  
        SET @SelectStr += ' AND A.side = @Side';
    END; 
    IF ISNULL(@WorkCenterName, '') <> ''
    BEGIN  
        SET @SelectStr += ' AND W.WorkcenterName=@WorkCenterName';
    END; 
    IF ISNULL(@SoName, '') <> ''
    BEGIN  
        SET @SelectStr += ' AND mo.SOName=@SoName';
    END;
    IF ISNULL(@StartTime, '') <> ''
    BEGIN  
        SET @SelectStr += ' AND A.CreateDate>=@StartTime'; 
    END;
    IF ISNULL(@EndTime, '') <> ''
    BEGIN  
        SET @SelectStr += ' AND A.CreateDate<@EndTime'; 
    END; 
    SET @SelectStr += ' GROUP BY A.MOId,A.NewMOId,A.Side,W.WorkcenterName,W.WorkCenterId  '; 

    INSERT  INTO #FilterData ( MoId, NewMoId, Side, WorkCenterName, CreateDate, WorkCenterId )
            EXEC sp_executesql
                @SelectStr ,
                @Params ,
                @Moid ,
                @Side ,
                @WorkCenterName ,
                @SoName ,
                @StartTime ,
                @EndTime;


   

	--查询所有有关转线的新旧工单
	;
    WITH    MoInfo
              AS (
                   SELECT   MoId
                   FROM     #FilterData
                   UNION
                   SELECT   NewMoId
                   FROM     #FilterData
                 )
        SELECT  MO.MOId, ProductId, MOName, SOName
        INTO    #All_MO
        FROM    MoInfo
        INNER JOIN dbo.MO ON MO.MOId = MoInfo.MoId;

	--筛选获取Product
    SELECT  a.ProductId, p.prdname
    INTO    #All_Prod
    FROM    (
              SELECT    ProductId
              FROM      #All_MO
              GROUP BY  ProductId
            ) a
    INNER JOIN dbo.Product p ON p.ProductId = a.ProductId;



    IF ISNULL(@MOName, '') = '' AND ISNULL(@SoName, '') = '' AND ISNULL(@Side, '') = '' AND ISNULL(@WorkCenterName, '') = ''
    BEGIN 

        
        WITH    SortedOne
                  AS (
                       -- 按时间降序排列表的记录
					SELECT  MoId, NewMoId, Side, WorkCenterName, CreateDate, WorkCenterId,
							ROW_NUMBER() OVER ( ORDER BY CreateDate DESC ) AS RowNum
					FROM    #FilterData
                     ),
                TwoLatest
                  AS (
                       -- 获取表的最新记录
					SELECT  MOId, WorkcenterId, MAX(InsDate) AS LatestDATEB
					FROM    QC_FAI_Ins
					WHERE   InsResult = 'PASS'
					GROUP BY MOId, WorkcenterId
                     ),
                GroupedOne
                  AS (
				    SELECT o1.MoId, o1.NewMoId, o1.Side, o1.WorkCenterName, o1.CreateDate, o1.WorkCenterId, o1.RowNum,
        SUM(CASE WHEN o1.NewMoId != o2.NewMoId OR o1.WorkCenterId != o2.WorkCenterId THEN 1 ELSE 0 END) AS GroupID
    FROM SortedOne o1
    LEFT JOIN SortedOne o2 ON o1.RowNum = o2.RowNum + 1
    GROUP BY o1.MoId, o1.NewMoId, o1.Side, o1.WorkCenterName, o1.CreateDate, o1.WorkCenterId, o1.RowNum 
                     ),
                MarkedOne
                  AS (
                       -- 标记每条记录的结果
					SELECT  a.MoId, a.NewMoId, a.Side, a.WorkCenterName, a.CreateDate, a.WorkCenterId,
							CASE WHEN t.LatestDATEB IS NULL THEN '无'
								 WHEN a.CreateDate > t.LatestDATEB THEN '无'
								  WHEN a.CreateDate  <= t.LatestDATEB AND 
                 g.GroupID = 0 THEN '有'
            ELSE '无'
							END AS InsResult
					FROM    SortedOne a
					LEFT JOIN TwoLatest t ON a.NewMoId = t.MOId AND a.WorkCenterId = t.WorkcenterId
					LEFT JOIN GroupedOne g ON a.RowNum = g.RowNum
                     )
					INSERT  INTO #ResultData ( MoId, NewMoId, Side, WorkCenterName, CreateDate, WorkCenterId, InsResult ) 
					-- 最终结果按时间降序排列
							SELECT  a.MoId, a.NewMoId, a.Side, a.WorkCenterName, a.CreateDate, a.WorkCenterId, InsResult
							FROM    MarkedOne a
							ORDER BY CreateDate DESC;
    END; 
    ELSE
    BEGIN  
        WITH    QC_PassInfo
                  AS (
                       SELECT   MOId, InsDate, WorkcenterId
                       FROM     (
                                  SELECT    ROW_NUMBER() OVER ( PARTITION BY MOId, WorkcenterId ORDER BY InsDate DESC ) RowNo,
                                            MOId, InsDate, WorkcenterId
                                  FROM      QC_FAI_Ins
                                  WHERE     InsResult = 'PASS'
                                ) a
                       WHERE    RowNo = 1
                     )
					 
		INSERT INTO #ResultData ( MoId, NewMoId, Side, WorkCenterName, CreateDate, WorkCenterId, InsResult ) 
            SELECT  f.MoId, NewMoId, Side, WorkCenterName, CreateDate, f.WorkCenterId,
                    CASE WHEN q.MOId IS NOT NULL THEN '有'
                         ELSE '无'
                    END InsResult 
            FROM    #FilterData f
            LEFT JOIN QC_PassInfo q ON q.MOId = f.MoId AND q.WorkcenterId = f.WorkCenterId; 
    END; 
 
	--返回结果
    SELECT  s.CreateDate '转工单时间', RIGHT(mo.MOName, LEN(mo.MOName) - 2) '旧工单', P.prdname '旧机型', n.SOName '新订单',
            r.prdname '转线后机型', RIGHT(n.MOName, LEN(n.MOName) - 2) '转线后工单', s.WorkCenterName, s.Side,
            InsResult '对应首件检验单结果'
    FROM    #ResultData s
    INNER JOIN #All_MO mo ON mo.MOId = s.MoId
    INNER JOIN #All_MO n ON n.MOId = s.NewMoId
    INNER JOIN #All_Prod r ON r.ProductId = n.ProductId
    INNER JOIN #All_Prod P ON P.ProductId = mo.ProductId
    ORDER BY s.CreateDate;  

END; 
