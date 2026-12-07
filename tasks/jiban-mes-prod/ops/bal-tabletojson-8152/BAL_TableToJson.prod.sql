
/*


EXEC dbo.BAL_TableToJson
    @WORK_NO = N'1010702243' , -- nvarchar(50)
    @prdname = N'' , -- nvarchar(50)
    @ProductDescription = N'' -- nvarchar(max)



*/


-- =============================================
-- Author:		<HJRJ>
-- Create date: <2023/04/03>
-- Description:	表转JSON
-- =============================================
CREATE  PROCEDURE [dbo].[BAL_TableToJson]
    @WORK_NO NVARCHAR(50) = '' OUTPUT ,
    @prdname NVARCHAR(50) = '' OUTPUT ,
    @ProductDescription NVARCHAR(MAX) = '' OUTPUT
AS
BEGIN
	
    SET NOCOUNT ON;
    --SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;


    SET @WORK_NO = '00' + RIGHT(@WORK_NO, 10);


    CREATE TABLE #TempBom
        (
          Seq INT ,
          materialCode NVARCHAR(50) ,
          materialName NVARCHAR(MAX) ,
          quantity INT ,
          position VARCHAR(50) ,
          positionQty INT DEFAULT 0 ,
          UsedQty INT DEFAULT 0
        );


		IF NOT EXISTS(SELECT * FROM  Product WHERE prdname = @prdname)
		BEGIN 
		        EXEC [dbo].[Proc_CallWebServiceDoId]
                @I_ReturnMessage = '' ,
                @parameter = @Prdname ,
                @methodName = N'GetSapMaterial'; 
		END 


				IF NOT EXISTS(SELECT * FROM  MO WHERE MOName = @WORK_NO)
		BEGIN 
		        EXEC [dbo].[Proc_CallWebServiceDoId]
                @I_ReturnMessage = '' ,
                @parameter = @WORK_NO ,
                @methodName = N'UpDateMO'; 
		END 

    DECLARE @TempBOMId TABLE
        (
          BOMId CHAR(12) ,
          BOMItemId CHAR(12)
        );
	
    IF NOT EXISTS ( SELECT  1
                    FROM    dbo.MO
                    WHERE   MOName = @WORK_NO )
    BEGIN 
        SELECT  '' materialCode, '' materialName, '' quantity, '' position;

        SELECT  '' position, '' x, '' y, '' angle, '' lcrType;	
		
        RETURN	0;	 	
    END; 


    CREATE TABLE #Templocation
        (
          PCBLocationItemId VARCHAR(20) ,
          position VARCHAR(100) ,
          x VARCHAR(100) ,
          y VARCHAR(100) ,
          angle VARCHAR(50) ,
          lcrType VARCHAR(20)
        );

    INSERT  INTO #Templocation ( PCBLocationItemId, position, x, y, angle, lcrType )
            SELECT DISTINCT
                    H.PCBLocationItemID, TagNumber, CoordinateX, CoordinateY, Angle, LcrType
            FROM    dbo.MO A WITH ( NOLOCK )
            LEFT JOIN dbo.Product B WITH ( NOLOCK ) ON B.ProductId = A.ProductId
            LEFT JOIN dbo.PCBLocation G WITH ( NOLOCK ) ON G.prdname = B.prdname
            LEFT JOIN dbo.PCBLocationItem H WITH ( NOLOCK ) ON H.PCBLocationID = G.PCBLocationID
            WHERE   A.MOName = @WORK_NO AND G.CreateDate = (
                                                             SELECT MAX(x.CreateDate)
                                                             FROM   dbo.PCBLocation x
                                                             WHERE  x.prdname = G.prdname
                                                           );

    INSERT  INTO @TempBOMId ( BOMId )
            SELECT  DISTINCT
                    D.BOMId
            FROM    dbo.MO A WITH ( NOLOCK )
            LEFT JOIN dbo.Product B WITH ( NOLOCK ) ON B.ProductId = A.ProductId
            LEFT JOIN dbo.BOMRoot C WITH ( NOLOCK ) ON C.BOMName = B.prdname AND c.FactoryId = a.FactoryId
            LEFT JOIN dbo.BOM D WITH ( NOLOCK ) ON D.BOMRootId = C.BOMRootId
			WHERE A.MOName = @WORK_NO;
           
    INSERT  INTO #TempBom ( Seq, materialCode, materialName, quantity, position )
            SELECT  ROW_NUMBER() OVER ( PARTITION BY F.prdname, F.ProductDescription, QtyRequired ORDER BY F.prdname , F.ProductDescription , QtyRequired )
                    AS Seq, F.prdname MaterialName, REPLACE(F.ProductDescription, '"', '寸') MaterialDesc, QtyRequired,
                    y.value Position
            FROM    dbo.MO A WITH ( NOLOCK )
            LEFT JOIN dbo.Product B WITH ( NOLOCK ) ON B.ProductId = A.ProductId
            LEFT JOIN dbo.BOMRoot C WITH ( NOLOCK ) ON C.BOMName = B.prdname AND c.FactoryId = a.FactoryId
            LEFT JOIN dbo.BOM D WITH ( NOLOCK ) ON D.BOMRootId = C.BOMRootId
            LEFT JOIN dbo.BOMItem X WITH ( NOLOCK ) ON X.BOMId = D.BOMId
            CROSS APPLY STRING_SPLIT(X.LTEXT, ',') y
            LEFT JOIN dbo.Product F WITH ( NOLOCK ) ON F.ProductId = X.ProductId
            WHERE   A.MOName = @WORK_NO;

 --   CREATE TABLE #TempBOMLocal ( position NVARCHAR(300) );

	------ add by wangruitao 2020.11.16 AOI 绑定 SPI  end  ----
	--	--游标循环，数据采集，传送
 --   DECLARE @BOMItemId VARCHAR(20)= '';
 --   DECLARE @LTEXT NVARCHAR(MAX)= '';
 --   DECLARE @MaterialName VARCHAR(100)= '';
 --   DECLARE @MaterialDesc NVARCHAR(500)= '';
 --   DECLARE @QtyRequired NUMERIC(18, 4)= 0;
 --   DECLARE cursor2 CURSOR FAST_FORWARD LOCAL
 --   FOR
 --   SELECT  BOMItemId
 --   FROM    @TempBOMId
 --   OPEN cursor2; 
 --   FETCH NEXT FROM cursor2 
	--	INTO @BOMItemId;
 --   WHILE @@FETCH_STATUS = 0
 --   BEGIN 	

 --       SELECT  @MaterialName = F.prdname, @MaterialDesc = REPLACE(F.ProductDescription, '"', '寸'),
 --               @QtyRequired = QtyRequired, @LTEXT = REPLACE(REPLACE(REPLACE(E.LTEXT, '<(>', ''), '<)>', ''), ' ', '')
 --       FROM    dbo.BOMItem E WITH ( NOLOCK )
 --       LEFT JOIN dbo.Product F WITH ( NOLOCK ) ON F.ProductId = E.ProductId
 --       WHERE   E.BOMItemId = @BOMItemId;


 --       INSERT  INTO #TempBOMLocal ( position )
 --               SELECT  parameter_Value
 --               FROM    dbo.ConvertParameterToTable(@LTEXT, ',');


 --       INSERT  INTO #TempBom ( Seq, materialCode, materialName, quantity, position )
 --               SELECT  0, @MaterialName, @MaterialDesc, @QtyRequired, position
 --               FROM    #TempBOMLocal;


 --       DELETE  FROM #TempBOMLocal

 --       SELECT  @MaterialName = '', @MaterialDesc = '', @QtyRequired = 0, @LTEXT = '', @BOMItemId = '';

 --       FETCH NEXT FROM cursor2 
	--	INTO @BOMItemId;
 --   END;
 --   CLOSE cursor2; 
 --   DEALLOCATE cursor2; 



	-- 删除没有坐标，但BOM中有的位置. 
	-- 空贴， 不贴料。 空贴有坐标位置。 BOM里没有这个位置。  
    DELETE  a
    FROM    #TempBom a
    LEFT JOIN #Templocation b ON RTRIM(LTRIM(b.position)) = RTRIM(LTRIM(a.position))
    WHERE   b.position IS NULL;

    UPDATE  a
    SET     a.positionQty = b.qty
    FROM    #TempBom a
    INNER JOIN (
                 SELECT materialCode, quantity, COUNT(position) qty
                 FROM   #TempBom
                 GROUP BY materialCode, quantity
               ) b ON b.materialCode = a.materialCode AND b.quantity = a.quantity;


    UPDATE  #TempBom
    SET     UsedQty = quantity / positionQty;

    --UPDATE  a
    --SET     a.quantity = 0
    --FROM    #TempBom a
    --WHERE   a.Seq <> (
    --                   SELECT   MIN(b.Seq)
    --                   FROM     #TempBom b
    --                   WHERE    b.materialCode = a.materialCode AND b.quantity = a.quantity AND b.quantity = a.quantity
    --                 );


					 
    --SELECT  *
    --FROM    #TempBom
    --WHERE   materialCode LIKE '%31181030251%';

    --SELECT  *
    --FROM    #Templocation
    --WHERE   position IN ( 'BC13', 'BC25', 'C290', 'C291', 'C297', 'C414', 'C415', 'BC192', 'W2C22' );

    --RETURN;



    IF NOT EXISTS ( SELECT  *
                    FROM    #Templocation
                    WHERE   ISNULL(position, '') <> '' )
    BEGIN 
        SELECT  '' materialCode, '' materialName, '' quantity, '' position;

        SELECT  '' position, '' x, '' y, '' angle, '' lcrType;	
		
        RETURN	0;	 	
    END; 
	
	
    DECLARE @JSONTEXT NVARCHAR(MAX)= '';
	--DECLARE @prdname NVARCHAR(50)= '';
    --DECLARE @ProductDescription NVARCHAR(MAX)= '';

    SELECT  @prdname = B.prdname, @ProductDescription = REPLACE(B.ProductDescription, '"', '寸')
    FROM    dbo.MO A WITH ( NOLOCK )
    LEFT JOIN dbo.Product B WITH ( NOLOCK ) ON B.ProductId = A.ProductId
    WHERE   A.MOName = @WORK_NO;



    SELECT DISTINCT
            materialCode, materialName, UsedQty AS quantity, a.position
    FROM    #TempBom a
    INNER JOIN #Templocation b ON b.position = a.position
    WHERE   a.position NOT LIKE '%PCB%'; 

    SELECT  position, x, y, angle, ISNULL(lcrType, '') AS lcrType
    FROM    #Templocation
    ORDER BY PCBLocationItemId ASC;
	

    RETURN 0;

    --SET  @JSONTEXT = '{' + '"moName":"' + RTRIM(@MOName) + '","prdname":"' + RTRIM(@prdname) + '","ProductDescription":"' + RTRIM(@ProductDescription) + '","bom":' + REPLACE(dbo.XmlToJson((
    --                                                                                                    SELECT
    --                                                                                                    materialCode,
    --                                                                                                    materialName,
    --                                                                                                    quantity,
    --                                                                                                    position
    --                                                                                                    FROM
    --                                                                                                    #TempBom
    --                                                                                                    FOR
    --                                                                                                    XML
    --                                                                                                    PATH('itemList') ,
    --                                                                                                    TYPE
    --                                                                                                    )), 'null', '""') + ',"location":' + REPLACE(dbo.XmlToJson((
    --                                                                                                    SELECT
    --                                                                                                    location, x, y,
    --                                                                                                    angle, lcrType
    --                                                                                                    FROM
    --                                                                                                    #Templocation
    --                                                                                                    FOR
    --                                                                                                    XML
    --                                                                                                    PATH('location') ,
    --                                                                                                    TYPE
    --                                                                                                    )), 'null', '""') + '}'; 

    --SELECT  @JSONTEXT;
	
END;



















