
-- =============================================
-- Author:		<administrator>
-- Create date: <09  1 2009  8:04AM>
-- Description:	为MO创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MOSTDMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	declare @MOName nvarchar(50)=''
	DECLARE @PreChar VARCHAR(3)=''
	DECLARE @MOQtyExtendAllow BIGINT=0
	select @MOName=MOName,@PreChar = LEFT(b.prdname,3),@MOQtyExtendAllow=ISNULL(a.MOQtyExtendAllow,0)
	FROM MO a(nolock) 
	  INNER JOIN product b ON b.ProductId = a.ProductId
	WHERE MOId=@I_PKId

	if isnull(@MOName,'')=''  AND @PreChar <> '531'
	begin
		SELECT     
				PO.POId as MOId,
				PO.POName as MOName, 
				'URC1000000Q6' as MOTypeId, 
				'标准生产订单' AS MOType, 
				'' as MOStatus, 
				'' as MOERPStatus,
				'' as MODescription, 
				POItem.ProductId, '' AS OrganID,'' AS BatchNum,				
				CONVERT(float,isnull(POItem.ItemQtyRequired,0)) as MOQtyRequired, 
				CONVERT(float,isnull(POItem.ItemQtyRequired,0)) as MOQtyStart,poitem.ItemQtyRequired - poitem.ItemStartQty AS NoStartQty,
				CONVERT(float,isnull(POItem.IsBeyondDelivery,0)) as MOQtyDone, 
				@MOQtyExtendAllow AS MOQtyExtendAllow,
				ProductRoot.ProductName as ProductName, 		
				Product.ProductDescription,
				po.CreateDate as PlannedDateFrom, 
				po.CreateDate as PlannedDateTo,		
				po.CreateDate as ExecuteDateFrom, 
				po.CreateDate as ExecuteDateTo,
				'' as WorkflowId,SUBSTRING(ProductDescription,CHARINDEX('材质',ProductDescription) + 2,20) AS  MaterialType,
				'' as WorkflowName,
				Factory.FactoryName,
				'' as SOName,
				PO.ModifyDate
			FROM  PO       
			Left Join POItem on POItem.POId=PO.POId
			LEFT OUTER JOIN Product ON POItem.ProductId = Product.ProductId 
			LEFT OUTER JOIN ProductRoot ON ProductRoot.ProductRootId = Product.ProductRootId
			LEFT OUTER JOIN Factory on Factory.FactoryId='FAC10000000L'
			where PO.POId=@I_PKId 
	end
	else
	begin
	
		SELECT     
			MO.MOId,
			right(MO.MOName,10) as MOName,--@MOName  AS DataValue,
			MO.MOTypeId, 
			UserCodeDescription AS MOType, 
			MOStatusTable.BillStatesDescription as MOStatus, 
			MO.MOERPStatus,
			MO.MODescription, 
			MO.ProductId, mo.OrganID,mo.BatchNum,
			CONVERT(float,MO.MOQtyRequired) as MOQtyRequired, 
			CONVERT(float,MO.MOQtyDone) as MOQtyDone,
			CONVERT(float,MO.MOQtyExtendAllow) as MOQtyExtendAllow,
			Product.prdname as ProductName, 		
			Product.ProductDescription,
			MO.PlannedDateFrom, 
			MO.PlannedDateTo,		
			MO.ExecuteDateFrom, 
			MO.ExecuteDateTo,
			MO.WorkflowId,ProductDescription AS  MaterialType,
			WorkflowRoot.WorkflowName,
			Factory.FactoryName,
			MO.SOName,
			MO.ModifyDate
		FROM  MO       
		LEFT OUTER JOIN (SELECT BillStates.BillStates,BillStates.BillStatesDescription
			FROM        Bill LEFT OUTER JOIN
			BillStates ON Bill.BillId =BillStates.BillId
		WHERE     (Bill.BillName = N'MO')) as MOStatusTable on MO.MOStatus=MOStatusTable.BillStates	
		LEFT OUTER JOIN UserCode ON MO.MOTypeId = UserCode.UserCodeId 
		LEFT OUTER JOIN Product ON MO.ProductId = Product.ProductId 
		LEFT OUTER JOIN Workflow on Workflow.WorkflowId=MO.WorkflowId
		LEFT OUTER JOIN WorkflowRoot on WorkflowRoot.WorkflowRootId=Workflow.WorkflowRootId
		LEFT OUTER JOIN Factory on Factory.FactoryId=MO.FactoryId
		where MO.MOId=@I_PKId
	end
	return 0

END
