
-- =============================================
-- Author:		<yf1002>
-- Create date: <11 11 2017  4:56PM>
-- Description:	为VendorDeliveryRes创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[VendorDeliveryResiqcTreeView]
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
	declare @Divisionid  nvarchar(12)
	declare @ServicsDivisionid nvarchar(12)
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	--set @I_ReturnMessage = 'dkkjerwejrkewr'+ @I_PKId
	select @divisionid = Divisionid  from sysuser where userid = @I_OrBitUserId 
	if @ServicsDivisionid not in('DIV10000000K','DIV10000000T')
	begin
	  select  @divisionid = ServiceDivisionid  from Division where DivisionId = @Divisionid
	  ---set @divisionid =@ServicsDivisionid
	end


	--return 0

   -- select * from VendorDeliveryRes
	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
						SELECT    a.vendordeliveryresid,LEFT(deliveryordername,5)AS Vendorcode,a.vendorname,--a.DeliveryQty as '计划数量',
						 a.ReceivedQty, a.QcCheckqty as '判定数量',
			        
					    CASE WHEN isnull(a.Status,'0') ='6' THEN '处理完成'
						    WHEN isnull(a.Status,'0') ='2' AND a.SapReceivedqty < a.ReceivedQty  then '入库错误'
						    WHEN isnull(a.sapreceivedqty,0) >= ISNULL(a.ReceivedQty,0) AND ISNULL(a.ReceivedQty,0) >0  then '入库完成'   
					        when isnull(a.QcCheckqty,0) >= ISNULL(a.ReceivedQty,0) AND ISNULL(a.ReceivedQty,0) >0   then '检验完成'
							when isnull(a.QcCheckqty,0) <= ISNULL(a.ReceivedQty,0) AND isnull(a.QcCheckqty,0) >0   then '部分抽检'
							WHEN ISNULL(a.IQCMove,0) = 1  THEN '已报检'
					        WHEN isnull(a.ReceivedQty,0) >= ISNULL(a.DeliveryQty,0) AND ISNULL(a.ReceivedQty,0) >0   then '点收完'
					      END   AS '状态',  
						--   case when a.IQCMove = 1 then '已报' else '未报' end as '送检',
						   CONVERT(CHAR,a.CreateDate,23) AS '送货日期',   
						   
						 a.sapreceivedqty AS 'SAP入库数量',                                                                   
			           case 
							when isnull(a.sapreceivedqty,0) >= ISNULL(a.DeliveryQty,0)  then '[RowColor:YDZ]' 
							when isnull(a.Status,'0') ='2' then '[RowColor:Y4Z]' 
							when isnull(a.QcCheckqty,0) >= ISNULL(a.DeliveryQty,0)    then '[RowColor:YEZ]' 
							when isnull(a.QcCheckqty,0) <= ISNULL(a.DeliveryQty,0) AND isnull(a.QcCheckqty,0) >0  then '[RowColor:YAZ]'
							WHEN ISNULL(a.IQCMove,0) = 1  then '[RowColor:Y5Z]'  
							WHEN ISNULL(a.ReceivedQty,0) >= ISNULL(a.DeliveryQty,0)  THEN '[RowColor:000]' 
							end
				            ColorControlId  

			     
			FROM        VendorDeliveryRes  a
			where a.VendorDeliveryResId=@I_PKId   and a.CreateDate > '2018-06-27' 
			 order by createdate desc
			return 0
	end
		
			
			--向前台返回所有的数据时执行
			SELECT    a.vendordeliveryresid,LEFT(deliveryordername,5)AS Vendorcode,a.vendorname,--a.DeliveryQty as '计划数量',
			a.ReceivedQty,  a.QcCheckqty as '判定数量',
			          
					   CASE WHEN isnull(a.Status,'0') ='6' THEN '处理完成'
					        WHEN isnull(a.Status,'0') ='2'  then '入库错误'
					        WHEN isnull(a.sapreceivedqty,0) >= ISNULL(a.ReceivedQty,0) AND ISNULL(a.ReceivedQty,0) >0  then '入库完成'
					        when isnull(a.QcCheckqty,0) >= ISNULL(a.ReceivedQty,0) AND ISNULL(a.ReceivedQty,0) >0   then '检验完成'
							when isnull(a.QcCheckqty,0) <= ISNULL(a.ReceivedQty,0) AND isnull(a.QcCheckqty,0) >0   then '部分抽检'
							WHEN ISNULL(a.IQCMove,0) = 1  THEN '已报检'
					        WHEN isnull(a.ReceivedQty,0) >= ISNULL(a.DeliveryQty,0) AND ISNULL(a.ReceivedQty,0) >0   then '点收完'
					      END   AS '状态',  
						-- case when a.IQCMove = 1 then '已报' else '未报' end as '送检', 
						    CONVERT(CHAR,a.CreateDate,23) AS '送货日期', 
							a.sapreceivedqty AS 'SAP入库数量',                                                               
			           case 
							when isnull(a.sapreceivedqty,0) >= ISNULL(a.DeliveryQty,0)  then '[RowColor:YDZ]' 
							when isnull(a.Status,'0') ='2' then '[RowColor:Y4Z]' 
							when isnull(a.QcCheckqty,0) >= ISNULL(a.DeliveryQty,0)    then '[RowColor:YEZ]' 
							when isnull(a.QcCheckqty,0) <= ISNULL(a.DeliveryQty,0) AND isnull(a.QcCheckqty,0) >0  then '[RowColor:YAZ]'
							WHEN ISNULL(a.IQCMove,0) = 1  then '[RowColor:Y5Z]'  
							WHEN ISNULL(a.ReceivedQty,0) >= ISNULL(a.DeliveryQty,0)  THEN '[RowColor:000]' 
							end
				            ColorControlId  
			     
			FROM        VendorDeliveryRes  a where a.CreateDate > '2018-06-27' 
			    order by a.CreateDate desc
			return 0
END

--case when T2.AffirmResult='0' then '[RowColor:Y4Z]' 
--				else '[RowColor:YDZ]' end ColorControlId 

--SELECT    a.vendordeliveryresid,a.Deliveryordername as '收料单',a.vendorname,a.deliveryqty,
--			          case when a.IQCMove = 1 then '已报' else '未报' end as '送检',
--					  case when isnull(a.Status,'0') = '0' then '待检'
--					       when isnull(a.Status,'0') ='1'  then '部检'
--						   when isnull(a.Status,'0') ='2'  then '检完'
--						   when isnull(a.Status,'0') ='3'  then '部分入库'
--						   when isnull(a.Status,'0') ='4'  then '入库出错'
--						   when isnull(a.Status,'0') ='4'  then '入库完成'
--						   else '待 检'      END   AS '状态',     
--						    a.QcCheqty as '判定数量',
						                                                                       
--			           case when isnull(a.IQCMove,0)=0   then  '[RowColor:Y4Z]' 
--					        when isnull(a.IQCMove,0)=1  and  isnull(a.Status,'0') = '0' then '[RowColor:Y5Z]' 
--					        when isnull(a.IQCMove,0)=1  and  isnull(a.Status,'0') = '1' then '[RowColor:YDZ]' 
--							when isnull(a.IQCMove,0)=1  and  isnull(a.Status,'0')  ='2' then '[RowColor:YAZ]' 
--							else  '[RowColor:Y8Z]' 
--							end
--				            ColorControlId  