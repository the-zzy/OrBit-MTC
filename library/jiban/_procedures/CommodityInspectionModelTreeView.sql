
-- =============================================
-- Author:		<liaodm>
-- Create date: <08 29 2018  2:34PM>
-- Description:	为CommodityInspectionModel创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[CommodityInspectionModelTreeView]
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
			SELECT   a.CommodityInspectionModelId,a.CommodityInspectionId,a.models,COUNT(productid) AS 产品数量
			FROM        CommodityInspectionModel a
			   LEFT JOIN product b ON(b.modelid = a.CommodityInspectionModelId)
			where a.CommodityInspectionModelid=@I_PKId 
			 GROUP BY a.CommodityInspectionModelId,a.CommodityInspectionId,a.models
			  ORDER BY a.models
			return 0
	end


	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT   a.CommodityInspectionModelId,a.CommodityInspectionId,a.models,COUNT(productid) AS 产品数量
			FROM        CommodityInspectionModel a
			   LEFT JOIN product b ON(b.modelid = a.CommodityInspectionModelId)
			where a.CommodityInspectionId=@I_ParentPKId 
			 GROUP BY a.CommodityInspectionModelId,a.CommodityInspectionId,a.models
			  ORDER BY a.models
			return 0
	end
			--向前台返回所有的数据时执行
			SELECT   a.CommodityInspectionModelId,a.CommodityInspectionId,a.models,COUNT(productid) AS 产品数量
			FROM        CommodityInspectionModel a
			   LEFT JOIN product b ON(b.modelid = a.CommodityInspectionModelId)
			   GROUP BY a.CommodityInspectionModelId,a.CommodityInspectionId,a.models
			     ORDER BY a.models
			return 0
END

--UPDATE a SET a.Productdescription = b.Productdescription FROM dbo.CommodityInspectionModel  a
--     LEFT JOIN product b  ON b.ProductId = a.refproductid
