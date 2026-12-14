-- =============================================
-- Author:		<Wang RT>
-- Create date: <2025-05-30>
-- Description: 同步瑞谷调拨单
-- =============================================
CREATE PROCEDURE [dbo].[Sync_CopyProductAllotData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @ProductAllotName NVARCHAR(50) = ''
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @VendorId CHAR(12) = '';
    DECLARE @FactoryId CHAR(12) = '';
    DECLARE @VendorDeliveryId CHAR(12) = '';

    DECLARE @WorkcenterName NVARCHAR(50) = '';
    DECLARE @VendorDeliveryName NVARCHAR(50) = '';

    DECLARE @VendorDeliveryDescription NVARCHAR(200) = '';

    DECLARE @Url NVARCHAR(200) = '';
    DECLARE @Json NVARCHAR(MAX) = '';
    DECLARE @ReturnJson NVARCHAR(MAX) = '';

    DECLARE @result INT = -1;
    DECLARE @Seq INT = 0;
    DECLARE @CreateDate DATETIME;  -- 本次头插入时间，用于并发重复插入后的去重裁决

    DECLARE @TempVendorDelivery TABLE
        (
          VendorDeliveryName NVARCHAR(50) DEFAULT '' ,
          VendorDeliveryDescription NVARCHAR(200) DEFAULT '' ,
          FactoryName NVARCHAR(50) DEFAULT '' ,
          WorkcenterName NVARCHAR(50) DEFAULT '' ,
          FactoryId CHAR(12) DEFAULT '' ,
          VendorId CHAR(12) DEFAULT ''
        );

    DECLARE @TempVendorDeliveryItem TABLE
        (
          Seq INT DEFAULT 0 ,
          LineSequence NVARCHAR(50) DEFAULT '' ,
          ProductName NVARCHAR(50) DEFAULT '' ,
          ItemQtyDelivery DECIMAL(18, 4) DEFAULT 0 ,
          UOMName NVARCHAR(50) DEFAULT '' ,
          ProductId CHAR(12) DEFAULT '' ,
          DeliveryUOMId CHAR(12) DEFAULT '' ,
          VendorId CHAR(12) DEFAULT '' ,
          WorkcenterName NVARCHAR(50) DEFAULT '' ,
          VendorDeliveryItemId CHAR(12) DEFAULT '' ,
          VendorDeliveryId CHAR(12) DEFAULT ''
        );

    DECLARE @TempVendorDeliveryItemLot TABLE
        (
          Seq INT DEFAULT 0 ,
          LineSequence NVARCHAR(50) DEFAULT '' ,
          ProductName NVARCHAR(50) DEFAULT '' ,
          LotSN NVARCHAR(50) DEFAULT '' ,
          BoxSN NVARCHAR(50) DEFAULT '' ,
          LotQty DECIMAL(18, 4) DEFAULT 0 ,
          UOMName NVARCHAR(50) DEFAULT '' ,
          WorkcenterName NVARCHAR(50) DEFAULT '' ,
          ProductionLotNO NVARCHAR(50) DEFAULT '' ,
          ProductionDateCode NVARCHAR(50) DEFAULT '' ,
          VendorName NVARCHAR(50) DEFAULT '' ,
          POName NVARCHAR(50) DEFAULT '' ,
          POItemSequence NVARCHAR(50) DEFAULT '' ,
          ProductId CHAR(12) DEFAULT '' ,
          VendorId CHAR(12) DEFAULT '' ,
          WorkcenterId CHAR(12) DEFAULT '' ,
          VendorDeliveryItemLotId CHAR(12) DEFAULT '' ,
          VendorDeliveryItemId CHAR(12) DEFAULT '' ,
          VendorDeliveryId CHAR(12) DEFAULT ''
        );

    DECLARE @TempPKId TABLE
        (
          Seq INT DEFAULT 0 ,
          PKId CHAR(12) DEFAULT ''
        );
    
    IF EXISTS ( SELECT  1
                FROM    dbo.VendorDelivery WITH ( NOLOCK )
                WHERE   VendorDeliveryName = @ProductAllotName )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:调拨单已存在，请勿重复操作！';
        RETURN -1;
    END;

    SET @Url = 'http://172.16.8.220:8021/api/system/oa/call_procedure';
    SET @Json = '{"system": "000054","functionName": "API_GetProductAllotData","import":{"ProductAllotName":"' + @ProductAllotName + '"}}';

    EXEC dbo.Interface_CallAPIService
        @I_ReturnMessage = @I_ReturnMessage OUTPUT , -- nvarchar(max)
        @SystemType = 1 , -- int
        @Url = @Url , -- nvarchar(200)
        @Auth = N'token' , -- nvarchar(10)
        @Headers = N'' , -- nvarchar(500)
        @DataSourceId = N'' , -- nvarchar(10)
        @ReqMethod = N'POST' , -- nvarchar(10)
        @Json = @Json , -- nvarchar(max)
        @ReturnJson = @ReturnJson OUTPUT; -- nvarchar(max)

		PRINT @ReturnJson



    SELECT  @result = Value
    FROM    OPENJSON(@ReturnJson, '$.data')
    WHERE   [Key] = 'result';

    IF @result = 0
    BEGIN

        INSERT  INTO @TempVendorDelivery ( VendorDeliveryName, VendorDeliveryDescription, FactoryName, WorkcenterName )
                SELECT  ProductAllotName, ProductAllotDescription, FactoryName, WorkcenterName
                FROM    OPENJSON(@ReturnJson, '$.data.data.head')
				WITH 
				(
					ProductAllotName NVARCHAR(50) '$.ProductAllotName',
					ProductAllotDescription NVARCHAR(200) '$.ProductAllotDescription',
					FactoryName NVARCHAR(50) '$.FactoryName',
					WorkcenterName NVARCHAR(50) '$.WorkcenterName'
				);

        INSERT  INTO @TempVendorDeliveryItem ( LineSequence, ProductName, ItemQtyDelivery, UOMName )
                SELECT  ItemSequence, ProductName, RealAllotQty, UOMName
                FROM    OPENJSON(@ReturnJson, '$.data.data.item')
				WITH 
				(
					ItemSequence NVARCHAR(50) '$.ItemSequence',
					ProductName NVARCHAR(50) '$.ProductName',
					RealAllotQty DECIMAL(18,4) '$.RealAllotQty',
					UOMName NVARCHAR(50) '$.UOMName'
				);

        INSERT  INTO @TempVendorDeliveryItemLot ( LineSequence, ProductName, LotSN, BoxSN, LotQty, UOMName,
                                                  WorkcenterName, ProductionLotNO, ProductionDateCode, VendorName,
                                                  POName, POItemSequence )
                SELECT  ItemSequence, ProductName, LotSN, BoxSN, Qty, UOMName, WorkcenterName, ProductionLotNO,
                        ProductionDate, VendorName, POName, POItemSequence
                FROM    OPENJSON(@ReturnJson, '$.data.data.item2')
				WITH 
				(
					ItemSequence NVARCHAR(50) '$.ItemSequence',
					ProductName NVARCHAR(50) '$.ProductName',
					LotSN NVARCHAR(50) '$.LotSN',
					BoxSN NVARCHAR(50) '$.BoxSN',
					Qty DECIMAL(18,4) '$.Qty',
					UOMName NVARCHAR(50) '$.UOMName',
					WorkcenterName NVARCHAR(50) '$.WorkcenterName',
					ProductionLotNO NVARCHAR(50) '$.ProductionLotNO',
					ProductionDate NVARCHAR(50) '$.ProductionDate',
					VendorName NVARCHAR(50) '$.VendorName',
					POName NVARCHAR(50) '$.POName',
					POItemSequence NVARCHAR(50) '$.POItemSequence'
				);

        UPDATE  a
        SET     a.FactoryId = b.FactoryId
        FROM    @TempVendorDelivery a
        INNER JOIN dbo.Factory b ON b.FactoryName = a.FactoryName;

        UPDATE  a
        SET     a.ProductId = b.ProductId
        FROM    @TempVendorDeliveryItem a
        INNER JOIN dbo.Product b ON b.prdname = a.ProductName;

        UPDATE  a
        SET     a.DeliveryUOMId = b.UOMId
        FROM    @TempVendorDeliveryItem a
        INNER JOIN dbo.UOM b ON b.UOMName = a.UOMName;

        UPDATE  a
        SET     a.ProductId = b.ProductId
        FROM    @TempVendorDeliveryItemLot a
        INNER JOIN dbo.Product b ON b.prdname = a.ProductName;

        UPDATE  a
        SET     a.WorkcenterId = b.WorkcenterId
        FROM    @TempVendorDeliveryItemLot a
        INNER JOIN dbo.Workcenter b ON b.WorkcenterName = a.WorkcenterName;

        SELECT TOP 1
                @WorkcenterName = WorkcenterName, @VendorDeliveryName = VendorDeliveryName,
                @VendorDeliveryDescription = VendorDeliveryDescription, @FactoryId = FactoryId
        FROM    @TempVendorDelivery;

        SELECT  @VendorId = VendorId
        FROM    dbo.Vendor
        WHERE   VendorName = 'RMTCKJ';

        IF EXISTS ( SELECT  1
                    FROM    @TempVendorDeliveryItem
                    WHERE   ISNULL(ProductId, '') = '' )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:料号在系统中不存在！';
            RETURN -1;
        END; 

        -- 去重改造：不再删除/搬移库里已有的批号，只补插不存在的批号，避免并发重复同步时把批号从上一个头挪走

        SET @CreateDate = GETDATE();

        EXEC [dbo].[SysGetObjectPKId]
            '' ,
            'VendorDelivery' ,
            @VendorDeliveryId OUTPUT;

        INSERT  INTO dbo.VendorDelivery ( VendorDeliveryId, VendorDeliveryName, VendorDeliveryDescription, VendorId,
                                          VendorDeliveryStatus, VendorDeliveryType, FactoryId, DeleteFlag, IsSRM,
                                          ApproveUserId, ApproveUser, ApproveDate, CreateUserId, CreateUser, CreateDate,
                                          BillsType, remarks )
        VALUES  ( @VendorDeliveryId, @VendorDeliveryName, @VendorDeliveryDescription, @VendorId, '00', 'RGDB',
                  @FactoryId, '', 0, 'SUR1000005VE', 'API001', @CreateDate, 'SUR1000005VE', 'API001', @CreateDate, '调拨入库',
                  '瑞谷工序委外调拨入库' );

        UPDATE  @TempVendorDeliveryItem
        SET     VendorDeliveryId = @VendorDeliveryId, VendorId = @VendorId, WorkcenterName = @WorkcenterName;

        UPDATE  @TempVendorDeliveryItem
        SET     Seq = @Seq, @Seq = @Seq + 1;

        INSERT  INTO @TempPKId ( Seq, PKId )
                EXEC dbo.SysGetBatchObjectPKId
                    @ObjectId = '' ,
                    @ObjectName = N'VendorDeliveryItem' ,
                    @RowCount = @Seq;

        UPDATE  a
        SET     a.VendorDeliveryItemId = b.PKId
        FROM    @TempVendorDeliveryItem a
        INNER JOIN @TempPKId b ON b.Seq = a.Seq;

        UPDATE  a
        SET     a.VendorDeliveryItemId = b.VendorDeliveryItemId
        FROM    @TempVendorDeliveryItemLot a
        INNER JOIN @TempVendorDeliveryItem b ON b.LineSequence = a.LineSequence;

        INSERT  INTO dbo.VendorDeliveryItem ( VendorDeliveryItemId, VendorDeliveryId, LineSequence,
                                              VendorDeliveryItemStatus, POId, POItemId, VendorId, ProductId,
                                              RequiredDeliveryDate, ItemQtyDelivery, ItemQtyReceived, ItemQtyRejected,
                                              DeliveryUOMId, DeleteFlag, CreateDate, Lgort, Remark, remarks )
                SELECT  VendorDeliveryItemId, VendorDeliveryId, LineSequence, '00', '', '', VendorId, ProductId,
                        GETDATE(), ItemQtyDelivery, 0, 0, DeliveryUOMId, '', GETDATE(), WorkcenterName, '瑞谷工序委外调拨入库',
                        '瑞谷工序委外调拨入库'
                FROM    @TempVendorDeliveryItem;

        UPDATE  @TempVendorDeliveryItemLot
        SET     VendorId = @VendorId;

        SET @Seq = 0;
        DELETE  FROM @TempPKId;

        UPDATE  @TempVendorDeliveryItemLot
        SET     Seq = @Seq, @Seq = @Seq + 1;

        INSERT  INTO @TempPKId ( Seq, PKId )
                EXEC dbo.SysGetBatchObjectPKId
                    @ObjectId = '' ,
                    @ObjectName = N'VendorDeliveryItemLot' ,
                    @RowCount = @Seq;

        UPDATE  a
        SET     a.VendorDeliveryItemLotId = b.PKId
        FROM    @TempVendorDeliveryItemLot a
        INNER JOIN @TempPKId b ON b.Seq = a.Seq;

        INSERT  INTO dbo.VendorDeliveryItemLot ( VendorDeliveryItemLotId, VendorDeliveryItemId, LotSN, LotQty, LotStatus,
                                                 BoxSN, POId, POItemId, VendorId, ProductionLotNO, ProductionDateCode,
                                                 DeliveryBatch, WorkcenterId, IsCancel, ApplyUser, CreateUserId,
                                                 CreateDate, Productid, DeleteFlag, ProcessProc )
                SELECT  VendorDeliveryItemLotId, VendorDeliveryItemId, LotSN, LotQty, '1', BoxSN, '', '', VendorId,
                        ProductionLotNO, ProductionDateCode, @VendorDeliveryName, WorkcenterId, 0, 'API001',
                        'SUR1000005VE', GETDATE(), ProductId, '', 'Sync_CopyProductAllotData'
                FROM    @TempVendorDeliveryItemLot a
                WHERE   a.LotSN <> ''
                  AND NOT EXISTS ( SELECT 1
                                   FROM   dbo.VendorDeliveryItemLot e WITH ( NOLOCK )
                                   WHERE  e.LotSN = a.LotSN AND ISNULL(e.DeleteFlag, '') NOT IN ( 'X', '1' ) );

        -- 并发去重：若同单号已存在更早（CreateDate 更早，或同一时刻 ID 更小）的有效单据，说明本次是重复执行，回退本次自己建的 头/行/批号
        IF EXISTS ( SELECT 1
                    FROM   dbo.VendorDelivery x WITH ( NOLOCK )
                    WHERE  x.VendorDeliveryName = @VendorDeliveryName
                      AND  x.VendorDeliveryId <> @VendorDeliveryId
                      AND  ISNULL(x.DeleteFlag, '') NOT IN ( 'X', '1' )
                      AND  ( x.CreateDate < @CreateDate
                             OR ( x.CreateDate = @CreateDate AND x.VendorDeliveryId < @VendorDeliveryId ) ) )
        BEGIN
            DELETE  l
            FROM    dbo.VendorDeliveryItemLot l
            INNER JOIN dbo.VendorDeliveryItem i ON i.VendorDeliveryItemId = l.VendorDeliveryItemId
            WHERE   i.VendorDeliveryId = @VendorDeliveryId;

            DELETE  dbo.VendorDeliveryItem
            WHERE   VendorDeliveryId = @VendorDeliveryId;

            DELETE  dbo.VendorDelivery
            WHERE   VendorDeliveryId = @VendorDeliveryId;

            SET @I_ReturnMessage = 'ServerMessage:调拨单[' + @ProductAllotName + ']已存在，本次重复同步已回退！';
            RETURN -1;
        END;

        SET @I_ReturnMessage = 'ServerMessage:调拨单[' + @ProductAllotName + ']同步成功！';
        RETURN 0;
    END;

    SET @I_ReturnMessage = 'ServerMessage:调拨单[' + @ProductAllotName + ']同步失败！';
    RETURN -1;

END;