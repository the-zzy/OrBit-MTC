
-- =============================================
-- Author:		<zj>
-- Create date: <01 18 2017  5:47PM>
-- Description:	为TVTestHistory创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[TVTestHistoryMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView


			SELECT
		a.TVTestHistoryId 
      ,a.TestType
      ,a.OrderName
      ,a.LendTime
      ,a.ReturnTime
	  ,f.LotSN
      ,a.ExportPlace
      ,e.CustomerAbbr as CustomerName
      ,a.MachineModel
      ,a.SoftVersion
      ,a.Productname
      ,a.WorkcenterName
      ,a.Quantity
      ,a.PanelFactory
      ,a.PanelGlassType
      ,a.Struct
	  ,a.BoardComponent   
      ,a.PowerComponent                           
      ,a.Comments  
     
	 FROM dbo.TVTestHistory a 
	 left join PersonInfo b on a.LendOperator=b.PersonNumber
	 left Join OrderFieldSetting c on a.OrderName=c.OrderName
	 left join SO d on d.SOName=c.SOName
	 left join Customer e on d.CustomerId=e.CustomerId
	 left join lot f on f.LotId=a.LotId
	 where TVTestHistoryId=@I_PKId
	return 0

END
