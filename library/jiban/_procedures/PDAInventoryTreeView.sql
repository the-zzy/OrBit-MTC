
-- =============================================
-- Author:		<yf1002>
-- Create date: <09 14 2018  4:06PM>
-- Description:	为PDAInventory创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PDAInventoryTreeView]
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
			SELECT     a.PDAInventoryId,a.Factory,
			     CASE WHEN  a.invtype =  0 THEN '初盘'
			                                       WHEN a.invtype = 1 THEN '复盘'
												   WHEN a.invtype = 2 THEN '抽盘' END AS 盘点类别,
				CASE WHEN a.DataFlag = 0 THEN '未分析' ELSE '已分析' END AS 数据分析,
					   a.lotsn,b.prdname AS productname,
					   CONVERT(CHAR,a.inventorydate,23) AS 盘点日期,a.operator,a.warehouse 仓库,a.Tablename AS 数据来源
			FROM        PDAInventory a
			    LEFT JOIN dbo.Product b ON(b.ProductId = a.productid)
			where Inventorycheckid=@I_ParentPKId 
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
	
			
			
			
			--向前台返回所有的数据时执行
			SELECT     PDAInventoryId,Factory,
			     CASE WHEN  invtype =  0 THEN '初盘'
			                                       WHEN invtype = 1 THEN '复盘'
												   WHEN invtype = 2 THEN '抽盘' END AS 盘点类别,
					  	CASE WHEN a.DataFlag = 0 THEN '未分析' ELSE '已分析' END AS 数据分析,
					   lotsn,b.prdname AS productname,CONVERT(CHAR,inventorydate,23) AS 盘点日期,operator,warehouse 仓库,Tablename AS 数据来源
			FROM        PDAInventory a
			    LEFT JOIN product b ON(b.ProductId = a.productid)
			return 0
END