


-- =============================================
-- Author:		<MTC m.h.y>
-- Create date: <2008.8.8>
-- Description:	<获取ProductRoot导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[Product_ModelDefineTreeView] 
@I_PlugInCommand varchar(5)='',			--插件命令
@I_OrBitUserId char(12)='',				--用户ID
@I_OrBitUserName nvarchar(100)='',		--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',		--资源名
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_PKId char(12)='',					--主键
@I_ParentPKId char(12)='',				--用于过滤的上级主键
@I_Parameter nvarchar(100)=''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	if @I_parentPKId<>''
	begin
		SELECT a.productid,a.prdname AS productname,b.models,a.ProductDescription
		FROM      dbo.product a 
		  LEFT JOIN dbo.CommodityInspectionModel b ON(b.CommodityInspectionModelId = a.modelid)
		  --LEFT JOIN dbo.CommodityInspection c ON(c.CommodityInspectionId = b.CommodityInspectionId)
		WHERE     b.CommodityInspectionModelid = @I_parentPKId
		ORDER BY ProductName

		return 0
	end


	--开始处理分页模式,所有的分页实现必须基于PKID
	--@I_FiltCondition传回的分页数据格式为 @PageMode + @TopId +@EndId

	
	SELECT a.productid,a.prdname AS productname,b.models,a.ProductDescription
		FROM      dbo.product a 
		  LEFT JOIN dbo.CommodityInspectionModel b ON(b.CommodityInspectionModelId = a.modelid)
	   WHERE a.ProductTypeId = 'URC1000000PZ' AND ISNULL(a.modelid,'') =''
	return 0

END

--UPDATE a SET a.modelid = b.CommodityInspectionModelId FROM product a   
--    LEFT JOIN dbo.CommodityInspectionModel b ON a.ProductDescription LIKE '%' + RTRIM(b.models) + '%'
--WHERE a.ProductTypeId  = 'URC1000000PZ'




