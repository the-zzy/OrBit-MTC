
-- =============================================
-- Author:		<administrator>
-- Create date: <09 17 2009  2:12PM>
-- Description:	为MOItemLot创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MOItemLotMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
	--StartLotSN,EndLotSN
	declare @SOName nvarchar(50)
	declare @MOItemId char(12)
	declare @ProductName nvarchar(50)
	declare @OrderName nvarchar(50)
	DECLARE @StartLotSN NVARCHAR(80)
	DECLARE @EndLotSN   NVARCHAR(80)
	DECLARE @moid VARCHAR(12)=''
	DECLARE @lotsntxt NVARCHAR(200)=''
	DECLARE @workflowid VARCHAR(12)=''
	DECLARE @workfowname NVARCHAR(30)=''
	set @SOName=''
	set @MOItemId=''
	set @ProductName=''
	set @OrderName=''

	--IF isnull(@I_PKId,'') =''
	--BEGIN
 --     RETURN -1
	--end


	select @MOItemId=MOItemId,@moid= moid from MOItemLot WITH(NOLOCK) where MOItemLotId=@I_PKId

	select 
		@ProductName=product.PrdName,@moid = mo.moid,@lotsntxt = mo.MODescription,@workflowid = MO.WorkflowId,
		@OrderName=MO.SOName
	from  MO WITH(NOLOCK) 
	inner join Product WITH(NOLOCK) on Product.ProductId=mo.ProductId
	where mo.moid=@moid
	SELECT @workfowname = WorkflowName FROM dbo.WorkflowRoot  WHERE DefaultWorkflowId = @workflowid

	IF LEFT(RIGHT(@ProductName,3),1) = 'S'
		SET @SOName='M'+RIGHT(@ProductName,2)+'/'+@OrderName+'/'
	ELSE IF LEFT(RIGHT(@ProductName,4),1) = 'S'
		SET @SOName='M'+RIGHT(@ProductName,3)+'/'+@OrderName+'/'

	SELECT @EndLotSN= MAX(parameter_Value),@StartLotSN = MIN(parameter_Value) from dbo.ConvertParameterToTable(@lotsntxt,';')
	--
	--SELECT @StartLotSN = MIN(LotSN), @EndLotSN = MAX(LotSN) FROM dbo.MOItemLot WHERE MOId = @moid AND DeleteFlag <> 'X'
   --SELECT * FROM mo WHERE moname = '001010317674'

   --SELECT MIN(lotsn),  MAX(lotsn) FROM lot WITH(NOLOCK) WHERE moid = 'MOD100005P3R' 

	SELECT     
		MOItemLot.MOItemLotId, 
		MOItemLot.MOId, 
		MOItemLot.MOItemId, 
		MOItemLot.LotId, 
		MOItemLot.LotSN, 
		MOItemLot.LotQty, 
		MOItemLot.CreateDate,
		@SOName as SOName,@StartLotSN AS StartLotSN,@EndLotSN AS EndLotSN,@workfowname AS Workflowname
	FROM         MOItemLot WITH(NOLOCK)
	where MOItemLot.MOItemLotId=@I_PKId

	return 0

END


