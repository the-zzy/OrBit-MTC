
-- =============================================
-- Author:		<yf1002>
-- Create date: <11 25 2017 12:17PM>
-- Description:	为IQCOrder创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[IQCOrderSrmTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	DECLARE @sql2 varchar(MAX)=''
	CREATE TABLE #srminf(srmlineid int,receivedqty DECIMAL(18,4))
	DECLARE @srmlineid VARCHAR(MAX)=''
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	if isnull(@I_ParentPKId,'') <> ''
	BEGIN
  --      UPDATE  a  SET a.VendorDeliveryItemStatus ='10' FROM vendordeliveryitem  a 
		--WHERE a.vendordeliveryid= @I_ParentPKId AND ISNULL(a.QtyScan,0) > 0  AND ISNULL(SapMessage,'') ='' 
		--     AND a.VendorDeliveryItemStatus IN('00','05')
  --     UPDATE  a  SET a.VendorDeliveryItemStatus = CASE LEFT(ISNULL(a.SapMessage,''),1) WHEN  '5' THEN 50 
	 --                                              WHEN 'X' THEN 40 
		--										    ELSE  a.VendorDeliveryItemStatus end , @srmlineid = srmlineid
		--											FROM vendordeliveryitem  a 
		--WHERE a.vendordeliveryid= @I_ParentPKId  
		--if exists(select top 1 1 from vendordelivery with(nolock) where vendordeliveryid = @I_ParentPKId and left(vendordeliveryname,1) in('1','2'))
		--BEGIN
             
  --              UPDATE vendordeliveryitem 
		--		SET @srmlineid = @srmlineid + CASE WHEN @srmlineid <>'' THEN ','''''+RTRIM(SrmLineID)+'''''' ELSE '（'''''+RTRIM(SrmLineID) + '''''' end 
		--		WHERE VendordeliveryResid = @I_ParentPKId AND ISNULL(SrmLineID,'') <>''
		--	               SET @srmlineid = @srmlineid + '）'
  --          SET  @sql2 ='insert into #srminf ( srmlineid, receivedqty ) select * from Openquery (MTCSRM,'' SELECT SHIPMENT_LINE_ID,REPORT_QTY FROM  shipment_line
		--		WHERE   SHIPMENT_LINE_ID IN  ' + RTRIM(@srmlineid) + ''') '


		--	   EXEC(@SQL2)

		--	 UPDATE a SET a.srmpost = ISNULL(b.receivedqty,0)  FROM dbo.VendorDeliveryItem a 
		--	     INNER JOIN #srminf b ON b.srmlineid = CONVERT(INT,a.SrmLineID)

		--end    
		--DROP TABLE #srminf

	   SELECT   t1.Vendordeliveryitemid,e.VendorDeliveryName,t1.LineSequence,
	             c.productname as '品号',
	           CASE 
				when t1.VendorDeliveryItemStatus	= '00'  then '新建' 
				when t1.VendorDeliveryItemStatus	= '05'  then '未报检' 
				WHEN t1.VendorDeliveryItemStatus ='10' then '待检' 
				WHEN t1.VendorDeliveryItemStatus ='20' then '入库失败' 
				WHEN t1.VendorDeliveryItemStatus ='30' then '已检验'
				WHEN t1.VendorDeliveryItemStatus ='50'  then '已收货'
				WHEN t1.VendorDeliveryItemStatus ='90' then '删除' 
				when t1.VendorDeliveryItemStatus ='40' then '退货' end as VendorDeliveryItemStatus,  
				 
	             t1.postqty AS 报检数量,      
				 A.Checkqty AS 抽检数量, t1.srmpost AS 'SRM 报检数',
				 (t1.ItemQtyDelivery - t1.ItemQtyReceived ) as '未入库数',
	          a.iqcorder  as '抽检单',b.UserDescription as '抽检人',
	          A.IQCRESULT,A.OrderStatus,
			   case  
			         when  t1.VendorDeliveryItemStatus	 IN('10','00')   then  '[RowColor:Y4Z]' 
					  WHEN  t1.VendorDeliveryItemStatus ='20'  THEN  '[RowColor:Y4Z]'
					 when  t1.VendorDeliveryItemStatus ='30'   then  '[RowColor:YAZ]' 
					 when  t1.VendorDeliveryItemStatus ='50'  then  '[RowColor:YEZ]' 
					END
                         ColorControlId  
			FROM  Vendordeliveryitem T1   WITH(NOLOCK)
		    left JOIN IQCOrder a WITH(NOLOCK) ON(a.IQCOrderid = t1.IQCOrderid )
			left join sysuser b WITH(NOLOCK) on(b.userid = a.Createuserid)
			left join productroot c WITH(NOLOCK) on(c.DefaultProductId = t1.productid)
			LEFT JOIN dbo.VendorDelivery e WITH(NOLOCK) ON(e.VendorDeliveryId = t1.VendorDeliveryId)
			where t1.vendordeliveryid=@I_ParentPKId --AND t1.VendorDeliveryItemStatus >='1'
		RETURN 0

	end
	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT   t1.Vendordeliveryitemid,e.VendorDeliveryName,t1.LineSequence,
			    c.productname as '品号',
	           CASE 
				when t1.VendorDeliveryItemStatus	= '00'  then '新建' 
				when t1.VendorDeliveryItemStatus	= '05'  then '未报检' 
				WHEN t1.VendorDeliveryItemStatus ='10' then '待检' 
				WHEN t1.VendorDeliveryItemStatus ='20' then '入库失败' 
				WHEN t1.VendorDeliveryItemStatus ='30' then '已检验'
				WHEN t1.VendorDeliveryItemStatus ='50'  then '已收货'
				WHEN t1.VendorDeliveryItemStatus ='90' then '删除' 
				when t1.VendorDeliveryItemStatus ='40' then '退货' end as VendorDeliveryItemStatus,
			        
			   t1.postqty AS 报检数量, A.Checkqty AS 抽检数量, t1.srmpost AS 'SRM 报检数',
	          (t1.ItemQtyDelivery - t1.ItemQtyReceived ) as '未入库数',
	          a.iqcorder  as '抽检单',b.UserDescription as '抽检人',
	          A.IQCRESULT,A.OrderStatus,
			   case  
			         when  t1.VendorDeliveryItemStatus	 IN('10','00')   then  '[RowColor:Y4Z]' 
					 WHEN  t1.VendorDeliveryItemStatus ='20'  THEN  '[RowColor:Y4Z]'
					 when  t1.VendorDeliveryItemStatus ='30'   then  '[RowColor:YAZ]' 
					 when  t1.VendorDeliveryItemStatus ='50'  then  '[RowColor:YEZ]' 
					END
                         ColorControlId  
			FROM  Vendordeliveryitem T1   
		    inner JOIN IQCOrder a ON(a.IQCOrderid = t1.IQCOrderid AND a.productid = T1.ProductId)
			left join sysuser b on(b.userid = a.Createuserid)
			left join productroot c on(c.DefaultProductId = t1.productid)
			LEFT JOIN dbo.VendorDelivery e ON(e.VendorDeliveryId = t1.VendorDeliveryId)
			where t1.Vendordeliveryitemid=@I_PKId  AND t1.QtyScan >0
			return 0
	end
	
END

--SELECT * FROM dbo.VendorDeliveryItem WHERE ISNULL(SapMessage,'') <> '' 

--SELECT * FROM dbo.VendorDeliveryRes WHERE Deliveryordername ='HYH00/20200400001'
--SELECT * FROM vendordeliveryitem WHERE vendordeliveryresid ='VDRS00000Y6V'