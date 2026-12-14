
-- =============================================
-- Author:		<yf1002>
-- Create date: <12  4 2018 11:24AM>
-- Description:	为KDShipPallet创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[KDShipPalletTreeView]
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

	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT  q.KDPalletInfoId,  a.palletsn,c.prdname AS productname,SUM(a.boxqty) AS lotqty,a.lgort AS SAP仓号,d.flat AS 存放位置,c.ProductDescription
			FROM        KDShipPallet a
			   INNER JOIN dbo.KDPalletInfo q ON q.PalletSN = a.PalletSn
			   LEFT JOIN deliveryorderitem b ON b.DeliveryOrderItemId = a.Deliveryorderitemid  
			   LEFT JOIN Product c ON c.ProductId = a.productid
			   LEFT JOIN dbo.Shelves d ON d.ShelvesId = a.ShelvesId
			WHERE a.DeliveryOrderitemid=@I_ParentPKId GROUP BY q.KDPalletInfoId, a.palletsn,c.prdname, a.lgort ,d.flat,c.ProductDescription  ORDER BY a.palletsn
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可

			
			--向前台返回所有的数据时执行
			SELECT  q.KDPalletInfoId,  a.palletsn,a.boxsn,c.prdname AS productname,SUM(a.boxqty) AS lotqty,b.lgort AS SAP仓号,d.flat AS 存放位置,c.ProductDescription
			FROM        KDShipPallet a
			   INNER JOIN dbo.KDPalletInfo q ON q.PalletSN = a.PalletSn
			   LEFT JOIN deliveryorderitem b ON b.DeliveryOrderItemId = a.Deliveryorderitemid  
			   LEFT JOIN Product c ON c.ProductId = a.productid
			   LEFT JOIN dbo.Shelves d ON d.ShelvesId = a.ShelvesId
			WHERE a.orderid=@I_ParentPKId GROUP BY q.KDPalletInfoId, a.palletsn,a.boxsn,c.prdname, b.lgort ,d.flat ,c.ProductDescription
			return 0
END

