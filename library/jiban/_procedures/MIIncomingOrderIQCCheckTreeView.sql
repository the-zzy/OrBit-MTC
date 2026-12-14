
-- =============================================
-- Author:		<Wang AL>
-- Create date: <2020.03.03>
-- Description:	
-- =============================================
CREATE  PROCEDURE [dbo].[MIIncomingOrderIQCCheckTreeView]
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
            SELECT  a.IQCCheckinLotId, a.PoName, a.Sequence, a.ProductName, a.ModifyRemark AS '提交内容',
                    a.IQCOBJResult AS '抽检结果', a.CheckQty, CASE WHEN ISNULL(a.IsSAP, 0) = 5 THEN '未提交'
                                                               WHEN ISNULL(a.IsSAP, 0) = 0 THEN '已提交'
                                                               WHEN ISNULL(a.IsSAP, 0) = 1 THEN '提交成功'
                                                               WHEN ISNULL(a.IsSAP, 0) = 2 THEN '提交失败'
                                                               WHEN ISNULL(a.IsSAP, 0) = 6 THEN '单号关闭'
                                                               WHEN ISNULL(a.IsSAP, 0) = 7 THEN '单号关闭'
                                                               WHEN ISNULL(a.IsSAP, 0) = 8 THEN '已换单库入库'
                                                               WHEN ISNULL(a.IsSAP, 0) = 9 THEN '已检待自动入库'
                                                          END AS '入库状态', a.Deliveryordername AS '送货单号',
                    a.Lgort AS 'SAP仓位', g.LGORT AS 'PO仓位',
						-- c.OpenPoqty    AS '可入数量',
                    SapMesg AS 'SAP 返回信息', a.CreateDate, b.LineSequence, a.ETENS AS 'SAP序号', a.IQCOrdername AS '抽检单号',
                    a.CreateDate AS '提交日期', h.UserDescription AS '提交人', a.poitemid AS 'POITEMID号',
                    CASE WHEN ISNULL(a.IsSAP, 0) IN ( 0, 6 ) THEN '[RowColor:000]'
                         WHEN ISNULL(a.IsSAP, 0) = 5 THEN '[RowColor:Y5Z]'
                         WHEN ISNULL(a.IsSAP, 0) = 2 THEN '[RowColor:Y4Z]'
                         WHEN ISNULL(a.IsSAP, 0) = 1 THEN '[RowColor:YDZ]'
                    END ColorControlId
            FROM    IQCCheckinLot a
            LEFT JOIN VendorDeliveryItem b ON ( b.VendorDeliveryItemId = a.Vendordeliveryitemid )
            LEFT JOIN SysUser h ON ( h.UserId = a.CreateUserid )
            LEFT JOIN POItem g ON ( g.POItemId = a.poitemid )
            WHERE   a.VendorDeliveryresID = @I_ParentPKId; 
        END;
        ELSE
        BEGIN
            SELECT  @vendorid = vendorid, @productid = Productid
            FROM    dbo.IQCCheckinLot WITH ( NOLOCK )
            WHERE   VendorDeliveryresID = @I_ParentPKId; 
            SELECT  a.IQCCheckinLotId, a.PoName, a.Sequence, a.ProductName, a.ModifyRemark AS '提交内容',
                    a.IQCOBJResult AS '抽检结果', a.CheckQty, CASE WHEN ISNULL(a.IsSAP, 0) = 5 THEN '未提交'
                                                               WHEN ISNULL(a.IsSAP, 0) = 0 THEN '已提交'
                                                               WHEN ISNULL(a.IsSAP, 0) = 1 THEN '提交成功'
                                                               WHEN ISNULL(a.IsSAP, 0) = 2 THEN '提交失败'
                                                               WHEN ISNULL(a.IsSAP, 0) = 6 THEN '单号关闭'
                                                               WHEN ISNULL(a.IsSAP, 0) = 7 THEN '单号关闭'
                                                               WHEN ISNULL(a.IsSAP, 0) = 8 THEN '已换单库入库'
                                                               WHEN ISNULL(a.IsSAP, 0) = 9 THEN '已检待自动入库'
                                                          END AS '入库状态', a.Deliveryordername AS '送货单号',
                    a.Lgort AS 'SAP仓位', g.LGORT AS 'PO仓位',
						-- c.OpenPoqty    AS '可入数量',
                    SapMesg AS 'SAP 返回信息', a.CreateDate, b.LineSequence, a.ETENS AS 'SAP序号', a.IQCOrdername AS '抽检单号',
                    a.CreateDate AS '提交日期', h.UserDescription AS '提交人', a.poitemid AS 'POITEMID号',
                    CASE WHEN ISNULL(a.IsSAP, 0) IN ( 0, 6 ) THEN '[RowColor:000]'
                         WHEN ISNULL(a.IsSAP, 0) = 5 THEN '[RowColor:Y5Z]'
                         WHEN ISNULL(a.IsSAP, 0) = 2 THEN '[RowColor:Y4Z]'
                         WHEN ISNULL(a.IsSAP, 0) = 1 THEN '[RowColor:YDZ]'
                    END ColorControlId
            FROM    IQCCheckinLot a
            INNER JOIN VendorDeliveryItem b ON ( b.VendorDeliveryItemId = a.Vendordeliveryitemid )
            LEFT JOIN SysUser h ON ( h.UserId = a.CreateUserid )
            LEFT JOIN POItem g ON ( g.POItemId = a.poitemid )
            WHERE   b.VendorDeliveryId = @I_ParentPKId; 

        END;
        RETURN 0;
    END;
		
		--SELECT @vendorid = vendorid,@productid = productid FROM dbo.IQCCheckinLot WITH(NOLOCK) WHERE Vendordeliveryresid=@I_PKId 	
		--	--向前台返回所有的数据时执行
		--	SELECT    a.iqccheckinlotid, a.Deliveryordername as '送货单号',a.poname,a.Sequence,a.productname,b.ItemQtyDelivery,
		--	a.checkqty ,
		--	        case when isnull(a.isSap,0) = 5 then '未提交'
		--			     when isnull(a.isSap,0) = 0 then '已提交'
		--			     when isnull(a.IsSAP,0) = 1 then '提交成功'
		--				 when isnull(a.IsSAP,0) = 2 then '提交失败' 
		--				  WHEN isnull(a.IsSAP,0) = 8 then '要求退库扫描'
		--				 WHEN isnull(a.IsSAP,0) = 9 then '已检待自动入库'
		--				 END as '入库状态',
		--				 c.OpenPoqty    AS '可入数量',
		--				 SapMesg  as 'SAP 返回信息',a.CreateDate,
		--				 b.LineSequence ,
		--				 a.ETENS  as 'SAP序号',
		--				  a.IQCOrdername as '抽检单号',
		--				 a.modifyremark as '提交内容',
		--				 a.IQCOBJResult as '抽检结果',
		--				 h.UserDescription as '提交人',
		--				 case when  isnull(a.isSap,0)=0   then  '[RowColor:000]' 
		--			        when  isnull(a.isSap,0) = 5 then '[RowColor:Y5Z]'
		--					when  isnull(a.isSap,0) = 2 then '[RowColor:Y4Z]'  
		--					when  isnull(a.isSap,0)  =1 then '[RowColor:YDZ]' 
		--					end
		--		            ColorControlId  



		--	FROM        IQCCheckinLot a
		--	   left join Vendordeliveryitem b on(b.VendorDeliveryItemId = a.Vendordeliveryitemid )
		--	     LEFT JOIN sysuser h ON(h.userid = a.CreateUserid)
		--	   LEFT JOIN (SELECT TOP 1 e.productid,f.vendorid,(ItemQtyRequired - ItemQtyReceived) AS OpenPoqty  
		--	      FROM poitem e inner JOIN po f ON(e.poid = f.poid AND f.vendorid = @vendorid AND e.ProductId = @productid) 
		--		    WHERE e.ItemQtyRequired >e.ItemQtyReceived AND e.ProductId = @productid AND e.createdate>= GETDATE() - 90 ORDER BY OpenPoqty desc) c
		--			 ON(a.vendorid = c.VendorId AND a.Productid = c.ProductId AND ISNULL(C.OpenPoqty,0) >= A.CheckQty)
		--	return 0
END;

--SELECT * FROM dbo.IQCCheckinLot WHERE Deliveryordername = 'N118111200344'

--DELETE FROM dbo.IQCCheckinLot WHERE IQCCheckinLotId = 'IQCI00002TUT'
