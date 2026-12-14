
-- =============================================
-- Author:		<yf1002>
-- Create date: <01  6 2020  5:31PM>
-- Description:	为WW_RMinventoryExt创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[WW_RMinventoryTreeView]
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
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT   *
			FROM        WW_RMinventory 			    
			where WWID=@I_PKId 
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			
			--向前台返回所有的数据时执行

   
			
	SELECT   c.WWId, c.CellId,c.Boxsn,c.Lotsn,c.lotqty,a.Createdate AS '点收入库日期' ,e.whperson,
	     e.prdname AS Productname,e.ProductDescription ,f.VendorName,k.IQCOrdername
			FROM        VendorDeliveryResitem  a WITH(NOLOCK)
			     INNER JOIN dbo.VendorDeliveryitemlot b WITH(NOLOCK) ON b.VendorDeliveryResitemid = a.Vendordeliveryresitemid 
				 INNER JOIN dbo.WW_RMInventory c WITH(NOLOCK) ON c.lotsn = b.lotsn  AND ISNULL(c.CellId,'') ='' AND ISNULL(c.lotqty,0) > 0
				 INNER JOIN dbo.IQCCheckinLot k WITH(NOLOCK) ON k.Vendordeliveryitemid = b.VendorDeliveryItemId
				 INNER JOIN dbo.Product e WITH(NOLOCK) ON e.ProductId = a.Productid
				 LEFT JOIN   dbo.Vendor f ON f.VendorId = b.VendorId
				  WHERE a.CreateDate >= '2022-04-26'   --AND a.IsQMS = 1
  

			return 0
END

--DROP TABLE #list

--UPDATE a SET a.VendorDeliveryResitemid = b.VendorDeliveryResItemid  FROM dbo.VendorDeliveryitemlot b
--    INNER JOIN dbo.WW_RMInventory a ON b.LotSN = a.lotsn 
--	WHERE b.ReceiveDate >='2022-04-01' AND ISNULL(a.VendorDeliveryResitemid,'') ='' AND ISNULL(b.VendorDeliveryResItemid,'') <> ''


--SELECT * FROM VendorDeliveryResitem ORDER BY Createdate DESC 