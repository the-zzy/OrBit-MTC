
-- =============================================
-- Author:		<administrator>
-- Create date: <12  1 2015 10:48AM>
-- Description:	为SpareParts创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SparePartsTreeView]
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
		DECLARE @workcenterid CHAR( 12)
	 SELECT     @workcenterid=WorkCenterUser.WorkCenterId
FROM      Workcenter INNER JOIN
                WorkCenterUser ON Workcenter.WorkcenterId = WorkCenterUser.WorkCenterId
				WHERE Workcenter.WorkCenterTypeId='URC1000000M6' AND Workcenteruser.sysuserid=@I_OrBitUserId
	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		SELECT   SpareParts.SparePartsId, SpareParts.SparePartsCodeId,Workcenter.WorkcenterName AS '库房', ProductRoot.ProductName AS PartsNO, 
                Product.ProductDescription AS PartsName, Product.ProductDescription_1 AS PartsSpec, 
                SpareParts.PartsQty AS storgQty, UOM.UOMName AS PartsUnit, SpareParts.SafetyStock 
                
FROM      ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId INNER JOIN
                SpareParts ON Product.ProductId = SpareParts.SparePartsCodeId LEFT OUTER JOIN
                Workcenter ON SpareParts.workcenterId = Workcenter.WorkcenterId LEFT OUTER JOIN
                UOM ON Product.UsageUOMId = UOM.UOMId
			where SparePartsId=@I_PKId 
			return 0
	end
			----以下被注释的段落是启用协同工作流后的代码,如果需要运行协同工作流请将它取消注释即可
			--if   charindex('[',@I_Parameter)>0 --向前台传送数据行统计信息
			--begin
			--	set @I_Parameter=REPLACE(REPLACE(@I_Parameter,'[',''),']','')
			--	SELECT   COUNT(*) AS CountId
			--			FROM      dbo.SpareParts INNER JOIN
			--			dbo.WorkflowStep ON dbo.SpareParts.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.SpareParts.WorkflowStepId =@I_Parameter 
			--	return 0
			--end
			
			--if ltrim(@I_Parameter)<>''
			--begin
			--	SELECT  * 
			--			FROM         dbo.SpareParts INNER JOIN
			--			  dbo.WorkflowStep ON dbo.SpareParts.WorkflowStepId = dbo.WorkflowStep.WorkflowStepId INNER JOIN
			--			  dbo.Spec_User ON dbo.WorkflowStep.SpecificationId = dbo.Spec_User.SpecificationId
			--			WHERE     dbo.Spec_User.UserId = @I_OrBitUserId and dbo.SpareParts.WorkflowStepId =@I_Parameter			
			--	return 0
			--end 
			
			--向前台返回所有的数据时执行
					SELECT   SpareParts.SparePartsId, SpareParts.SparePartsCodeId,Workcenter.WorkcenterName AS '库房', ProductRoot.ProductName AS PartsNO, 
                Product.ProductDescription AS PartsName, Product.ProductDescription_1 AS PartsSpec, 
                SpareParts.PartsQty AS storgQty, UOM.UOMName AS PartsUnit, SpareParts.SafetyStock
              
FROM      ProductRoot INNER JOIN
                Product ON ProductRoot.ProductRootId = Product.ProductRootId INNER JOIN
                SpareParts ON Product.ProductId = SpareParts.SparePartsCodeId LEFT OUTER JOIN
                Workcenter ON SpareParts.workcenterId = Workcenter.WorkcenterId LEFT OUTER JOIN
                UOM ON Product.UsageUOMId = UOM.UOMId
				WHERE dbo.SpareParts.workcenterId =@workcenterid
			return 0
END