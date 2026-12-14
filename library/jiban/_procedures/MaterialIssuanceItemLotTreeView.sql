-- =============================================
-- Author:		<HUALEI02>
-- Create date: <06  6 2020 10:26AM>
-- Description:	为MaterialIssuanceItemLot创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MaterialIssuanceItemLotTreeView]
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
			a.MaterialIssuanceItemLotID,
			a.MaterialIssuanceItemID,
			a.ProductId,
			b.prdname AS ProductName,
			a.BoxSN,g.VendorName,
			a.LotSN,f.ProductionDateCode,f.ProductionLotNO,
			Convert(float,a.Qty) as Qty,CAST(a.allotqty AS FLOAT) AS '转寄存数量',
			c.CellId,
			c.cellName as MobileCellName,
			a.CreateUserId,k.MOName,
			s.username,
			Convert(varchar,a.CreateDate,120) as CreateDate
		FROM        MaterialIssuanceItemLot	 a WITH(NOLOCK)
		inner join product b WITH(NOLOCK) ON  a.productid  = b.productid
		INNER  JOIN dbo.WW_RMInventory f WITH(NOLOCK) ON f.lotsn = a.lotsn
		LEFT JOIN vendor g ON g.VendorId = f.VendorId
		inner join SYSUSER s ON a.CreateUserId = s.USERID
		LEFT join mo k ON k.moid = a.moid
		left join cell c ON a.MCarCellId = c.cellid
		where MaterialIssuanceItemID=@I_ParentPKId 

		return 0
	end

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		SELECT   
			a.MaterialIssuanceItemLotID,
			a.MaterialIssuanceItemID,
			a.ProductId,
			b.prdname AS ProductName,
			a.BoxSN,
			a.LotSN,f.ProductionDateCode,f.ProductionLotNO,
			Convert(float,a.Qty) as Qty,
			c.CellId,g.VendorName,
			c.cellName as MobileCellName,
			a.CreateUserId,
			s.username,
			Convert(varchar,a.CreateDate,120) as CreateDate
		FROM        MaterialIssuanceItemLot	 a WITH(NOLOCK)
		inner join product b WITH(NOLOCK) ON  a.productid  = b.productid
		INNER JOIN dbo.WW_RMInventory f WITH(NOLOCK) ON f.lotsn = a.lotsn
		LEFT JOIN vendor g ON g.VendorId = f.VendorId
		inner join SYSUSER s ON a.CreateUserId = s.USERID
		left join cell c ON a.MCarCellId = c.cellid
		where MaterialIssuanceItemLotId=@I_PKId 

		return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.MaterialIssuanceItemLot INNER JOIN
			--			dbo.WorkflowStep ON dbo.MaterialIssuanceItemLot.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.MaterialIssuanceItemLot.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.MaterialIssuanceItemLot INNER JOIN
			--			  dbo.WorkflowStep ON dbo.MaterialIssuanceItemLot.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.MaterialIssuanceItemLot.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
	--向前台返回所有的数据时执行
	SELECT   
			a.MaterialIssuanceItemLotID,
			a.MaterialIssuanceItemID,
			a.ProductId,g.vendorname,
			b.prdname AS ProductName,
			a.BoxSN,g.VendorName,
			a.LotSN,f.ProductionDateCode,f.ProductionLotNO,
			Convert(float,a.Qty) as Qty,
			c.CellId,
			c.cellName as MobileCellName,
			a.CreateUserId,
			s.username,
			Convert(varchar,a.CreateDate,120) as CreateDate
		FROM        MaterialIssuanceItemLot	 a WITH(NOLOCK)
		inner join product b WITH(NOLOCK) ON  a.productid  = b.productid
		INNER JOIN dbo.WW_RMInventory f WITH(NOLOCK) ON f.lotsn = a.lotsn
		LEFT JOIN vendor g ON g.VendorId = f.VendorId
		inner join SYSUSER s ON a.CreateUserId = s.USERID
		left join cell c ON a.MCarCellId = c.cellid
	return 0
END


