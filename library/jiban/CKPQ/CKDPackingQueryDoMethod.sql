
-- =============================================
-- Author:		<Wang AL>
-- Create date: <2019.08.07>
-- Description:	<CKD 装箱记录查询>
-- =============================================

/*


EXEC dbo.CKDPackingQueryDoMethod
    @I_Sender = N'' , -- nvarchar(200)
    @I_ReturnMessage = N'' , -- nvarchar(max)
    @I_ExceptionFieldName = N'' , -- nvarchar(100)
    @I_LanguageId = '' , -- char(1)
    @I_PlugInCommand = '' , -- varchar(5)
    @I_OrBitUserId = '' , -- char(12)
    @I_OrBitUserName = N'' , -- nvarchar(100)
    @I_ResourceId = '' , -- char(12)
    @I_ResourceName = N'' , -- nvarchar(100)
    @I_PKid = '' , -- char(12)
    @I_ParentPKId = '' , -- char(12)
    @I_Parameter = N'' , -- nvarchar(100)
    @BoxSN = '' , -- varchar(20)
    @SOName = '' , -- varchar(20)
    @FromDate = '2018-04-24 17:56:16' , -- datetime
    @ToDate = NULL-- datetime


*/
CREATE    PROCEDURE [dbo].[CKDPackingQueryDoMethod]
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
    @SOName VARCHAR(20) = NULL ,
    @BoxSN VARCHAR(20) = NULL ,
    @FromDate DATETIME = NULL ,
    @ToDate DATETIME = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @StrSQL VARCHAR(4000)= '' ,
        @EnterChar VARCHAR(5)= CHAR(10) + CHAR(13);

		

    SET @StrSQL = @StrSQL + '    SELECT c.SOName,'''' AS ''客户PI 号'', '''' AS ''客户组件号 Customercomponent number'','''' AS ''客户品号 Customer product number'',
								'''' AS ''MTC组件号 MTC component number'', p.prdname AS ''MTC物料品号 MTC PART NO.'' ,'''' AS ''物料描述 English'',
								p.ProductDescription AS ''规格 Specification'', '''' AS ''客户规格英文描述'',m.BOMQtyRequired AS ''单机用量DOSAGE'','''' AS ''单个物料的重量(KG)'',
								SUM(m.ItemQtyRequired) AS ''总数 TOTAL'','''' AS ''实进数 QTY'','''' AS ''箱数 BOX'','''' AS ''箱号码 CTN NO'',SUM(b.LotQty) AS ''实进数 QTY'',
								''1'' AS ''箱数 BOX'', ''S'' + CAST(DENSE_RANK() OVER ( PARTITION BY c.SOName ORDER BY b.CKDBoxSN ) AS VARCHAR(100)) AS ''箱号码 CTN NO'', 
								b.CKDBoxSN,  MIN(a.CreateDate) AS CreateDate
								FROM    CKDPackingBox a ( NOLOCK )
								LEFT JOIN dbo.CKDPacking b ( NOLOCK ) ON b.CKDBoxSN = a.CKDPackingBoxId
								LEFT JOIN dbo.SO c ( NOLOCK ) ON c.SOId = b.SOId
								LEFT JOIN (
											SELECT  a.SOName, b.ProductId, b.BOMQtyRequired, SUM(b.ItemQtyRequired) AS ItemQtyRequired
											FROM    dbo.MO a ( NOLOCK )
											INNER JOIN dbo.MOItem b ( NOLOCK ) ON b.MOId = a.MOId
											GROUP BY a.SOName, b.ProductId, b.BOMQtyRequired
										  ) m ON m.SOName = c.SOName AND m.ProductID = b.ProductId
								LEFT JOIN dbo.Product p ( NOLOCK ) ON p.ProductId = b.ProductID
								WHERE 1=1 AND b.CKDBoxSN IS NOT NULL ';       

    IF ISNULL(@SOName, '') <> ''
        SET @StrSQL = @StrSQL + ' AND c.SOName= ' + QUOTENAME( @SOName, '''') + @EnterChar;

    IF ISNULL(@BoxSN, '') <> ''
        SET @StrSQL = @StrSQL + ' AND b.CKDBoxSN= ' + QUOTENAME(@BoxSN, '''') + @EnterChar;

    IF ISNULL(@FromDate, '') <> ''
        SET @StrSQL = @StrSQL + ' AND a.CreateDate>= ''' + CONVERT(VARCHAR(10), @FromDate, 120) + '''' + @EnterChar;

    IF ISNULL(@ToDate, '') <> ''
        SET @StrSQL = @StrSQL + ' AND a.CreateDate< ''' + CONVERT(VARCHAR(10), DATEADD(DAY, 1, @ToDate), 120) + '''' + @EnterChar;


	SET @StrSQL = @StrSQL + ' GROUP BY c.SOName, p.prdname , p.ProductDescription,  b.CKDBoxSN , m.BOMQtyRequired
							  ORDER BY CreateDate ASC '
	

    PRINT ( @StrSQL );
    EXEC (@StrSQL);

    RETURN 0;

END;







