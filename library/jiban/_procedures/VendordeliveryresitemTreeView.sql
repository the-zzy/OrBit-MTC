-- delete from vendordeliveryres
-- =============================================
-- Author:		<yf1002>
-- Create date: <11 17 2017  6:14PM>
-- Description:	为Vendordeliveryresitem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendordeliveryresitemTreeView]
    @I_Sender NVARCHAR(200) = '' ,--客户端执行按钮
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
    DECLARE @delivername NVARCHAR(50);
    DECLARE @qty FLOAT;
    DECLARE @sql2 VARCHAR(MAX)= '';
	DECLARE @tsumActual DECIMAL(18,4)=0;
    CREATE TABLE #srminf
        (
          srmlineid BIGINT ,
          receivedqty DECIMAL(18, 4)
        );
    DECLARE @srmlineid VARCHAR(MAX)= '';

	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	 --select top 1 * from vendordeliveryresitem
	 --SELECT * FROM vendordeliveryres WHERE Deliveryordername ='KMJ01/2020070036'
	 --alter table vendordeliveryres add IQCMove bit
    IF @I_Sender = 'IQCPOST'
    BEGIN
	   --if isnull(@I_ParentPKId,'') = ''
	  -- begin
        SET @I_ReturnMessage = 'ServerMessage:没有找到要送到IQC 的单号!';
        RETURN -1;
	   --end
        SELECT  @qty = DeliveryQty, @delivername = Deliveryordername
        FROM    VendorDeliveryRes
        WHERE   VendorDeliveryResID = @I_ParentPKId;
        UPDATE  VendorDeliveryRes
        SET     IQCMove = 1
        WHERE   VendorDeliveryResID = @I_ParentPKId;
        SET @I_ReturnMessage = 'ServerMessage:送货单号：［' + @delivername + '],数量： [' + CAST(ISNULL(@qty, 0) AS CHAR) + ']';
        RETURN 0;
    END;




    IF @I_ParentPKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
	     
			   
        UPDATE  a
        SET     a.DeliveryQty = b.deliveryqty, a.ReceivedQty = b.ReceivedQty, a.rejectqty = b.rejectqty
        FROM    dbo.VendorDeliveryRes a
        INNER JOIN (
                     SELECT Vendordeliveryresid, SUM(DeliveryQty) AS deliveryqty,
                            SUM(ISNULL(ReceivedQty, 0)) AS receivedqty, SUM(ISNULL(RejectQty, 0)) AS rejectqty
                     FROM   dbo.Vendordeliveryresitem
                     WHERE  Vendordeliveryresid = @I_ParentPKId
                     GROUP BY Vendordeliveryresid
                   ) b ON a.VendorDeliveryResID = a.VendorDeliveryResID
        WHERE   a.VendorDeliveryResID = @I_ParentPKId;

		-- Add by Wang AL 2020.11.06
        DECLARE @TempSAPQty TABLE
            (
              Vendordeliveryresitemid VARCHAR(20) ,
              SAPQty NUMERIC(18, 4)
            );

        INSERT  INTO @TempSAPQty ( Vendordeliveryresitemid, SAPQty )
                SELECT  m.Vendordeliveryresitemid, SUM(t.CheckQty) SAPQty
                FROM    dbo.Vendordeliveryresitem m ( NOLOCK )
                INNER JOIN (
                             SELECT a.VendorDeliveryresID, a.Productid, a.CheckQty
                             FROM   dbo.IQCCheckinLot a ( NOLOCK )
                             WHERE  a.VendorDeliveryresID = @I_ParentPKId AND a.IsSAP = 1 AND a.CheckQty > 0
                           ) t ON t.VendorDeliveryresID = m.Vendordeliveryresid AND t.Productid = m.Productid
                GROUP BY m.Vendordeliveryresitemid;

        UPDATE  b
        SET     b.Status = '入库完成'
        FROM    @TempSAPQty a
        INNER JOIN Vendordeliveryresitem b ON b.Vendordeliveryresitemid = a.Vendordeliveryresitemid
        WHERE   b.DeliveryQty = a.SAPQty;

		   
        IF EXISTS ( SELECT TOP 1
                            1
                    FROM    dbo.VendorDeliveryRes a WITH ( NOLOCK )
                    INNER JOIN dbo.VendorDeliveryItem c WITH ( NOLOCK ) ON c.vendordeliveryresid = a.VendorDeliveryResID
                    INNER JOIN dbo.VendorDelivery b WITH ( NOLOCK ) ON b.VendorDeliveryId = c.VendorDeliveryId
                    WHERE   a.VendorDeliveryResID = @I_ParentPKId AND LEFT(b.VendorDeliveryName, 1) IN ( '1', '2' ) AND ISNULL(c.SrmLineID,
                                                                                                        '') = '' )
        BEGIN
            UPDATE  VendorDeliveryItem
            SET     @srmlineid = @srmlineid + CASE WHEN @srmlineid <> '' THEN ',''''' + RTRIM(SrmLineID) + ''''''
                                                   ELSE '（''''' + RTRIM(SrmLineID) + ''''''
                                              END
            WHERE   vendordeliveryresid = @I_ParentPKId AND ISNULL(SrmLineID, '') <> '';
				
            SET @srmlineid = @srmlineid + '）';
            SET @sql2 = 'insert into #srminf ( srmlineid, receivedqty ) select * from Openquery (MTCSRM,'' SELECT SHIPMENT_LINE_ID,REPORT_QTY FROM  shipment_line
				WHERE   SHIPMENT_LINE_ID IN  ' + RTRIM(@srmlineid) + ''') ';
			 --   PRINT @sql2
            EXEC(@sql2);

            UPDATE  a
            SET     a.SrmPost = ISNULL(b.receivedqty, 0)
            FROM    dbo.VendorDeliveryItem a
            INNER JOIN #srminf b ON b.srmlineid = a.SrmLineID;

        END;


        SELECT  b.Vendordeliveryresitemid, a.Deliveryordername AS '收货单号', c.VendorName, d.ProductName AS productname,
                b.Status, CAST(b.DeliveryQty AS FLOAT) AS 交货单数量, t1.scanqty AS scanqty,
                CAST(b.ReceivedQty AS FLOAT) AS 点收数量, CAST(b.RejectQty AS FLOAT) AS ItemQtyRejected,
                CAST(b.IQCQTY AS FLOAT) AS QC确认数量, f.IQCOrder AS '抽检单', a.Vendorname AS VendorDescription,
                e.ProductDescription, CONVERT(CHAR, b.MoveDate, 23) AS deliverydate,
                CASE WHEN ISNULL(b.ReceivedQty, 0) = 0 THEN '[RowColor:Y4Z]'
                     WHEN ISNULL(b.ReceivedQty, 0) = ISNULL(b.DeliveryQty, 0) THEN '[RowColor:YAZ]'
                END ColorControlId
        INTO    #Temp
        FROM    VendorDeliveryRes a WITH ( NOLOCK )
        INNER JOIN Vendordeliveryresitem b WITH ( NOLOCK ) ON ( b.Vendordeliveryresid = a.VendorDeliveryResID )
        LEFT JOIN Vendor c WITH ( NOLOCK ) ON ( c.VendorId = a.Vendorid )
        LEFT JOIN ProductRoot d WITH ( NOLOCK ) ON ( d.DefaultProductId = b.Productid )
        LEFT JOIN Product e WITH ( NOLOCK ) ON ( e.ProductId = b.Productid )
        LEFT JOIN IQCOrder f WITH ( NOLOCK ) ON ( f.IQCOrderid = b.iqcorderid )
        LEFT JOIN dbo.IQCCheckResult_QMS q WITH ( NOLOCK ) ON q.VendorDeliveryResItemId = b.Vendordeliveryresitemid
        LEFT JOIN (
                    SELECT  Vendordeliveryresitemid, SUM(Lotqty) scanqty
                    FROM    dbo.TmpDeliveryResItem WITH ( NOLOCK )
                    GROUP BY Vendordeliveryresitemid
                  ) t1 ON t1.Vendordeliveryresitemid = b.Vendordeliveryresitemid
        WHERE   b.Vendordeliveryresid = @I_ParentPKId
        ORDER BY a.CreateDate DESC;

        SELECT  b.VendorDeliveryResItemId, MAX(b.IQCCheckResultId) AS IQCCheckResultId
        INTO    #TempMaxId
        FROM    #Temp a
        INNER JOIN dbo.IQCCheckResult_QMS b WITH ( NOLOCK ) ON b.VendorDeliveryResItemId = a.VendorDeliveryResItemId
        GROUP BY b.VendorDeliveryResItemId;

		----------------raoym 2023-11-06-----------------
		--SELECT distinct vdrsId,scanSn INTO #tempBoxSN FROM dbo.VDRSItemLotLog WHERE vdrsId =@I_ParentPKId AND IsNormal=1 --获取点收单实际点收的所有批号数据
		--SELECT b.vdrsId,a.VendorDeliveryResItemid,a.Productid,SUM(a.LotQty) AS actualNum INTO #tempActual FROM dbo.VendorDeliveryItemLot a 
		--INNER JOIN #tempBoxSN b ON (b.vdrsId=a.resid)
		--GROUP BY b.vdrsId,a.Productid,a.VendorDeliveryResItemid

		-------------------------------------------------

        SELECT  DISTINCT
                a.VendorDeliveryResItemId, a.收货单号, a.VendorDeliveryResItemId AS 搜索号, a.Vendorname, a.productname,
				--------raoym---------
                a.交货单数量, a.scanqty AS '待分配数量', a.点收数量 AS '已分配数量', 
				--CASE  WHEN k.actualNum < a.交货单数量 THEN 0
				--ELSE  k.actualNum 
				--END  AS '实际点收数量',
				-------------------
				a.Status,d.Remark, c.SyncDesc AS 'QMS状态', a.ItemQtyRejected,
                a.QC确认数量, a.抽检单, a.VendorDescription, a.ProductDescription, a.deliverydate AS '送检到QMS', c.IQCCheckResult, a.ColorControlId
        FROM    #Temp a
        LEFT JOIN #TempMaxId b ON b.VendorDeliveryResItemId = a.VendorDeliveryResItemId
		--LEFT JOIN #tempActual k ON k.VendorDeliveryResItemid= a.VendorDeliveryResItemId  --raoym 
        LEFT JOIN dbo.IQCCheckResult_QMS c ON c.IQCCheckResultId = b.IQCCheckResultId
		LEFT JOIN dbo.ProductRemark d ON a.productname=d.prdname


        RETURN 0; 
    END;

    IF @I_PKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        SELECT  b.Vendordeliveryresitemid, a.Deliveryordername AS '收货单号', c.VendorName, d.ProductName AS productname,
                b.Status, q.SyncDesc AS 'QMS状态', CAST(b.DeliveryQty AS FLOAT) AS 交货单数量, t1.scanqty AS '扫描数量',
                CAST(b.ReceivedQty AS FLOAT) AS 点收数量, CAST(b.RejectQty AS FLOAT) AS '验退数量',
                CAST(b.IQCQTY AS FLOAT) AS QC确认数量, f.IQCOrder AS '抽检单', a.Vendorname AS VendorDescription,
                e.ProductDescription, CONVERT(CHAR, a.CreateDate, 23) AS deliverydate, q.IQCCheckResult, 
                CASE WHEN ISNULL(b.ReceivedQty, 0) = 0 THEN '[RowColor:Y4Z]'
                     WHEN ISNULL(b.ReceivedQty, 0) = ISNULL(b.DeliveryQty, 0) THEN '[RowColor:YAZ]'
                END ColorControlId
        FROM    VendorDeliveryRes a WITH ( NOLOCK )
        INNER JOIN Vendordeliveryresitem b WITH ( NOLOCK ) ON ( b.Vendordeliveryresid = a.VendorDeliveryResID )
        LEFT JOIN Vendor c WITH ( NOLOCK ) ON ( c.VendorId = a.Vendorid )
        LEFT JOIN ProductRoot d WITH ( NOLOCK ) ON ( d.DefaultProductId = b.Productid )
        LEFT JOIN Product e WITH ( NOLOCK ) ON ( e.ProductId = b.Productid )
        LEFT JOIN IQCOrder f WITH ( NOLOCK ) ON ( f.IQCOrderid = b.iqcorderid )
        LEFT JOIN dbo.IQCCheckResult_QMS q WITH ( NOLOCK ) ON q.VendorDeliveryResItemId = b.Vendordeliveryresitemid
        LEFT JOIN (
                    SELECT  Vendordeliveryresitemid, SUM(Lotqty) scanqty
                    FROM    dbo.TmpDeliveryResItem WITH ( NOLOCK )
                    GROUP BY Vendordeliveryresitemid
                  ) t1 ON t1.Vendordeliveryresitemid = b.Vendordeliveryresitemid
        WHERE   b.Vendordeliveryresitemid = @I_PKId
        ORDER BY a.CreateDate DESC;
        RETURN 0;
    END;
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.Vendordeliveryresitem INNER JOIN
			--			dbo.WorkflowStep ON dbo.Vendordeliveryresitem.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.Vendordeliveryresitem.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.Vendordeliveryresitem INNER JOIN
			--			  dbo.WorkflowStep ON dbo.Vendordeliveryresitem.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.Vendordeliveryresitem.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行
    SELECT  b.Vendordeliveryresitemid, a.Deliveryordername AS '收货单号', c.VendorName, d.ProductName AS productname,
            b.Status, q.SyncDesc AS 'QMS状态', CAST(b.DeliveryQty AS FLOAT) AS 交货单数量, CAST(b.ReceivedQty AS FLOAT) AS 点收数量,
            CAST(b.RejectQty AS FLOAT) AS ItemQtyRejected, CAST(b.IQCQTY AS FLOAT) AS QC确认数量, f.IQCOrder AS '抽检单',
            a.Vendorname AS VendorDescription, e.ProductDescription, CONVERT(CHAR, a.CreateDate, 23) AS deliverydate, q.IQCCheckResult,
            CASE WHEN ISNULL(b.ReceivedQty, 0) = 0 THEN '[RowColor:Y4Z]'
                 WHEN ISNULL(b.ReceivedQty, 0) = ISNULL(b.DeliveryQty, 0) THEN '[RowColor:YAZ]'
  END ColorControlId
    FROM    VendorDeliveryRes a WITH ( NOLOCK )
    INNER JOIN Vendordeliveryresitem b WITH ( NOLOCK ) ON ( b.Vendordeliveryresid = a.VendorDeliveryResID )
    LEFT JOIN Vendor c WITH ( NOLOCK ) ON ( c.VendorId = a.Vendorid )
    LEFT JOIN ProductRoot d WITH ( NOLOCK ) ON ( d.DefaultProductId = b.Productid )
    LEFT JOIN Product e WITH ( NOLOCK ) ON ( e.ProductId = b.Productid )
    LEFT JOIN IQCOrder f WITH ( NOLOCK ) ON ( f.IQCOrderid = b.iqcorderid )
    LEFT JOIN dbo.IQCCheckResult_QMS q WITH ( NOLOCK ) ON q.VendorDeliveryResItemId = b.Vendordeliveryresitemid
    ORDER BY a.CreateDate DESC;
    RETURN 0;
END;












