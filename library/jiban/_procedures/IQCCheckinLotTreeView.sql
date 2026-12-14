
-- =============================================
-- Author:		<yf1002>
-- Create date: <02 10 2018 11:03AM>
-- Description:	为IQCCheckinLot创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[IQCCheckinLotTreeView]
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
    DECLARE @productid VARCHAR(12)= '';
    DECLARE @vendorid VARCHAR(12)= '';
	
	
    IF @I_ParentPKId <> ''  --当SaveData执行完成后刷新单行时执行
    BEGIN
        IF @I_PlugInCommand = 'VDRES'
        BEGIN
            SELECT  @vendorid = vendorid, @productid = Productid
            FROM    dbo.IQCCheckinLot WITH ( NOLOCK )
            WHERE   VendorDeliveryresID = @I_ParentPKId; 
            SELECT  a.IQCCheckinLotId,r.Deliveryordername AS '点收单',  a.PoName, a.Sequence, a.ProductName, a.ModifyRemark AS '提交内容',
                    a.IQCOBJResult AS '抽检结果',b.ItemQtyDelivery AS '送货单数量',b.ItemQtyDelivery, a.CheckQty, CASE WHEN ISNULL(a.IsSAP, 0) = 5 THEN '未提交'
                                                               WHEN ISNULL(a.IsSAP, 0) IN( 0,10) THEN '已提交'
                                                               WHEN ISNULL(a.IsSAP, 0) = 1 THEN '提交成功'
                                                               WHEN ISNULL(a.IsSAP, 0) IN(2,11) THEN '提交失败'
                                                               WHEN ISNULL(a.IsSAP, 0) = 6 THEN '单号关闭'
                                                               WHEN ISNULL(a.IsSAP, 0) = 7 THEN '单号关闭'
                                                               WHEN ISNULL(a.IsSAP, 0) = 8 THEN '已换单库入库'
                                                               WHEN ISNULL(a.IsSAP, 0) = 9 THEN '已检待自动入库'
                                                          END AS '入库状态', a.Deliveryordername AS '送货单号',
                    a.Lgort AS 'SAP仓位', g.LGORT AS 'PO仓位', b.SrmPost AS 'SRM报检', SapMesg AS 'SAP 返回信息',k.VendorName, a.CreateDate,
                    b.LineSequence, a.Lgort AS '仓位', a.IQCOrdername AS '抽检单号', a.CreateDate AS '提交日期',
                    h.UserDescription AS '提交人', b.SrmReceivedqty AS 'SRM入库', a.poitemid AS 'POITEMID号',a.factory,
                    a.IQCCheckinLotId AS 'MESID号',b.srmstatus,b.VendorDeliveryItemstatus, CASE WHEN ISNULL(a.IsSAP, 0) IN ( 0, 6 ) THEN '[RowColor:000]'
                                                        WHEN ISNULL(a.IsSAP, 0) = 5 THEN '[RowColor:Y5Z]'
                                                        WHEN ISNULL(a.IsSAP, 0) = 2 THEN '[RowColor:Y4Z]'
                                                        WHEN ISNULL(a.IsSAP, 0) = 1 THEN '[RowColor:YDZ]'
                                                   END ColorControlId
            FROM    VendorDeliveryItem b
            LEFT JOIN IQCCheckinLot a ON ( b.VendorDeliveryItemId = a.Vendordeliveryitemid )
            LEFT JOIN SysUser h ON ( h.UserId = a.CreateUserid )
            LEFT JOIN POItem g ON ( g.POItemId = a.poitemid )
			LEFT JOIN vendor k ON k.VendorId = b.VendorId
			LEFT JOIN dbo.VendorDeliveryRes r WITH(NOLOCK) ON r.VendorDeliveryResID=a.VendorDeliveryresID
            WHERE   a.VendorDeliveryresID = @I_ParentPKId; 
        END;
        ELSE
        BEGIN
            SELECT  @vendorid = vendorid, @productid = Productid
            FROM    dbo.IQCCheckinLot WITH ( NOLOCK )
            WHERE   VendorDeliveryresID = @I_ParentPKId; 
            SELECT  a.IQCCheckinLotId,r.Deliveryordername AS '点收单',  a.PoName, a.Sequence, a.ProductName, a.ModifyRemark AS '提交内容',
                    a.IQCOBJResult AS '抽检结果',b.ItemQtyDelivery, a.CheckQty, CASE WHEN ISNULL(a.IsSAP, 0) = 5 THEN '未提交'
                                                               WHEN ISNULL(a.IsSAP, 0) IN(0,10) THEN '已提交'
                                                               WHEN ISNULL(a.IsSAP, 0) = 1 THEN '提交成功'
                                                               WHEN ISNULL(a.IsSAP, 0) IN(11,2) THEN '提交失败'
                                                               WHEN ISNULL(a.IsSAP, 0) = 6 THEN '单号关闭'
                                                               WHEN ISNULL(a.IsSAP, 0) = 7 THEN '单号关闭'
                                                               WHEN ISNULL(a.IsSAP, 0) = 8 THEN '已换单库入库'
                                                               WHEN ISNULL(a.IsSAP, 0) = 9 THEN '已检待自动入库'
                                                          END AS '入库状态', a.Deliveryordername AS '送货单号',
                    a.Lgort AS 'SAP仓位', g.LGORT AS 'PO仓位', b.SrmPost AS 'SRM报检', SapMesg AS 'SAP 返回信息',k.VendorName, a.CreateDate,
                    b.LineSequence, a.ETENS AS 'SAP序号', a.IQCOrdername AS '抽检单号', a.CreateDate AS '提交日期',a.factory,
                    h.UserDescription AS '提交人', b.SrmReceivedqty AS 'SRM入库', a.poitemid AS 'POITEMID号',b.srmstatus,b.VendorDeliveryItemstatus,
                    a.IQCCheckinLotId AS 'MESID号', CASE WHEN ISNULL(a.IsSAP, 0) IN ( 0, 6 ) THEN '[RowColor:000]'
                                                        WHEN ISNULL(a.IsSAP, 0) = 5 THEN '[RowColor:Y5Z]'
                                                        WHEN ISNULL(a.IsSAP, 0) = 2 THEN '[RowColor:Y4Z]'
                                                        WHEN ISNULL(a.IsSAP, 0) = 1 THEN '[RowColor:YDZ]'
                                                   END ColorControlId
            FROM    VendorDeliveryItem b
            INNER JOIN IQCCheckinLot a ON ( b.VendorDeliveryItemId = a.Vendordeliveryitemid )
            LEFT JOIN SysUser h ON ( h.UserId = a.CreateUserid )
            LEFT JOIN POItem g ON ( g.POItemId = a.poitemid )
			LEFT JOIN dbo.Vendor k ON k.VendorId = b.VendorId
			LEFT JOIN dbo.VendorDeliveryRes r WITH(NOLOCK) ON r.VendorDeliveryResID=a.VendorDeliveryresID
            WHERE   b.VendorDeliveryId = @I_ParentPKId; 

        END;
        RETURN 0;
    END;
		
	
END;





