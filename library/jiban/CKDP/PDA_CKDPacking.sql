
-- =============================================
-- Author:		<Wang AL>
-- Create date: <2019.08.03>
-- Description:	<CKD 装箱>
-- =============================================
CREATE  PROCEDURE [dbo].[PDA_CKDPacking]
    @I_Sender NVARCHAR(200) = '' , --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,			--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKid CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(MAX) = '' ,  		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
    @SOName VARCHAR(30) = '' ,
    @Operator NVARCHAR(10) = '' , -- 工号
    @CKDBoxSN VARCHAR(20) = '' , -- 箱号
    @LotSN NVARCHAR(50) = ''          --最小包/外箱 SN
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @return_value INT;
    DECLARE @TxnCode VARCHAR(10);
    DECLARE @MESTxnObjectName NVARCHAR(50);  --事务对象名称
    DECLARE @ProductId CHAR(12);
    DECLARE @ProductName NVARCHAR(50);
    DECLARE @CKDPackingBoxId VARCHAR(50)= '';
    DECLARE @CKDPackingId VARCHAR(50)= '';
    DECLARE @PackingQty INT;
    DECLARE @SOId VARCHAR(20)= '';
    DECLARE @LotQty NUMERIC(18, 2)= 0;
    DECLARE @MLotStatus VARCHAR(10)= '';
    DECLARE @MProductId VARCHAR(20)= '';
    DECLARE @MProductName VARCHAR(50)= '';
    DECLARE @MLotId VARCHAR(20)= '';
    DECLARE @MOReqQty NUMERIC(18, 2)= 0;
    DECLARE @InBoxQty NUMERIC(18, 2)= 0;
    DECLARE @NeededQty NUMERIC(18, 4) = 0;
    DECLARE @Seq INT= 0;

    SET @return_value = -1;
    SET @I_ExceptionFieldName = 'LotSN';	
    SET @TxnCode = 'DC';
    SET @MESTxnObjectName = '';

	--转换大写
    SET @LotSN = UPPER(RTRIM(LTRIM(@LotSN)));

    DECLARE @TempLotSN TABLE
        (
          Seq INT IDENTITY(1, 1) ,
          WWId VARCHAR(20) ,
          DocNo VARCHAR(20) DEFAULT '' ,
          BoxSN VARCHAR(30) ,
          ProductId VARCHAR(30) ,
          LotId VARCHAR(20) ,
          LotSN VARCHAR(50) ,
          IsIssueToPickingList INT ,
          ReceiveUserId VARCHAR(20) ,
          LotQty NUMERIC(18, 2)
        );

    DECLARE @TempMOName TABLE
        (
          MOId VARCHAR(20) ,
          MOName VARCHAR(50) ,
          SOName VARCHAR(50)
        );

	----检查资源是否已维护
    IF ISNULL(@I_ResourceId, '') = ''
    BEGIN
        SELECT  '' AS LotSN;

        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}资源 [' + @I_ResourceName + '] 未在 MES 维护，请检查!';
        RETURN -1;
    END;

	--检查是否为空
    IF ISNULL(@SOName, '') = ''
    BEGIN	
        SELECT  '' AS LotSN;		
        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}请输入订单号!';
        SET @I_ExceptionFieldName = 'MOName';
        RETURN -1;
    END;
	
	--获取订单数据
    INSERT  INTO @TempMOName ( MOId, MOName, SOName )
            SELECT  MOId, MOName, SOName
            FROM    dbo.MO(NOLOCK)
            WHERE   SOName = @SOName;

    SELECT  @SOId = SOId
    FROM    dbo.SO(NOLOCK)
    WHERE   SOName = @SOName;

    IF NOT EXISTS ( SELECT  *
                    FROM    @TempMOName )
    BEGIN	
        SELECT  '' AS MOName, '' AS LotSN;
        SET @I_ExceptionFieldName = 'LotSN';
        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}订单 [' + @SOName + '] 不存在!';
        RETURN -1;	
    END;

	--检查工号是否存在
    IF NOT EXISTS ( SELECT  1
                    FROM    PersonInfo
                    WHERE   PersonNumber = @Operator AND IsActivity = 1 )
    BEGIN
        SELECT  '' AS LotSN;
        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}操作员工号 [' + @Operator + '] 无效，请检查!';
        SET @I_ExceptionFieldName = 'Operator';
        RETURN -1;
    END;
	

	-- 如果扫描的是清空号码
    IF ISNULL(@LotSN, '') = '...'
    BEGIN

        SELECT  '' AS LotSN, '' AS CKDBoxSN, '' AS MOReqQty, '' AS LotQty, '' AS ProductName;

        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav} 清除成功，请生成下一个箱号!';
        SET @I_ExceptionFieldName = 'LotSN';

        RETURN 0;
    END;


	-- 如果扫描的是提交确认
    IF ISNULL(@LotSN, '') = 'SUBMIT'
    BEGIN
		
		-- 主要看是否已经装完订单的需求数

        DECLARE @TempMOProduct TABLE
            (
              [MOId] CHAR(12) ,
              [MOName] NVARCHAR(50) ,
              [ProductId] CHAR(12) ,
              [ItemQtyRequired] DECIMAL(18, 4) ,
              [PackingQty] INT ,
              [IsUse] INT
            );

        DECLARE @TempPackingQty TABLE
            (
              [ProductID] CHAR(12) ,
              [PackingQty] DECIMAL(18, 4)
            );

        DECLARE @TempUsedMO TABLE
            (
              [MOId] CHAR(12) ,
              [MOName] NVARCHAR(50) ,
              [IsUse] INT
            );

        INSERT  INTO @TempMOProduct ( MOId, MOName, ProductId, ItemQtyRequired, PackingQty, IsUse )
                SELECT  a.MOId, a.MOName, b.ProductId, b.ItemQtyRequired, 0 AS PackingQty, 0 AS IsUse
                FROM    dbo.MO a ( NOLOCK )
                INNER JOIN dbo.MOItem b ( NOLOCK ) ON b.MOId = a.MOId
                WHERE   a.SOName = @SOName;

        INSERT  INTO @TempPackingQty ( ProductID, PackingQty )
                SELECT  a.ProductID, SUM(a.LotQty) AS PackingQty
                FROM    dbo.CKDPacking a
                WHERE   a.SOId = @SOId
                GROUP BY a.ProductID;

        UPDATE  a
        SET     a.IsUse = 1, a.PackingQty = b.PackingQty
        FROM    @TempMOProduct a
        INNER JOIN @TempPackingQty b ON b.ProductID = a.ProductId;

        INSERT  INTO @TempUsedMO ( MOId, MOName, IsUse )
                SELECT DISTINCT
                        MOId, MOName, IsUse
                FROM    @TempMOProduct
                WHERE   IsUse = 1;

        DELETE  a
        FROM    @TempMOProduct a
        INNER JOIN (
                     SELECT DISTINCT
                            a.MOId, a.IsUse
                     FROM   @TempMOProduct a
                     LEFT JOIN @TempUsedMO b ON b.MOId = a.MOId
                     WHERE  b.MOId IS NULL
                   ) b ON b.MOId = a.MOId; 

        SELECT TOP 1
                @MProductName = p.prdname, @MOReqQty = a.ItemQtyRequired, @LotQty = a.PackingQty,
                @NeededQty = a.ItemQtyRequired - a.PackingQty
        FROM    @TempMOProduct a
        LEFT JOIN dbo.Product p ( NOLOCK ) ON p.ProductId = a.ProductId
        WHERE   a.ItemQtyRequired > a.PackingQty;

        IF ISNULL(@MProductName, '') <> ''
        BEGIN 
            SELECT  '' AS LotSN, @CKDBoxSN AS CKDBoxSN, @MOReqQty AS MOReqQty, @LotQty AS LotQty,
                    @MProductName AS ProductName;

            SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav} 订单[' + @SOName + ']的料号[' + @MProductName + ']仍需要装' + CAST(@NeededQty AS VARCHAR(100)) + '个元件!';
            SET @I_ExceptionFieldName = 'LotSN';

            RETURN -1;

        END; 
        ELSE
        BEGIN 
            SELECT  '' AS LotSN, '' AS CKDBoxSN, '' AS MOReqQty, '' AS LotQty, '' AS ProductName;

            SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav} 该订单需求数已经装完，请装下一个订单!';
            SET @I_ExceptionFieldName = 'LotSN';

            RETURN 0;        
        END; 


    END;

	-- 检查首先需要扫描车号
    IF ISNULL(@CKDBoxSN, '') = ''
    BEGIN
        EXEC SysGetObjectPKId
            '' ,
            'CKDPackingBox' ,
            @CKDPackingBoxId OUTPUT;

        INSERT  INTO dbo.CKDPackingBox ( CKDPackingBoxId, MOId, LotQty, Operator, IsCancel, CreateDate )
        VALUES  ( @CKDPackingBoxId, @SOId, 0, 0, 0, GETDATE() );


        SET @I_ReturnMessage = 'ServerMessage:say{ok.wav}  生成箱号成功，请扫描物料条码!';
        SET @I_ExceptionFieldName = 'LotSN';

        SELECT  '' AS LotSN, @CKDPackingBoxId AS CKDBoxSN;
        RETURN 0;

    END;

    IF LEFT(@LotSN, 1) NOT IN ( 'R', 'B' )
    BEGIN 
        SELECT  '' AS LotSN;

        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}物料编号 [' + @LotSN + '] 无效，请检查!';
        RETURN -1;
    END; 


	--LotSN 是否有效
    IF LEFT(@LotSN, 1) = 'R' AND NOT EXISTS ( SELECT    1
                                              FROM      dbo.WW_RMInventory(NOLOCK)
                                              WHERE     LotSN = @LotSN )
    BEGIN
        SELECT  '' AS LotSN;

        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}物料编号 [' + @LotSN + '] 在系统中不存在，请检查!';
        RETURN -1;
    END;

    IF LEFT(@LotSN, 1) = 'B' AND NOT EXISTS ( SELECT    1
                                              FROM      dbo.WW_RMInventory(NOLOCK)
                                              WHERE     BoxSN = @LotSN )
    BEGIN
        SELECT  '' AS LotSN;

        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}物料编号 [' + @LotSN + '] 在系统中不存在，请检查!';
        RETURN -1;
    END;

	--获取发料表数据
    IF LEFT(@LotSN, 1) = 'R'
    BEGIN 
        INSERT  INTO @TempLotSN ( WWId, BoxSN, ProductId, LotId, LotSN, IsIssueToPickingList, LotQty, ReceiveUserId )
                SELECT  WWId, BoxSN, ProductId, LotId, LotSN, ISNULL(IsIssueToPickingList, 0) IsIssueToPickingList,
                        LotQty, ISNULL(ReceiveUserId, '') AS ReceiveUserId
                FROM    WW_RMInventory WITH ( NOLOCK )
                WHERE   LotSN = @LotSN AND LotQty > 0; 
    END; 

    IF LEFT(@LotSN, 1) = 'B'
    BEGIN 
        INSERT  INTO @TempLotSN ( WWId, BoxSN, ProductId, LotId, LotSN, IsIssueToPickingList, LotQty, ReceiveUserId )
                SELECT  WWId, BoxSN, ProductId, LotId, LotSN, ISNULL(IsIssueToPickingList, 0) IsIssueToPickingList,
                        LotQty, ISNULL(ReceiveUserId, '') AS ReceiveUserId
                FROM    WW_RMInventory WITH ( NOLOCK )
                WHERE   BoxSN = @LotSN AND LotQty > 0; 
    END; 

	--检查 Lot 状态
    IF EXISTS ( SELECT  *
                FROM    @TempLotSN
                WHERE   IsIssueToPickingList = 1 ) OR EXISTS ( SELECT   *
                                                               FROM     @TempLotSN
                                                               WHERE    ReceiveUserId = 'IsIsued' )
    BEGIN
        SELECT  '' AS SLOtNO, '' AS ScanSN;
        SET @I_ReturnMessage = 'ServerMessage:物料批号 [' + @LotSN + '] 状态不可用，请重新扫描!';
        SET @I_ExceptionFieldName = 'ScanSN';
        RETURN -1;
    END;

	--  LotSN 是否属于当前订单
    IF NOT EXISTS ( SELECT  *
                    FROM    dbo.MO a ( NOLOCK )
                    INNER JOIN @TempMOName t ON t.MOId = a.MOId
                    INNER JOIN dbo.MOItem b ( NOLOCK ) ON b.MOId = a.MOId
                    INNER JOIN @TempLotSN c ON c.ProductId = b.ProductId )
    BEGIN
        SELECT  '' AS LotSN;
        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}物料编号 [' + @LotSN + '] 不属于当前订单!';
        RETURN -1;
    END;

	--  LotSN 是否已经扫描
    IF EXISTS ( SELECT  *
                FROM    dbo.CKDPacking a ( NOLOCK )
                INNER JOIN @TempLotSN b ON b.LotSN = a.LotSN )
    BEGIN
        SELECT  '' AS LotSN;
        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav}物料编号 [' + @LotSN + '] 已经进行过CKD装箱!';
        RETURN -1;
    END;
	
    SELECT TOP 1
            @MProductName = prdname, @MProductId = b.ProductId
    FROM    dbo.Product a ( NOLOCK )
    INNER JOIN @TempLotSN b ON b.ProductId = a.ProductId;
   

	-- 订单需求数
    SELECT  @MOReqQty = SUM(b.ItemQtyRequired)
    FROM    dbo.MO a ( NOLOCK )
    INNER JOIN @TempMOName t ON t.MOId = a.MOId
    INNER JOIN dbo.MOItem b ( NOLOCK ) ON b.MOId = a.MOId
    WHERE   b.ProductId = @MProductId;

    SELECT  @InBoxQty = SUM(LotQty)
    FROM    dbo.CKDPacking a ( NOLOCK )
    WHERE   a.SOId = @SOId AND ProductID = @MProductId;

    SELECT  @LotQty = SUM(LotQty)
    FROM    @TempLotSN; 

		--LotSN 是否属于当前订单
    IF ISNULL(@InBoxQty, 0) + ISNULL(@LotQty, 0) > ISNULL(@MOReqQty, 0)
    BEGIN
        SELECT  '' AS LotSN;
        SET @I_ReturnMessage = 'ServerMessage:say{Erorr.wav} 总共装箱的数量超出需求数 !';
        RETURN -1;
    END;

	-- 生成单号
    DECLARE CursorDocNo CURSOR
    FOR
    SELECT  Seq
    FROM    @TempLotSN;
    OPEN CursorDocNo;
    FETCH NEXT FROM CursorDocNo 
		INTO @Seq;
    WHILE @@FETCH_STATUS = 0
    BEGIN	
        EXEC SysGetObjectPKId
            '' ,
            'CKDPacking' ,
            @CKDPackingId OUTPUT;
		
        UPDATE  @TempLotSN
        SET     DocNo = @CKDPackingId
        WHERE   Seq = @Seq;                 
			
        FETCH NEXT FROM CursorDocNo 
			INTO @Seq;
    END;
    CLOSE CursorDocNo;
    DEALLOCATE CursorDocNo;	

    INSERT  INTO dbo.CKDPacking ( CKDPackingId, CKDBoxSN, MBoxSN, SOId, LotId, LotSN, ProductID, LotQty, CreateDate )
            SELECT  DocNo, @CKDBoxSN AS CKDBoxSN, BoxSN, @SOId AS SOId, LotId, LotSN, ProductId, LotQty,
                    GETDATE() AS CreateDate
            FROM    @TempLotSN;

    UPDATE  a
    SET     a.IsIssueToPickingList = 1, a.isissued = 1, a.issuedoperator = @Operator, a.ReceiveUserId = 'IsIsued',
            a.SendUserId = @I_OrBitUserId
    FROM    dbo.WW_RMInventory a
    INNER JOIN @TempLotSN b ON b.WWId = a.WWId;   

    SELECT  '' AS LotSN, @CKDBoxSN AS CKDBoxSN, @MOReqQty AS MOReqQty, @LotQty + ISNULL(@InBoxQty, 0) AS LotQty,
            @MProductName AS ProductName;
		
    SET @I_ExceptionFieldName = 'LotSN';
    SET @I_ReturnMessage = 'ServerMessage: 请扫描下一个物料!';

    RETURN 0;	
	
END;





