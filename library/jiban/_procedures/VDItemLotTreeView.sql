-- =============================================
-- Author:		<Mark>
-- Create date: <2020 07 25 >
-- Description:	点收时扫描库位检验完成后确认
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VDItemLotTreeView]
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


    SET @I_ReturnMessage = 'MES服务器卡死,暂停使用';
    RETURN 0;


	--获取登陆用户的工厂和部门
    DECLARE @UFactoryId CHAR(12)= '' ,
        @UDivisionId CHAR(12)= '';

    DECLARE @RowId INT= 1;
    DECLARE @Rows INT = 0;

    DECLARE @Vendordeliveryresitemid CHAR(12) = '';
    DECLARE @ProductName NVARCHAR(100) = '';

    DECLARE @InstorageQty FLOAT = 0;
    DECLARE @UpcellQtyCount INT = 0;
    DECLARE @UpCellStatus NVARCHAR(20) = '';

    DECLARE @ParCreateDate NVARCHAR(20) = '';

    IF OBJECT_ID('tempdb..#VDItemLot') IS NOT NULL
        DROP TABLE #VDItemLot;

    CREATE TABLE #VDItemLot
        (
          Vendordeliveryresitemid CHAR(12) ,
          VendorName NVARCHAR(100) ,
          VendorDescription NVARCHAR(500) ,
          ProductId CHAR(12) ,
          ReceivedQty FLOAT ,
          LotSN NVARCHAR(100) ,
          LotQty FLOAT ,
          InStorageStatus NVARCHAR(20) ,
          InStorageDate NVARCHAR(20) ,
          WHPerson NVARCHAR(50)
        );

	-- 查找库存批号
    IF OBJECT_ID('tempdb..#WWLot') IS NOT NULL
        DROP TABLE #WWLot;

    CREATE TABLE #WWLot
        (
          VendorDeliveryResItemid CHAR(12) ,
          UpCellQty FLOAT ,
          CellName NVARCHAR(50)
        );

	-- 定义结果临时表
    IF OBJECT_ID('tempdb..#Result_Table') IS NOT NULL
        DROP TABLE #Result_Table;

    CREATE TABLE #Result_Table
        (
          Vendordeliveryresitemid CHAR(12) ,
          VendorName CHAR(15) ,
          VendorDescription NVARCHAR(100) ,
          ProductName NVARCHAR(100) ,
          InStorageQty FLOAT ,
          UpCellQty FLOAT ,
          UpCellStatus NVARCHAR(20) ,
          InStorageStatus NVARCHAR(20) ,
          InStorageDate NVARCHAR(50) ,
          WHPerson NVARCHAR(50) ,
          files NVARCHAR(2000)
        );

	-- 定义结果临时表
    IF OBJECT_ID('tempdb..#IQCCheck_Table') IS NOT NULL
        DROP TABLE #IQCCheck_Table;

    CREATE TABLE #IQCCheck_Table
        (
          VendordeliveryresId CHAR(12) ,
          Vendordeliveryitemid CHAR(12) ,
          Vendordeliveryresitemid CHAR(12) ,
          VendorName NVARCHAR(100) ,
          VendorDescription NVARCHAR(500) ,
          ProductId CHAR(12) ,
          ReceivedQty FLOAT ,
          LotSN NVARCHAR(100) ,
          LotQty FLOAT ,
          InStorageStatus NVARCHAR(20) ,
          InStorageDate NVARCHAR(20) ,
          WHPerson NVARCHAR(50)
        );

    CREATE NONCLUSTERED INDEX IX_#IQCCheck_Table_Vendordeliveryitemid ON #IQCCheck_Table(Vendordeliveryitemid);

    CREATE NONCLUSTERED INDEX IX_#IQCCheck_Table_Vendordeliveryresitemid ON #IQCCheck_Table(Vendordeliveryresitemid);
	
    SELECT  @ParCreateDate = ParameterValueEx
    FROM    dbo.SysParameter WITH ( NOLOCK )
    WHERE   ParameterName = '[上架批号确认表]';

    SET @ParCreateDate = LTRIM(RTRIM(@ParCreateDate));

    SELECT  @UFactoryId = FactoryId, @UDivisionId = DivisionId
    FROM    SysUser WITH ( NOLOCK )
    WHERE   UserId = @I_OrBitUserId;

	-- 查找检验相关数据
    INSERT  INTO #IQCCheck_Table ( VendordeliveryresId, Vendordeliveryitemid, InStorageStatus, InStorageDate )
            SELECT  IQCCheckinLot.VendorDeliveryresID, dbo.IQCCheckinLot.Vendordeliveryitemid,
                    CASE WHEN IQCCheckinLot.IsSAP = 1 THEN '已入库'
                         ELSE '未入库'
                    END, CONVERT(VARCHAR, IQCCheckinLot.ModifyDate, 23)
            FROM    dbo.IQCCheckinLot WITH ( NOLOCK )
            INNER JOIN dbo.VendorDeliveryRes WITH ( NOLOCK ) ON VendorDeliveryRes.VendorDeliveryResID = IQCCheckinLot.VendorDeliveryresID
            WHERE   IQCCheckinLot.CreateDate >= @ParCreateDate + ' 00:00:00.000 ' AND VendorDeliveryRes.Divisionid = @UDivisionId AND ModifyRemark <> '送货单删除' AND IQCCheckinLot.IsSAP = 1;

 
	-- 更新送货明细Vendordeliveryresitemid
    UPDATE  #IQCCheck_Table
    SET     #IQCCheck_Table.Vendordeliveryresitemid = VendorDeliveryItem.VendordeliveryResitemid,
            #IQCCheck_Table.VendorName = dbo.Vendor.VendorName,
            #IQCCheck_Table.VendorDescription = Vendor.VendorDescription,
            #IQCCheck_Table.ProductId = VendorDeliveryItem.ProductId
    FROM    #IQCCheck_Table
    INNER JOIN dbo.VendorDeliveryItem WITH ( NOLOCK ) ON VendorDeliveryItem.VendorDeliveryItemId = #IQCCheck_Table.Vendordeliveryitemid
    INNER JOIN dbo.Vendor WITH ( NOLOCK ) ON Vendor.VendorId = VendorDeliveryItem.VendorId;

	-- 更新Vendordeliveryresitem相关数据
    UPDATE  #IQCCheck_Table
    SET     #IQCCheck_Table.ReceivedQty = ISNULL(Vendordeliveryresitem.ReceivedQty, 0)
    FROM    #IQCCheck_Table
    INNER JOIN dbo.Vendordeliveryresitem WITH ( NOLOCK ) ON dbo.Vendordeliveryresitem.Vendordeliveryresitemid = #IQCCheck_Table.Vendordeliveryresitemid;

	-- 查找送货批号数据写入送货批号临时表
    INSERT  INTO #VDItemLot ( Vendordeliveryresitemid )
            SELECT  VendorDeliveryItemLot.VendorDeliveryResItemid
            FROM    dbo.VendorDeliveryItemLot WITH ( INDEX ( IX_VendorDeliveryItemLot_VendorDeliveryItemId ) )
            WHERE   EXISTS ( SELECT Vendordeliveryresitemid, VendorName, Vendordeliveryitemid
                             FROM   #IQCCheck_Table
                             WHERE  #IQCCheck_Table.Vendordeliveryitemid = VendorDeliveryItemLot.VendorDeliveryItemId
                             GROUP BY Vendordeliveryresitemid, VendorName, Vendordeliveryitemid ) AND VendorDeliveryItemLot.IsCancel = 0 AND VendorDeliveryItemLot.IsConfirm = 0
            GROUP BY VendorDeliveryItemLot.VendorDeliveryResItemid; 

	-- 更新送货批号临时表
    UPDATE  TA
    SET     TA.VendorName = TC.VendorName, TA.VendorDescription = TC.VendorDescription, TA.ProductId = TC.ProductId,
            TA.ReceivedQty = ISNULL(TC.ReceivedQty, 0), TA.InStorageStatus = TC.InStorageStatus,
            TA.InStorageDate = TC.InStorageDate
    FROM    #VDItemLot AS TA
    INNER JOIN #IQCCheck_Table AS TC ON TC.Vendordeliveryresitemid = TA.Vendordeliveryresitemid;

	-- 查找上架批号数据
    INSERT  INTO #WWLot ( VendorDeliveryResItemid, UpCellQty, CellName )
            SELECT  VendorDeliveryItemLot.VendorDeliveryResItemid,
                    SUM(ISNULL(VendorDeliveryItemLot.LotQty, 0)) AS UpCellQty, dbo.Cell.CellName
            FROM    dbo.VendorDeliveryItemLot WITH ( INDEX ( IX_VendorDeliveryItemLot_VendorDeliveryItemId ) )
            INNER JOIN dbo.Cell WITH ( NOLOCK ) ON Cell.CellId = VendorDeliveryItemLot.CellId
            WHERE   EXISTS ( SELECT Vendordeliveryresitemid, VendorName, Vendordeliveryitemid
                             FROM   #IQCCheck_Table
                             WHERE  #IQCCheck_Table.Vendordeliveryitemid = VendorDeliveryItemLot.VendorDeliveryItemId
                             GROUP BY Vendordeliveryresitemid, VendorName, Vendordeliveryitemid ) AND VendorDeliveryItemLot.IsCancel = 0 AND VendorDeliveryItemLot.IsConfirm = 0 AND ISNULL(dbo.VendorDeliveryItemLot.CellId,
                                                                                                        '') <> ''
            GROUP BY VendorDeliveryItemLot.VendorDeliveryResItemid, dbo.Cell.CellName; 
			

	---- 写入结果临时表
    INSERT  INTO #Result_Table ( Vendordeliveryresitemid, VendorName, VendorDescription, ProductName, InStorageQty,
                                 UpCellQty, UpCellStatus, InStorageStatus, InStorageDate, WHPerson, files )
            SELECT  t1.Vendordeliveryresitemid, t1.VendorName, t1.VendorDescription, ProductRoot.ProductName,
                    t1.ReceivedQty, t1.UpCellQty, CASE WHEN t1.UpCellQty = 0 THEN '未上架'
                                                       WHEN t1.UpCellQty < t1.ReceivedQty THEN '部分上架'
                                                       WHEN t1.UpCellQty = t1.ReceivedQty THEN '已上架'
                                                  END UpCellStatus, t1.InStorageStatus, t1.InStorageDate,
                    Product.WHPerson, files
            FROM    (
                      SELECT    a.Vendordeliveryresitemid, VendorName, VendorDescription, a.ProductId, ReceivedQty,
                                SUM(ISNULL(TB.UpCellQty, 0)) AS UpCellQty, a.InStorageStatus, a.InStorageDate,
                                files = STUFF((
                                                SELECT  '；' + CONVERT (VARCHAR, ISNULL(W1.CellName, '') + '/' + CAST(SUM(ISNULL(CONVERT(DECIMAL(18,
                                                                                                        0), W1.UpCellQty),
                                                                                                        0)) AS NVARCHAR(50)))
                                                FROM    #VDItemLot b
                                                INNER JOIN #WWLot W1 ON W1.VendorDeliveryResItemid = b.Vendordeliveryresitemid
                                                WHERE   b.Vendordeliveryresitemid = a.Vendordeliveryresitemid
                                                GROUP BY W1.CellName
                                              FOR
                                                XML PATH('')
                                              ), 1, 1, '')
                      FROM      #VDItemLot a
                      LEFT JOIN #WWLot AS TB ON TB.VendorDeliveryResItemid = a.Vendordeliveryresitemid
		--where a.InStorageStatus = '已入库'
                      GROUP BY  a.Vendordeliveryresitemid, a.VendorName, a.VendorDescription, a.ProductId, a.ReceivedQty,
                                a.InStorageStatus, a.InStorageDate
                    ) t1
            INNER JOIN dbo.Product (NOLOCK) ON t1.ProductId = dbo.Product.ProductId
            INNER JOIN dbo.ProductRoot(NOLOCK) ON ProductRoot.ProductRootId = Product.ProductRootId
            LEFT JOIN dbo.PersonInfo WITH ( NOLOCK ) ON dbo.Product.WHPerson = PersonInfo.PersonNumber
            WHERE   dbo.PersonInfo.DivisionId = @UDivisionId
            ORDER BY t1.InStorageDate;

	-- 输出
    SELECT  Vendordeliveryresitemid, VendorName, VendorDescription, ProductName, SUM(InStorageQty) AS InStorageQty,
            SUM(UpCellQty) AS UpCellQty, UpCellStatus, InStorageStatus, InStorageDate, WHPerson, files AS '货架/数量'
    FROM    (
              SELECT    STUFF((
                                SELECT  ';' + Vendordeliveryresitemid
                                FROM    #Result_Table AS TA
                                WHERE   TA.VendorName = TB.VendorName AND TA.ProductName = TB.ProductName AND TA.UpCellStatus = TB.UpCellStatus AND TA.InStorageDate = TB.InStorageDate
                              FOR
                                XML PATH('')
                              ), 1, 1, '') AS Vendordeliveryresitemid, VendorName, VendorDescription, ProductName,
                        InStorageQty, SUM(ISNULL(UpCellQty, 0)) AS UpCellQty,
                        CASE WHEN SUM(ISNULL(UpCellQty, 0)) = 0 THEN '未上架'
                             WHEN SUM(ISNULL(UpCellQty, 0)) < InStorageQty THEN '部分上架'
                             WHEN SUM(ISNULL(UpCellQty, 0)) = InStorageQty THEN '已上架'
                        END UpCellStatus, InStorageStatus, InStorageDate, WHPerson,
                        STUFF((
                                SELECT  ';' + files
                                FROM    #Result_Table AS TA
                                WHERE   TA.VendorName = TB.VendorName AND TA.ProductName = TB.ProductName AND TA.UpCellStatus = TB.UpCellStatus AND TA.InStorageDate = TB.InStorageDate
                              FOR
                                XML PATH('')
                              ), 1, 1, '') AS files
              FROM      #Result_Table AS TB
              GROUP BY  Vendordeliveryresitemid, VendorName, VendorDescription, ProductName, InStorageQty, UpCellStatus,
                        InStorageStatus, InStorageDate, WHPerson
            ) AS TC
    GROUP BY VendorName, VendorDescription, ProductName, UpCellStatus, InStorageStatus, WHPerson, files,
            TC.InStorageDate, Vendordeliveryresitemid;

    TRUNCATE TABLE #IQCCheck_Table;

    TRUNCATE TABLE #Result_Table;

    TRUNCATE TABLE #VDItemLot;

    TRUNCATE TABLE #WWLot;

	-- 删除临时表
    DROP TABLE #IQCCheck_Table;

    DROP TABLE #VDItemLot;

    DROP TABLE #Result_Table;
	 
    DROP TABLE #WWLot;

    RETURN 0;
END;






