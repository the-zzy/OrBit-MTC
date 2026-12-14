
-- =============================================
-- Author:		<phoenix>
-- Create date: <12 29 2016 11:29AM>
-- Description:	为StocktakeBase创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StocktakeBaseTreeView]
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
			SELECT 
				StocktakeBaseId,   
				l.znum,
				a.pdtype,
                a.LotSN,
				c.ProductName as ProductName,
				a.qty AS 小包数量,
                Operator,
                StocktakeDate,
				q.productiondatecode,n.LocationDescription AS '货架号',m.VendorAbbr AS '供应商'
			FROM        StocktakeBase a 
			left join product b on a.productId=b.ProductId
			left join ProductRoot c on b.ProductId=c.DefaultProductId
			LEFT JOIN dbo.WW_RMInventory q ON q.Lotsn = a.LotSN
			LEFT JOIN dbo.InventoryCheck l ON(l.InventoryCheckId = a.inventorycheckid)
			LEFT JOIN dbo.Vendor m  ON m.VendorId = q.VendorId
			LEFT JOIN dbo.Location n ON n.LocationId = a.locationid
			where   a.InventoryCheckId=@I_ParentPKId 
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.StocktakeBase INNER JOIN
			--			dbo.WorkflowStep ON dbo.StocktakeBase.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.StocktakeBase.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.StocktakeBase INNER JOIN
			--			  dbo.WorkflowStep ON dbo.StocktakeBase.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.StocktakeBase.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行
			SELECT 
				StocktakeBaseId,  
				a.pdtype,  
                a.LotSN,
				c.ProductName as ProductName,
                Operator,
                StocktakeDate,
				q.ProductionDateCode,n.LocationDescription AS '货架号',m.VendorAbbr AS '供应商'
			FROM        StocktakeBase a 
			left join product b on a.productId=b.ProductId
			left join ProductRoot c on b.ProductId=c.DefaultProductId
			LEFT JOIN dbo.WW_RMInventory q ON (q.lotsn = a.lotsn)
			LEFT JOIN dbo.Vendor m  ON m.VendorId = q.VendorId
			LEFT JOIN dbo.Location n ON n.LocationId = a.locationid
			order by StocktakeDate desc
			return 0
END

--SELECT * FROM dbo.Location WHERE LocationId ='B8C86555-CF2'
--SELECT * FROM dbo.WW_RMInventory WHERE locationid = 'B8C86555-CF2'


--SELECT * FROM StocktakeBase WHERE LotSN='RJXT000000003642'
--SELECT * FROM Location WHERE LocationId='7481940F-24C'
--SELECT * FROM WW_RMInventory WHERE LotSN='RJXT000000003642'
--SELECT * FROM vendordeliveryitemlot WHERE LotSN='RJXT000000003642'
--SELECT * FROM vendordeliveryitemlot WHERE LotSN='RKCZ000000010542'
--SELECT TOP 100 * FROM vendordeliveryitemlot