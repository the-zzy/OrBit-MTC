/*

EXEC dbo.MaterialIssuanceQtyTreeView
    @I_ReturnMessage = N'' , -- nvarchar(max)
    @I_LanguageId = '' , -- char(1)
    @I_PlugInCommand = '' , -- varchar(5)
    @I_FiltCondition = N'' , -- nvarchar(max)
    @I_OrBitUserId = '' , -- char(12)
    @I_OrBitUserName = N'' , -- nvarchar(100)
    @I_ResourceId = '' , -- char(12)
    @I_ResourceName = N'' , -- nvarchar(100)
    @I_PKId = '' , -- char(12)
    @I_ParentPKId = 'MTLC000016WK' , -- char(12)
    @I_Parameter = N'' -- nvarchar(100)
*/

-- =============================================
-- Author:		<andraw>
-- Create date: <07  6 2016  6:25PM>
-- Description:	为_Ls创建导航树视图
-- =============================================
CREATE PROCEDURE dbo.WW_RMinventoryQtyTreeView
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
    BEGIN TRY

        IF @I_PKId <> ''
        BEGIN
			
            SELECT  a.WWId, a.ReceiveDate AS '点收日期', a.BoxSN, a.LotSN, a.LotQty, c.VendorName, b.prdname AS ProductName,
                    a.ProductionDateCode, a.ProductionLotNO AS '批次号', b.WHPerson, d.PersonName, a.CellName
            FROM    dbo.WW_RMInventory a
            LEFT JOIN dbo.Product b ON b.ProductId = a.ProductId
            LEFT JOIN dbo.Vendor c ON c.VendorId = a.VendorId
            LEFT JOIN dbo.PersonInfo d ON d.PersonNumber = b.WHPerson
            WHERE   a.WWId = @I_PKId;

            RETURN 0;
        END;

		
        DECLARE @StartTime DATETIME = GETDATE();
        DECLARE @endTime DATETIME= GETDATE();

        CREATE TABLE #TempNoputCell
            (
              id BIGINT IDENTITY(1, 1) ,
              WWId CHAR(12) ,
              lotsn NVARCHAR(50) ,
              LotQty DECIMAL(18, 4) ,--raoym 20231215
              boxsn NVARCHAR(50) ,
              Productid VARCHAR(12) ,
              ProductDateCode NVARCHAR(50) ,
              ProductLotno NVARCHAR(50) ,
              Vendorid VARCHAR(12) ,
              Receiveddate DATETIME ,
              cellname VARCHAR(30) ,
              VendordeliveryName VARCHAR(30) ,
              Linesequence VARCHAR(10) ,
              Vendordeliveryitemid VARCHAR(12) ,
              Vendordeliveryid VARCHAR(12) ,
              cellid VARCHAR(12) ,
              IsChecking BIT ,
              Vendordeliveryresitemid VARCHAR(12) ,
              Vendordelvieryresid VARCHAR(12) ,
              Vendordelvierresname VARCHAR(50)
            );
        --CREATE INDEX idx_boxsn ON #TempNoputCell(boxsn);
        --CREATE INDEX idx_Vendordeliveryitemid ON #TempNoputCell(Vendordeliveryid);



        INSERT  INTO #TempNoputCell ( WWId, lotsn, LotQty, boxsn, Productid, ProductDateCode, ProductLotno, Vendorid,
                                      Receiveddate, cellname, Vendordeliveryitemid, Linesequence, cellid, IsChecking,
                                      Vendordeliveryresitemid, Vendordelvieryresid )
                SELECT DISTINCT
                        b.WWId, a.LotSN, a.LotQty, a.BoxSN, a.Productid, a.ProductionDateCode, a.ProductionLotNO,
                        a.VendorId, a.ReceiveDate, b.CellName, a.VendorDeliveryItemId, '' AS Linesequence, '' AS cellid,
                        0, a.VendorDeliveryResItemid, a.VendorDeliveryResid
                FROM    dbo.VendorDeliveryItemLot a WITH ( NOLOCK )
                INNER JOIN WW_RMInventory b WITH ( NOLOCK ) ON b.LotSN = a.LotSN  --AND ISNULL(b.CellName,'')='' --raoym 20231212
                WHERE   b.IsIssueToPickingList = 0 AND a.ReceiveDate >= DATEADD(DAY, -30, GETDATE()) AND a.LotSN LIKE 'R%' AND a.LotQty > 0 AND a.IsCancel = 0 AND ISNULL(b.CellId,
                                                                                                        '') = '' AND ISNULL(a.CellId,
                                                                                                        '') = '';  -- AND b.remark NOT LIKE 'MPA%' -- AND ISNULL(a.CellId,'')='' Add by Wang AL 2023.02.28 VendorDeliveryItemLot 表中为手工PDA上架。  
			

			--raoym 20231219  拆分记录删除--
        DELETE  FROM #TempNoputCell
        FROM    #TempNoputCell a
        INNER JOIN dbo.MLotSplitRecord b WITH ( NOLOCK ) ON b.SplitLotSN = a.lotsn;
        DELETE  FROM #TempNoputCell
        FROM    #TempNoputCell a
        INNER JOIN dbo.MLotSplitRecord b WITH ( NOLOCK ) ON b.LotSN = a.lotsn;

		-- Add by Wang AL 2023.12.28 操作过的排除  
        DELETE  a
        FROM    #TempNoputCell a
        LEFT JOIN dbo.LotTrack b WITH ( NOLOCK ) ON b.LotSN = a.lotsn
        WHERE   b.TxnCode IN ( N'备料下架', '物料下架', N'仓库-物料上架', N'退料操作', N'发料下架扫描' ) OR b.BillsType IN ( 'PDA上架' );
       
        -- add by LZH 2024.01.06 AGV记录删除
        DELETE  a
        FROM    #TempNoputCell a
        LEFT JOIN AGVTaskInstructItem b WITH ( NOLOCK ) ON a.boxsn = b.SN
        WHERE   b.IsAGVMoveCell IN ( 1, 3 );
       
        DELETE  a
        FROM    #TempNoputCell a
        LEFT JOIN AGVTaskInstructItem b WITH ( NOLOCK ) ON a.lotsn = b.SN
        WHERE   b.IsAGVMoveCell IN ( 1, 3 );

		-- raoym 20240111  已下架的删除-------------
        DELETE  a
        FROM    #TempNoputCell a
        LEFT JOIN dbo.WW_RMInventory b WITH ( NOLOCK ) ON a.lotsn = b.LotSN
        WHERE   b.CreateDate > DATEADD(DAY, -60, GETDATE()) AND remark LIKE 'MPA%';
		

        UPDATE  a
        SET     a.IsChecking = IIF(b.IQCQTY > 0, 1, 0)
        FROM    #TempNoputCell a
        INNER JOIN dbo.Vendordeliveryresitem b ON b.Vendordeliveryresitemid = a.Vendordeliveryresitemid;

        UPDATE  a
        SET     a.Vendordelvierresname = b.Deliveryordername
        FROM    #TempNoputCell a
        INNER JOIN dbo.VendorDeliveryRes b ON b.VendorDeliveryResID = a.Vendordelvieryresid;
 

        UPDATE  a
        SET     a.VendordeliveryName = c.VendorDeliveryName, a.Linesequence = b.LineSequence
        FROM    #TempNoputCell a
        INNER JOIN dbo.VendorDeliveryItem b ON b.VendorDeliveryItemId = a.Vendordeliveryitemid
        INNER JOIN dbo.VendorDelivery c ON c.VendorDeliveryId = b.VendorDeliveryId;

        INSERT  INTO dbo.DEBUG ( TXT, CREATEDATE, PROCNAME, remark2, remark1, remark3 )
        VALUES  ( '111',       -- TXT - nvarchar(2000)
                  GETDATE(), -- CREATEDATE - datetime
                  N'WW_RMinventoryQtyTreeView',       -- PROCNAME - nvarchar(50)
                  NULL,      -- remark2 - decimal(18, 4)
                  NULL,      -- remark1 - decimal(18, 4)
                  @I_ResourceName        -- remark3 - nvarchar(500)
                  );

        SELECT  a.WWId, a.Receiveddate AS '点收日期', boxsn, lotsn, a.LotQty, c.VendorName, b.prdname AS Productname,
                a.ProductDateCode, a.ProductLotno AS '批次号', d.WHPerson, e.PersonName, a.cellname, a.VendordeliveryName,
                a.Linesequence, a.Vendordelvierresname '点收单号', b.ProductDescription
        FROM    #TempNoputCell a WITH ( NOLOCK )
        INNER JOIN Product b WITH ( NOLOCK ) ON b.ProductId = a.Productid
        LEFT JOIN Vendor c WITH ( NOLOCK ) ON c.VendorId = a.Vendorid
        LEFT JOIN Product d WITH ( NOLOCK ) ON d.ProductId = a.Productid
        LEFT JOIN dbo.PersonInfo e WITH ( NOLOCK ) ON e.PersonNumber = d.WHPerson --raoym 20231214--
        WHERE   a.Receiveddate >= '2023-03-01' AND ISNULL(a.cellname, '') = '';	--raoym 20231212 过滤库位非空值的数据	

	 
        SET @endTime = GETDATE();

        SET @I_ReturnMessage = '刷新完成,耗时:' + CONVERT(VARCHAR(50), DATEDIFF(MILLISECOND, @StartTime, @endTime) / 1000.00) + '秒';--此写法可换行 

        INSERT  INTO dbo.DEBUG ( TXT, CREATEDATE, PROCNAME, remark2, remark1, remark3 )
        VALUES  ( CONVERT(VARCHAR(50), DATEDIFF(MILLISECOND, @StartTime, @endTime) / 1000.00),       -- TXT - nvarchar(2000)
                  GETDATE(), -- CREATEDATE - datetime
                  N'WW_RMinventoryQtyTreeView',       -- PROCNAME - nvarchar(50)
                  NULL,      -- remark2 - decimal(18, 4)
                  NULL,      -- remark1 - decimal(18, 4)
                  @I_ResourceName        -- remark3 - nvarchar(500)
                  );
       
    END TRY
    BEGIN CATCH

        SET @I_ReturnMessage = 'ServerMessage:' + CAST(ERROR_LINE() AS NVARCHAR(10)) + ',' + ERROR_MESSAGE();
        RETURN -1;
    END CATCH;
    RETURN 0;
END;


















