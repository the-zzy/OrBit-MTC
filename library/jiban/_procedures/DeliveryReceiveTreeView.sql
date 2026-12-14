
-- =============================================
-- Author:		<yf1002>
-- Create date: <09  5 2022  8:25PM>
-- Description:	为DeliveryReceive创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DeliveryReceiveTreeView]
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
    DECLARE @Deliveryreceivedid VARCHAR(12)= '';
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  *
        FROM    DeliveryReceive
        WHERE   DeliveryReceiveid = @I_PKId; 
        RETURN 0;
    END;

    IF NOT EXISTS ( SELECT  1
                    FROM    DeliveryReceive
                    WHERE   DeliveryDate = CONVERT(CHAR, GETDATE(), 112) )
    BEGIN
        DECLARE @PKID CHAR(12);
        EXEC dbo.SysGetObjectPKId
            @ObjectId = '' ,      -- char(12)
            @ObjectName = N'DeliveryReceive' ,   -- nvarchar(100)
            @PKID = @PKID OUTPUT; -- char(12)
			   
        INSERT  INTO dbo.DeliveryReceive ( DeliveryReceiveid, DeliveryDate, IsPostSap, CreateDate )
        VALUES  ( @PKID, CONVERT(CHAR, GETDATE(), 112), 0, GETDATE() );
    END;
		
	--向前台返回所有的数据时执行
    DECLARE @Deliveryitem TABLE
        (
          DeliveryReceiveid VARCHAR(12) ,
          Vendordelvieryresid VARCHAR(12) ,
          vendordeliveryresitemid VARCHAR(12)
        );

    INSERT  INTO @Deliveryitem ( DeliveryReceiveid, Vendordelvieryresid, vendordeliveryresitemid )
            SELECT  a.DeliveryReceiveid, b.Vendordeliveryresid, b.Vendordeliveryresitemid
            FROM    DeliveryReceive a
            INNER JOIN dbo.Vendordeliveryresitem b ON CONVERT(CHAR, b.MoveDate, 112) = a.DeliveryDate
            WHERE   a.DeliveryDate >= CONVERT(CHAR, GETDATE() - 30, 112) AND b.IsQMS = 1;

    SELECT  a.DeliveryReceiveid, a.DeliveryDate, b.Totalqty, b.OnCellqty AS '已上架', b.Totalqty - b.OnCellqty AS '未上架'
    FROM    DeliveryReceive a
    INNER JOIN (
                 SELECT t1.DeliveryReceiveid, SUM(IIF(ISNULL(t3.CellName, '') <> '', t3.LotQty, 0)) AS OnCellqty,
                        SUM(t2.LotQty) AS Totalqty
                 FROM   @Deliveryitem t1
                 LEFT JOIN dbo.VendorDeliveryItemLot t2 ON t2.VendorDeliveryResItemid = t1.vendordeliveryresitemid AND t2.IsReceiveScan = 1
                 LEFT JOIN dbo.WW_RMInventory t3 ON t3.LotSN = t2.LotSN
                 GROUP BY t1.DeliveryReceiveid
               ) b ON b.DeliveryReceiveid = a.DeliveryReceiveid
    ORDER BY a.DeliveryDate DESC; 

    RETURN 0;
END;

