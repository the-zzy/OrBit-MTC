


-- =============================================
-- Author:		<>
-- Create date: <2020.03.17>
-- Description:	<SLotNO列表>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[SMTProduct_ViewList]
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @QueryParameter NVARCHAR(MAX) = ''	--值列表级联时使用
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;	

	DECLARE @QueryParameter1 NVARCHAR(MAX) = ''
	DECLARE @QueryParameter2 NVARCHAR(MAX) = ''
	DECLARE @MOId CHAR(12) = ''
	
	DECLARE @MOList TABLE 
   		(
   			MOId CHAR(12)
   		);

	SET @QueryParameter1 = LEFT(@QueryParameter,12)
	SET @QueryParameter2 = RIGHT(@QueryParameter,10)


	SELECT @MOId = MOId FROM dbo.MO WHERE MOName = '00' + @QueryParameter2
	
	INSERT INTO @MOList(MOId) VALUES(@MOId);
	
	IF EXISTS (
		SELECT 1 FROM dbo.MOLink
		WHERE LinkType = 2
		AND (LinkMOId = @MOId OR MainMOId = @MOId)
	)
	BEGIN
		INSERT INTO @MOList(MOId)
			    	SELECT LinkMOId 
			    	FROM dbo.MOLink 
			    	WHERE LinkType = 2 AND MainMOId = @MOId 
			    	AND ISNULL(LinkMOId, '') <> ''
			    	UNION
			    	SELECT MainMOId 
			    	FROM dbo.MOLink 
			    	WHERE LinkType = 2 AND LinkMOId = @MOId
			    	UNION 
			    	SELECT b.LinkMOId
			    	FROM dbo.MOLink a
			    	INNER JOIN dbo.MOLink b ON a.MainMOId = b.MainMOId
			    	WHERE a.LinkType = 2 AND b.LinkType = 2 AND a.LinkMOId = @MOId
	END
	

	SELECT b.prdname
	INTO #TempProductName
	FROM dbo.MOItem a
	LEFT JOIN dbo.Product b ON b.ProductId = a.ProductId
	WHERE MOId IN (SELECT DISTINCT MOId FROM @MOList )

    (
        SELECT DISTINCT
                b.prdname
        FROM    dbo.SMTMountItemReplace a
        INNER JOIN dbo.Product b ON a.ProductId = b.ProductId
		INNER JOIN #TempProductName c ON b.prdname = c.prdname
        WHERE   SMTMountItemId = @QueryParameter1
    )
    UNION ALL 
    (
        SELECT DISTINCT
                b.prdname
        FROM    dbo.SMTMountItem a
        INNER JOIN dbo.Product b ON a.ProductId = b.ProductId
		INNER JOIN #TempProductName c ON b.prdname = c.prdname
        WHERE   SMTMountItemId = @QueryParameter1
    )


    --SELECT ProductName FROM dbo.ProductRoot WHERE DefaultProductId=@QueryParameter

    RETURN 0;

END;


--SELECT  DISTINCT
--                ( a.SLotNO ), b.ProductName AS '料号'
--        FROM    dbo.MOLotOnRecord a
--        LEFT JOIN ProductRoot b ON a.LotProductId = b.DefaultProductId
--        WHERE   /*a.LotSN = @ScanSN*/
--                a.MOId = dbo.ConvertStrToClumn(@Flowid_Setupid, '/', 1) AND a.WorkcenterId = dbo.ConvertStrToClumn(@Flowid_Setupid, '/', 2) AND a.MachineNumber = dbo.ConvertStrToClumn(@Flowid_Setupid, '/', 3) -- AND a.CreateDate > DATEDIFF(DAY, 90, GETDATE()) 
--        ORDER BY a.SLotNO;



