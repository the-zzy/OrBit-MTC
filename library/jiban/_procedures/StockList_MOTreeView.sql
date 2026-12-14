
-- =============================================
-- Author:		<HUALEI02>
-- Create date: <05 27 2020  9:54AM>
-- Description:	为StockList_MO创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StockList_MOTreeView]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = ''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	
    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  StockList_MO.StockList_MOId, StockList_MO.MOId, MO.MOERPStatus, MO.MOName,
                REPLACE(StockList_MO.BoardFace, '面', '') AS BoardFace, Product.prdname, Product.ProductDescription,
                CONVERT(FLOAT, MO.MOQtyRequired) AS MOQtyRequired, Workcenter.WorkcenterId,
                WorkcenterName + ' ' + WorkcenterDescription AS ProductWorkcenterName, Sequence AS CTypeSequence,
                ATypeSequence
        FROM    StockList_MO
        LEFT JOIN MaterialIssuanceMO ON MaterialIssuanceMO.MOId = StockList_MO.MOId AND MaterialIssuanceMO.BoardFace = StockList_MO.BoardFace
        INNER JOIN MO ON MO.MOId = StockList_MO.MOId
        INNER JOIN Product ON Product.ProductId = MO.ProductId
		--inner join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
        LEFT JOIN dbo.Workcenter ON dbo.StockList_MO.WorkcenterID = Workcenter.WorkcenterId
        WHERE   StockList_MOId = @I_PKId; 
        RETURN 0;
    END;
			
	--向前台返回所有的数据时执行
	--SELECT
	--	DISTINCT
	--	StockList_MO.StockList_MOId,
	--	StockList_MO.MOId,
	--	MO.MOERPStatus,
	--	MO.MOName,
	--	replace(StockList_MO.BoardFace,'面','') as BoardFace,
	--	ProductRoot.ProductName,
	--	Product.ProductDescription,
	--	Convert(float,MO.MOQtyRequired) as MOQtyRequired,
	--	Workcenter.WorkCenterId,
	--	WorkcenterName + ' ' +WorkcenterDescription	  AS ProductWorkcenterName,
	--	Sequence AS CTypeSequence,
	--	ATypeSequence,
	--	case IsNull(MaterialIssuanceMO.MaterialIssuanceId,'')
	--	When '' then '未生成发料单'
	--	Else '已生成发料单' End as '发料单状态',
	--	case IsNull(MaterialIssuanceMO.MaterialIssuanceId,'')
	--	when''THEN '[RowColor:X4Z]'
	--	ELSE '[RowColor:XDZ]'end as ColorControlId 
	--FROM   StockList_MO
	--Left join MaterialIssuanceMO on MaterialIssuanceMO.MOId = StockList_MO.MOId and MaterialIssuanceMO.BoardFace = StockList_MO.BoardFace
	--inner join MO on MO.MOId=StockList_MO.MOId
	--inner join Product on Product.ProductId=MO.ProductId
	--inner join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
	--LEFT join dbo.Workcenter on dbo.StockList_MO.WorkcenterID = Workcenter.WorkcenterID
	--where 
	--	StockList_MO.StockListId=@I_ParentPKId 

	----------------------------------------------------------------------------
	-- 备料单ID 变量
    DECLARE @StockListId CHAR(12) = '';

    DECLARE @RowId INT = 1;
    DECLARE @Rows INT = 0;

    DECLARE @T_RowId INT = 1;
    DECLARE @T_Rows INT = 0;
		--工单id、发料单id、状态
    DECLARE @MOId CHAR(12) = '';
    DECLARE @MaterialIssuanceID CHAR(12) = '';
    DECLARE @StatesC NVARCHAR(200) = '';
    DECLARE @StatesA NVARCHAR(200) = '';
		--
    DECLARE @WorkcenterName CHAR(10) = '';
    DECLARE @WorkcenterId CHAR(12) = '';
    DECLARE @Sequence CHAR(10) = '';
    DECLARE @ATypeSequence CHAR(10) = '';
    DECLARE @MOName NVARCHAR(50) = '';

    DECLARE @StockList_MO TABLE
        (
          ID INT IDENTITY(1, 1) ,
          MOId CHAR(12) ,
          WorkcenterId CHAR(12) ,
          Sequence CHAR(10) ,
          ATypeSequence CHAR(10) ,
          DocType NVARCHAR(10)
        );

    DECLARE @AllMatIssu TABLE
        (
          ID INT IDENTITY(1, 1) ,
          MaterialIssuanceID CHAR(12) ,
          StockListd CHAR(12)
        );

    DECLARE @MatIssu TABLE
        (
          MaterialIssuanceID CHAR(12) ,
          MOId CHAR(12)
        );

    DECLARE @MO_Temp TABLE
        (
          MOId CHAR(12) ,
          MOName NVARCHAR(50) ,
          StatesA NVARCHAR(MAX) ,
          StatesC NVARCHAR(MAX)
        );

    DECLARE @MO_Temp1 TABLE
        (
          MOId CHAR(12) ,
          MOName NVARCHAR(50) ,
          StatesA NVARCHAR(MAX) ,
          StatesC NVARCHAR(MAX)
        );

    DECLARE @MO_Temp2 TABLE
        (
          MOId CHAR(12) ,
          MOName NVARCHAR(50) ,
          StatesA NVARCHAR(MAX) ,
          StatesC NVARCHAR(MAX)
        );

		-- 获取备料单所有工单
    INSERT  INTO @StockList_MO ( MOId, WorkcenterId, Sequence, ATypeSequence, DocType )
            SELECT DISTINCT
                    MOId, WorkcenterID, Sequence, ATypeSequence, '正式单据'
            FROM    dbo.StockList_MO
            WHERE   StockListId = @I_ParentPKId
            --UNION ALL
            --SELECT DISTINCT
            --        MOId, WorkcenterId, Sequence, ATypeSequence, '模拟单据'
            --FROM    dbo.StockList_SMT
            --WHERE   StockListId = @I_ParentPKId;

  

		-- 统计工单行数
    SET @T_Rows = 0; 
    SET @T_RowId = 1;

    SELECT  @T_Rows = COUNT(ID)
    FROM    @StockList_MO;

		-- 查找备料单所有发料单
    INSERT  INTO @AllMatIssu ( MaterialIssuanceID, StockListd )
            SELECT DISTINCT
                    MaterialIssuance.MaterialIssuanceID, MaterialIssuance.StockListId
            FROM    dbo.MaterialIssuance
            INNER JOIN dbo.MaterialIssuanceMO ON MaterialIssuanceMO.MaterialIssuanceId = MaterialIssuance.MaterialIssuanceID
            WHERE   StockListId = @I_ParentPKId AND EXISTS ( SELECT 1
                                                             FROM   @StockList_MO AS TA
                                                             WHERE  TA.MOId = MaterialIssuanceMO.MOId );

 
		-- 获取工单行数
    SET @Rows = 0;

    SELECT  @Rows = COUNT(ID)
    FROM    @AllMatIssu;

    SET @RowId = 1;

    WHILE @T_RowId <= @T_Rows
    BEGIN
        SET @MOId = '';
        SET @WorkcenterId = '';
        SET @Sequence = '';
        SET @ATypeSequence = '';

        SELECT  @MOId = MOId, @WorkcenterId = TA.WorkcenterId, @Sequence = TA.Sequence,
                @ATypeSequence = TA.ATypeSequence
        FROM    @StockList_MO AS TA
        WHERE   TA.ID = @T_RowId;

        SET @WorkcenterName = '';

        SELECT  @WorkcenterName = dbo.Workcenter.WorkcenterName
        FROM    dbo.Workcenter
        WHERE   WorkcenterId = @WorkcenterId;

			-- 获取工单
        SET @MOName = '';

        SELECT  @MOName = MO.MOName
        FROM    dbo.MO
        WHERE   MOId = @MOId;
		 
			 -- 线体是S开头的
        IF ISNULL(LEFT(@WorkcenterName, 1), '') = 'S'
        BEGIN
			 
            IF EXISTS ( SELECT  1
                        FROM    dbo.MaterialIssuance
                        INNER JOIN @AllMatIssu AS TA ON TA.MaterialIssuanceID = MaterialIssuance.MaterialIssuanceID
                        INNER JOIN (
                                     SELECT DISTINCT
                                            MaterialIssuanceMO.MaterialIssuanceId
                                     FROM   dbo.MaterialIssuanceMO
                                     WHERE  MOId = @MOId
                                   ) AS TC ON TC.MaterialIssuanceId = TA.MaterialIssuanceID
                        WHERE   MaterialIssuance.Sequence = @Sequence AND ToWorkcenterId = @WorkcenterId )
            BEGIN
                SET @StatesC = '【' + LTRIM(RTRIM(@WorkcenterName)) + '】生成C类发料单';

                INSERT  INTO @MO_Temp ( MOId, MOName, StatesC )
                        SELECT  @MOId AS MOId, @MOName AS MOName,
                                @StatesC + '/' + LTRIM(RTRIM(MaterialIssuance.MaterialIssuanceNO)) AS StatesC
                        FROM    dbo.MaterialIssuance
                        INNER JOIN @AllMatIssu AS TA ON TA.MaterialIssuanceID = MaterialIssuance.MaterialIssuanceID
                        INNER JOIN (
                                     SELECT DISTINCT
                                            MaterialIssuanceMO.MaterialIssuanceId
                                     FROM   dbo.MaterialIssuanceMO
                                     WHERE  MOId = @MOId
                                   ) AS TC ON TC.MaterialIssuanceId = TA.MaterialIssuanceID
                        WHERE   MaterialIssuance.Sequence = @Sequence AND ToWorkcenterId = @WorkcenterId;

            END;

            IF NOT EXISTS ( SELECT  1
                            FROM    dbo.MaterialIssuance
                            INNER JOIN @AllMatIssu AS TA ON TA.MaterialIssuanceID = MaterialIssuance.MaterialIssuanceID
                            INNER JOIN (
                                         SELECT DISTINCT
                                                MaterialIssuanceMO.MaterialIssuanceId
                                         FROM   dbo.MaterialIssuanceMO
                                         WHERE  MOId = @MOId
                                       ) AS TC ON TC.MaterialIssuanceId = TA.MaterialIssuanceID
                            WHERE   MaterialIssuance.Sequence = @Sequence AND ToWorkcenterId = @WorkcenterId )
            BEGIN
                SET @StatesC = '【' + LTRIM(RTRIM(@WorkcenterName)) + '】未生成C类发料单';

                INSERT  INTO @MO_Temp ( MOId, MOName, StatesC )
                        SELECT  @MOId AS MOId, @MOName AS MOName,
                                @StatesC + '/' + LTRIM(RTRIM(MaterialIssuance.MaterialIssuanceNO)) AS StatesC
                        FROM    dbo.MaterialIssuance
                        INNER JOIN @AllMatIssu AS TA ON TA.MaterialIssuanceID = MaterialIssuance.MaterialIssuanceID
                        INNER JOIN (
                                     SELECT DISTINCT
                                            MaterialIssuanceMO.MaterialIssuanceId
                                     FROM   dbo.MaterialIssuanceMO
                                     WHERE  MOId = @MOId
                                   ) AS TC ON TC.MaterialIssuanceId = TA.MaterialIssuanceID
                        WHERE   MaterialIssuance.Sequence = @Sequence AND ToWorkcenterId = @WorkcenterId;
            END;


            IF EXISTS ( SELECT  1
                        FROM    dbo.MaterialIssuance
                        INNER JOIN @AllMatIssu AS TA ON TA.MaterialIssuanceID = MaterialIssuance.MaterialIssuanceID
                        INNER JOIN (
                                     SELECT DISTINCT
                                            MaterialIssuanceMO.MaterialIssuanceId
                                     FROM   dbo.MaterialIssuanceMO
                                     WHERE  MOId = @MOId
                                   ) AS TC ON TC.MaterialIssuanceId = TA.MaterialIssuanceID
                        WHERE   MaterialIssuance.ATypeSequence = @ATypeSequence AND ToWorkcenterId = @WorkcenterId )
            BEGIN
                SET @StatesA = '【' + LTRIM(RTRIM(@WorkcenterName)) + '】生成A类发料单';

                INSERT  INTO @MO_Temp ( MOId, MOName, StatesA )
                        SELECT  @MOId AS MOId, @MOName AS MOName,
                                @StatesA + '/' + LTRIM(RTRIM(MaterialIssuance.MaterialIssuanceNO)) AS StatesA
                        FROM    dbo.MaterialIssuance
                        INNER JOIN @AllMatIssu AS TA ON TA.MaterialIssuanceID = MaterialIssuance.MaterialIssuanceID
                        INNER JOIN (
                                     SELECT DISTINCT
                                            MaterialIssuanceMO.MaterialIssuanceId
                                     FROM   dbo.MaterialIssuanceMO
                                     WHERE  MOId = @MOId
                                   ) AS TC ON TC.MaterialIssuanceId = TA.MaterialIssuanceID
                        WHERE   MaterialIssuance.ATypeSequence = @ATypeSequence AND ToWorkcenterId = @WorkcenterId;
            END;

            IF NOT EXISTS ( SELECT  1
                            FROM    dbo.MaterialIssuance
                            INNER JOIN @AllMatIssu AS TA ON TA.MaterialIssuanceID = MaterialIssuance.MaterialIssuanceID
                            INNER JOIN (
                                         SELECT DISTINCT
                                                MaterialIssuanceMO.MaterialIssuanceId
                                         FROM   dbo.MaterialIssuanceMO
                                         WHERE  MOId = @MOId
                                       ) AS TC ON TC.MaterialIssuanceId = TA.MaterialIssuanceID
                            WHERE   MaterialIssuance.ATypeSequence = @ATypeSequence AND ToWorkcenterId = @WorkcenterId )
            BEGIN
                SET @StatesA = '【' + LTRIM(RTRIM(@WorkcenterName)) + '】未生成A类发料单';

                INSERT  INTO @MO_Temp ( MOId, MOName, StatesA )
                        SELECT  @MOId AS MOId, @MOName AS MOName,
                                @StatesA + '/' + LTRIM(RTRIM(MaterialIssuance.MaterialIssuanceNO)) AS StatesA
                        FROM    dbo.MaterialIssuance
                        INNER JOIN @AllMatIssu AS TA ON TA.MaterialIssuanceID = MaterialIssuance.MaterialIssuanceID
                        INNER JOIN (
                                     SELECT DISTINCT
                                            MaterialIssuanceMO.MaterialIssuanceId
                                     FROM   dbo.MaterialIssuanceMO
                                     WHERE  MOId = @MOId
                                   ) AS TC ON TC.MaterialIssuanceId = TA.MaterialIssuanceID
                        WHERE   MaterialIssuance.ATypeSequence = @ATypeSequence AND ToWorkcenterId = @WorkcenterId;
            END;
        END;
         
			 -- DIP 、 AI
        IF ISNULL(LEFT(@WorkcenterName, 1), '') = 'D' 
        	OR ISNULL(LEFT(@WorkcenterName, 1), '') = 'A' 
        	OR ISNULL(LEFT(@WorkcenterName,1), '') = 'C'
        	OR ISNULL(LEFT(@WorkcenterName, 1), '') = 'V'
        BEGIN
            IF EXISTS ( SELECT  1
                        FROM    dbo.MaterialIssuance
                        INNER JOIN @AllMatIssu AS TA ON TA.MaterialIssuanceID = MaterialIssuance.MaterialIssuanceID
                        INNER JOIN (
                                     SELECT DISTINCT
                                            MaterialIssuanceMO.MaterialIssuanceId
                                     FROM   dbo.MaterialIssuanceMO
                                     WHERE  MOId = @MOId
                                   ) AS TC ON TC.MaterialIssuanceId = TA.MaterialIssuanceID
                        WHERE   MaterialIssuance.ATypeSequence = @ATypeSequence AND ToWorkcenterId = @WorkcenterId )
            BEGIN
                SET @StatesA = '【' + LTRIM(RTRIM(@WorkcenterName)) + '】生成A类发料单';

                INSERT  INTO @MO_Temp ( MOId, MOName, StatesA )
                        SELECT  @MOId AS MOId, @MOName AS MOName,
                                @StatesA + '/' + LTRIM(RTRIM(MaterialIssuance.MaterialIssuanceNO)) AS StatesA
                        FROM    dbo.MaterialIssuance
                        INNER JOIN @AllMatIssu AS TA ON TA.MaterialIssuanceID = MaterialIssuance.MaterialIssuanceID
INNER JOIN (
                                     SELECT DISTINCT
                                            MaterialIssuanceMO.MaterialIssuanceId
                                     FROM   dbo.MaterialIssuanceMO
                                     WHERE  MOId = @MOId
                                   ) AS TC ON TC.MaterialIssuanceId = TA.MaterialIssuanceID
                        WHERE   MaterialIssuance.ATypeSequence = @ATypeSequence AND ToWorkcenterId = @WorkcenterId;
            END;

            IF NOT EXISTS ( SELECT  1
                            FROM    dbo.MaterialIssuance
                            INNER JOIN @AllMatIssu AS TA ON TA.MaterialIssuanceID = MaterialIssuance.MaterialIssuanceID
                            INNER JOIN (
                                         SELECT DISTINCT
                                                MaterialIssuanceMO.MaterialIssuanceId
                                         FROM   dbo.MaterialIssuanceMO
                                         WHERE  MOId = @MOId
                                       ) AS TC ON TC.MaterialIssuanceId = TA.MaterialIssuanceID
                            WHERE   MaterialIssuance.ATypeSequence = @ATypeSequence AND ToWorkcenterId = @WorkcenterId )
            BEGIN
                SET @StatesA = '【' + LTRIM(RTRIM(@WorkcenterName)) + '】未生成A类发料单';

                INSERT  INTO @MO_Temp ( MOId, MOName, StatesA )
                        SELECT  @MOId AS MOId, @MOName AS MOName,
                                @StatesA + '/' + LTRIM(RTRIM(MaterialIssuance.MaterialIssuanceNO)) AS StatesA
                        FROM    dbo.MaterialIssuance
                        INNER JOIN @AllMatIssu AS TA ON TA.MaterialIssuanceID = MaterialIssuance.MaterialIssuanceID
                        INNER JOIN (
                                     SELECT DISTINCT
                                            MaterialIssuanceMO.MaterialIssuanceId
                                     FROM   dbo.MaterialIssuanceMO
                                     WHERE  MOId = @MOId
                                   ) AS TC ON TC.MaterialIssuanceId = TA.MaterialIssuanceID
                        WHERE   MaterialIssuance.ATypeSequence = @ATypeSequence AND ToWorkcenterId = @WorkcenterId;
            END;
        END;
 
        SET @T_RowId = @T_RowId + 1;
    END;


		-- 去重复
    INSERT  INTO @MO_Temp1 ( MOId, MOName, StatesA, StatesC )
            SELECT DISTINCT
                    MOId, MOName, StatesA, StatesC
            FROM    @MO_Temp;
	 
    INSERT  INTO @MO_Temp2 ( MOId, MOName, StatesA, StatesC )
            SELECT  MOId, MOName, STUFF((
                                          SELECT    ';' + TA.StatesA
                                          FROM      @MO_Temp1 AS TA
                                          WHERE     TA.MOId = MOTemp.MOId
                                        FOR
                                          XML PATH('')
                                        ), 1, 1, '') AS StatesA, STUFF((
                                                                         SELECT ';' + TA.StatesC
                                                                         FROM   @MO_Temp1 AS TA
                                                                         WHERE  TA.MOId = MOTemp.MOId
                                                                       FOR
                                                                         XML PATH('')
                                                                       ), 1, 1, '') AS StatesC
            FROM    @MO_Temp1 AS MOTemp
            GROUP BY MOTemp.MOId, MOTemp.MOName;


	--SELECT 
	--   StockList_MOId,
	--   MO.MOId,
	--   MOERPStatus,
	--   MO.MOName,
	--   replace(SLMO.BoardFace,'面','') as BoardFace,
	--	ProductRoot.ProductName,
	--	Product.ProductDescription,
	--	Convert(float,MO.MOQtyRequired) as MOQtyRequired,
	--	Workcenter.WorkcenterName +''+WorkcenterDescription AS WorkcenterName,
	--	SLMO.Sequence AS CTypeSequence,
	--	SLMO.ATypeSequence,
	--	MOT.StatesA as 'A类发料单状态',
	--	MOT.StatesC as 'C类发料单状态'
	-- FROM StockList_MO 	SLMO
	--left JOIN @MO_Temp2 MOT ON  SLMO.MOId = MOT.MOId
	--left JOIN MO ON SLMO.MOId = MO.MOId
	--inner join Product on Product.ProductId=MO.ProductId
	--inner join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
	--INNER JOIN Workcenter ON SLMO.WorkcenterID = Workcenter.WorkcenterId
	--WHERE StockListId =@I_ParentPKId
	--ORDER BY dbo.MO.MOName

    SELECT  StockList_MOId, MO.MOId, MOERPStatus, MO.MOName, '正式单' AS '单据类型',
            REPLACE(SLMO.BoardFace, '面', '') AS BoardFace, Product.prdname, Product.ProductDescription,
            CONVERT(FLOAT, MO.MOQtyRequired) AS MOQtyRequired,
            Workcenter.WorkcenterName + '' + WorkcenterDescription AS WorkcenterName, SLMO.Sequence AS CTypeSequence,
            SLMO.ATypeSequence, MOT.StatesA AS 'A类发料单状态', MOT.StatesC AS 'C类发料单状态', StockListName,
            CONVERT(VARCHAR(36), SLMO.MOStartTime, 120) '工单上线时间'
    FROM    StockList_MO SLMO
    INNER  JOIN MO ON SLMO.MOId = MO.MOId
    LEFT JOIN (
                SELECT  MOId, StatesA, StatesC
                FROM    @MO_Temp2
              ) AS MOT ON MOT.MOId = SLMO.MOId
    INNER JOIN Product ON Product.ProductId = MO.ProductId
    INNER JOIN Workcenter ON SLMO.WorkcenterID = Workcenter.WorkcenterId
    LEFT JOIN dbo.StockList ON StockList.StockListId = SLMO.StockListId
    WHERE   SLMO.StockListId = @I_ParentPKId
    /*UNION ALL
    SELECT  StockList_MOId, MO.MOId, MOERPStatus, MO.MOName, '模拟单' AS '单据类型',
            REPLACE(SLMO.BoardFace, '面', '') AS BoardFace, Product.prdname, Product.ProductDescription,
            CONVERT(FLOAT, MO.MOQtyRequired) AS MOQtyRequired,
            Workcenter.WorkcenterName + '' + WorkcenterDescription AS WorkcenterName, SLMO.Sequence AS CTypeSequence,
            SLMO.ATypeSequence, MOT.StatesA AS 'A类发料单状态', MOT.StatesC AS 'C类发料单状态', StockListName,
            CONVERT(VARCHAR(36), SLMO.MOStartTime, 120) '工单上线时间'
    FROM    StockList_SMT SLMO
    INNER  JOIN MO ON SLMO.MOId = MO.MOId
    LEFT JOIN (
                SELECT  MOId, StatesA, StatesC
                FROM    @MO_Temp2
              ) AS MOT ON MOT.MOId = SLMO.MOId
    INNER JOIN Product ON Product.ProductId = MO.ProductId
    INNER JOIN Workcenter ON SLMO.WorkCenterId = Workcenter.WorkcenterId
    LEFT JOIN dbo.StockList ON StockList.StockListId = SLMO.StockListId
    WHERE   SLMO.StockListId = @I_ParentPKId*/
    ORDER BY dbo.MO.MOName;
 

	--SELECT TC.StockList_MOId ,
	--		dbo.MO.MOId,
	--		MO.MOERPStatus,
	--		MO.MOName,
	--		replace(TC.BoardFace,'面','') as BoardFace,
	--		ProductRoot.ProductName,
	--		Product.ProductDescription,
	--		Convert(float,MO.MOQtyRequired) as MOQtyRequired,
	--		TC.WorkcenterName,
	--		TC.Sequence AS CTypeSequence,
	--		TC.ATypeSequence,
	--		TA.StatesA as 'A类发料单状态',
	--		TA.StatesC as 'C类发料单状态'
	--	FROM   @MO_Temp2 AS TA
	--	inner join MO on MO.MOId=TA.MOId
	--	inner join Product on Product.ProductId=MO.ProductId
	--	inner join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
	--	INNER JOIN(
	--		SELECT DISTINCT
	--			StockList_MO.StockList_MOId ,
	--			StockList_MO.BoardFace ,
	--			StockList_MO.MOId ,
	--			WorkcenterName + ' ' +WorkcenterDescription as WorkcenterName,
	--			Sequence,
	--			ATypeSequence
	--		FROM dbo.StockList
	--		LEFT JOIN dbo.StockList_MO ON StockList_MO.StockListId = StockList.StockListId
	--		INNER JOIN Workcenter ON StockList_MO.WorkcenterID = Workcenter.WorkcenterId
	--		WHERE StockList.StockListId = @I_ParentPKId
	--	) AS TC ON TC.MOId = MO.MOId
	--	ORDER BY dbo.MO.MOName



    RETURN 0;
END;




