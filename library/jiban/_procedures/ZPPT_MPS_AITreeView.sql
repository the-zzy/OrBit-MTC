
-- =============================================
-- Author:		<yf1002>
-- Create date: <11 17 2022 10:50AM>
-- Description:	为ZPPT_MPSK创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ZPPT_MPS_AITreeView]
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
        SELECT  *
        FROM    ZPPT_MPSK
        WHERE   ZPPT_MPSKId = @I_PKId; 
        RETURN 0;
    END;
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
    --IF @I_ParentPKId <> ''  --当SaveData执行完成后刷新单行时执行
    --BEGIN
    --     CREATE TABLE #MPSOrder
    --        (
    --          Custormername NVARCHAR(30) ,
    --          ProductDescription NVARCHAR(300) ,
    --          WorkcenterName VARCHAR(10) ,
    --          Aufnr VARCHAR(12) ,
    --          MOQTY INT ,
    --          MOQtyDone INT ,
    --          Productname VARCHAR(30) ,
    --          soname VARCHAR(20) ,
    --          mpsdt VARCHAR(10) ,
    --          mpsab VARCHAR(10) ,
    --          menge VARCHAR(50), 
			 --   SORTX INT
    --        );

    --    DECLARE @STRSQL VARCHAR(MAX)= '';
    --    DECLARE @DATESTR VARCHAR(MAX)= '';
    --    INSERT  INTO #MPSOrder ( Custormername, WorkcenterName, Aufnr, MOQTY, MOQtyDone, mpsdt, mpsab, menge,
    --                             Productname, ProductDescription, soname ,   SORTX )
		  -- --(RIGHT(RTRIM(B.MPSDT),6)
    --            SELECT  k.CustomerAbbr, b.LINE_TYPE, a.AUFNR, c.MOQtyRequired, c.MOQtyDone,
    --                    'D' + dbo.MACStringFormat(RIGHT(REPLACE(MPSDT, '-', ''), 6), '_'), b.MPSAB, b.MENGE, d.prdname,
    --                    d.ProductDescription, c.SOName,  CASE WHEN ISNULL(a.SORTX, '') = '' THEN 0
    --                                                         ELSE CAST (a.SORTX AS INT)
    --                                                    END SORTX
    --            FROM    dbo.ZPPT_MPSK a
    --            INNER JOIN dbo.ZPPT_MPSP b ON b.ZPPT_MPSKId = a.ZPPT_MPSKId
    --            LEFT JOIN dbo.MO c ON c.MOName = b.AUFNR
    --            LEFT JOIN dbo.Product d ON d.ProductId = c.ProductId
    --            LEFT JOIN dbo.SO l ON l.SOName = c.SOName
    --            LEFT JOIN dbo.Customer k ON k.CustomerId = l.CustomerId
    --            WHERE   a.ZPPT_MPSID = @I_ParentPKId AND LEFT(a.LINE_TYPE, 1) IN ( 'A' ) AND b.MPSDT >= CONVERT(VARCHAR(8),GETDATE(),112) 
				--AND B.ModifyDate = ( SELECT   MAX(x.ModifyDate)
    --                            FROM
    --                            dbo.ZPPT_MPSP x
    --                            WHERE  x.AUFNR = b.AUFNR AND x.MPSAB = b.MPSAB)
    --            ORDER BY b.MPSDT ASC; ;   --  b.MPSDT >= GETDATE()-10 AND ISNULL(a.LINE_TYPE,'') <> '' AND LEFT(a.LINE_TYPE,1) IN('C','D') --b.MPSDT >= GETDATE()-10 --a.ZPPT_MPSID=@I_ParentPKId
		
    --    SELECT  @DATESTR = @DATESTR + IIF(ISNULL(@DATESTR, '') = '', RTRIM(mpsdt), ',' + RTRIM(mpsdt))
    --    FROM    (
    --              SELECT DISTINCT
    --                        mpsdt
    --              FROM      #MPSOrder
    --            ) b;

    --    DECLARE @TempDIP TABLE
    --        (
    --          [Custormername] NVARCHAR(30) ,
    --          [ProductDescription] NVARCHAR(300) ,
    --          [WorkcenterName] VARCHAR(10) ,
    --          [Aufnr] VARCHAR(12) ,
    --          [MOQTY] INT ,
    --          [MOQtyDone] INT ,
    --          [Productname] VARCHAR(30) ,
    --          [soname] VARCHAR(20) ,
    --          [mpsab] VARCHAR(10)
    --        );

   
    --    SET @STRSQL = 'select * from #MPSOrder PIVOT(max(menge) FOR mpsdt in(' + RTRIM(@DATESTR) + ') ) a  order by SORTX, WorkcenterName, AUFNR ';
	 
    --    PRINT ( @STRSQL );

    --    IF ISNULL(@DATESTR, '') = ''
    --        SELECT  *
    --        FROM    @TempDIP;
    --    ELSE
    --        EXECUTE(@STRSQL);
    --    DROP TABLE #MPSOrder;


    --    IF OBJECT_ID('tempdb..#MPSOrder') IS NOT NULL
    --    BEGIN
    --        DROP TABLE #MPSOrder;
    --    END;
    --    IF OBJECT_ID('tempdb..#temp_SInfo') IS NOT NULL
    --    BEGIN
    --        DROP TABLE #temp_SInfo;
    --    END;
    --    IF OBJECT_ID('tempdb..#temp_JWInfo') IS NOT NULL
    --    BEGIN
    --        DROP TABLE #temp_JWInfo;
    --    END;
    --    IF OBJECT_ID('tempdb..#temp_MPSK') IS NOT NULL
    --    BEGIN
    --        DROP TABLE #temp_MPSK;
    --    END;

    --    RETURN 0;
    --END;	


    IF @I_ParentPKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        CREATE TABLE #MPSOrder
            (
              Custormername NVARCHAR(30) ,
              ProductDescription NVARCHAR(300) ,
              WorkcenterName VARCHAR(10) ,
              Aufnr VARCHAR(12) ,
              MOQTY INT ,
              MOQtyDone INT ,
              Productname VARCHAR(30) ,
              soname VARCHAR(20) ,
              mpsdt VARCHAR(10) ,
              mpsab VARCHAR(10) ,
              menge VARCHAR(50) ,
              SORTX INT
            );

        DECLARE @STRSQL VARCHAR(MAX)= '';
        DECLARE @DATESTR VARCHAR(MAX)= '';
        INSERT  INTO #MPSOrder ( Custormername, WorkcenterName, Aufnr, MOQTY, MOQtyDone, mpsdt, mpsab, menge,
                                 Productname, ProductDescription, soname, SORTX )
                SELECT  k.CustomerAbbr, b.LINE_TYPE, a.AUFNR, c.MOQtyRequired, c.MOQtyDone,
                        --'D' + dbo.MACStringFormat(RIGHT(MPSDT, 6), '_'), 
                        'D' + dbo.MACStringFormat(RIGHT(REPLACE(MPSDT, '-', ''), 6), '_'), b.MPSAB, b.MENGE, d.prdname,
                        d.ProductDescription, c.SOName, CASE WHEN ISNULL(a.SORTX, '') = '' THEN 0
                                                             ELSE CAST (a.SORTX AS INT)
                                                        END SORTX
                FROM    dbo.ZPPT_MPSK a
                INNER JOIN dbo.ZPPT_MPSP b ON b.ZPPT_MPSKId = a.ZPPT_MPSKId
                LEFT  JOIN dbo.MO c ON c.MOName = b.AUFNR
                LEFT JOIN dbo.Product d ON d.ProductId = c.ProductId
                LEFT JOIN dbo.SO l ON l.SOName = c.SOName
                LEFT JOIN dbo.Customer k ON k.CustomerId = l.CustomerId
                WHERE   a.ZPPT_MPSID = @I_ParentPKId AND LEFT(a.LINE_TYPE, 1) IN ( 'A' ) 
                --AND b.MPSDT >= CONVERT(VARCHAR(8), GETDATE(), 112) 
                AND b.ModifyDate = (
                                                                                                        SELECT
                                                                                                        MAX(x.ModifyDate)
                                                                                                        FROM
                                                                                                        dbo.ZPPT_MPSP x
                                                                                                        WHERE
                                                                                                        x.AUFNR = b.AUFNR AND x.MPSAB = b.MPSAB
                                                                                                        );   --  b.MPSDT >= GETDATE() - 1 AND ISNULL(a.LINE_TYPE, '') <> '' AND LEFT(a.LINE_TYPE, 1) = 'S' -- b.MPSDT >= GETDATE() - 1 AND --a.MPSNO='SMT20230302214509' AND --
		
        SELECT  @DATESTR = @DATESTR + IIF(ISNULL(@DATESTR, '') = '', RTRIM(mpsdt), ',' + RTRIM(mpsdt))
        FROM    (
                  SELECT DISTINCT
                            mpsdt
                  FROM      #MPSOrder
                ) b
        ORDER BY b.mpsdt ASC;

		
        DECLARE @TempDIP TABLE
            (
              [Custormername] NVARCHAR(30) ,
              [ProductDescription] NVARCHAR(300) ,
              [WorkcenterName] VARCHAR(10) ,
              [Aufnr] VARCHAR(12) ,
              [MOQTY] INT ,
              [MOQtyDone] INT ,
              [Productname] VARCHAR(30) ,
              [soname] VARCHAR(20) ,
              [mpsab] VARCHAR(10) ,
              SORTX VARCHAR(30)
            );

   
        SET @STRSQL = 'SELECT  * from #MPSOrder PIVOT(max(menge) FOR mpsdt in(' + RTRIM(@DATESTR) + ') ) a  order by  WorkcenterName, SORTX  ';
	 
        IF ISNULL(@DATESTR, '') = ''
            SELECT  *
            FROM    @TempDIP;
        ELSE
            EXECUTE(@STRSQL);

        DROP TABLE #MPSOrder;

        RETURN 0;
    END;	
			
		--向前台返回所有的数据时执行
    SELECT  MIN(ZPPT_MPSKId) AS ZPPT_MPSKId, MPSNO
    FROM    ZPPT_MPSK
    GROUP BY MPSNO;
    RETURN 0;
END;









