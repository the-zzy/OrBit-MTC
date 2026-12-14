
-- =============================================
-- Author:		<neil>
-- Create date: <03 27 2012  2:13PM>
-- Description:	为StocktakeItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StocktakeItemTreeView]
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
	
	if @I_ParentPKId <> ''
	begin
			SELECT b.StocktakeDescription AS 盘点计划,a.devicename AS 设备名称,a.registorqty AS 帐号数量,
			       a.checkqty AS 实盘数量,a.checkqty -a.registorqty  AS 差异数量,
				   CASE WHEN b.StocktakeStatus = '10' THEN '新建' 
				        WHEN b.StocktakeStatus = '20' THEN '盘点中'
						WHEN b.StocktakeStatus = '30' THEN '差异分析'
						WHEN b.StocktakeStatus = '40' THEN '冻结' end
						AS 计划状态,
				   b.StocktakeUser AS 盘点计划员   FROM dbo.StocktakeItem a 
				     INNER JOIN dbo.Stocktake b  ON b.StocktakeId = a.StocktakeId
				   WHERE a.StocktakeId = @I_ParentPKId

			return 0
	end	
	
	
	if @I_PKId<>''
	begin
			SELECT b.StocktakeDescription AS 盘点计划,a.devicename AS 设备名称,a.registorqty AS 帐号数量,
			       a.checkqty AS 实盘数量,a.checkqty -a.registorqty  AS 差异数量,
				   CASE WHEN b.StocktakeStatus = '10' THEN '新建' 
				        WHEN b.StocktakeStatus = '20' THEN '盘点中'
						WHEN b.StocktakeStatus = '30' THEN '差异分析'
						WHEN b.StocktakeStatus = '40' THEN '冻结' end
						AS 计划状态,
				   b.StocktakeUser AS 盘点计划员   FROM dbo.StocktakeItem a
			   INNER JOIN dbo.Stocktake b  ON b.StocktakeId = a.StocktakeId

			return 0
	end
			SELECT b.StocktakeDescription AS 盘点计划,a.devicename AS 设备名称,a.registorqty AS 帐号数量,
			       a.checkqty AS 实盘数量,a.checkqty -a.registorqty  AS 差异数量,
				   CASE WHEN b.StocktakeStatus = '10' THEN '新建' 
				        WHEN b.StocktakeStatus = '20' THEN '盘点中'
						WHEN b.StocktakeStatus = '30' THEN '差异分析'
						WHEN b.StocktakeStatus = '40' THEN '冻结' end
						AS 计划状态,
				   b.StocktakeUser AS 盘点计划员    FROM dbo.StocktakeItem a
			   INNER JOIN dbo.Stocktake b  ON b.StocktakeId = a.StocktakeId
			return 0
END