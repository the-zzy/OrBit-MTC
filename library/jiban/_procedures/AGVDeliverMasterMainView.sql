-- =============================================
-- Author:		<YF1002>
-- Create date: <10 31 2022  5:47PM>
-- Description:	为AGVDeliverMaster创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE dbo.AGVDeliverMasterMainView
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	DECLARE @agvpredist TABLE(Orderno VARCHAR(40),DWCellqty INT,CurCellqty INT,Finishedqty INT,ErrorQty int)	 
	DECLARE @AgvDownStatus TABLE(boxsn VARCHAR(50),cellname VARCHAR(40),IsAGVMoveCell INT,MaxMoveCell int )
	DECLARE @AgvDeliveryflow TABLE( Orderno VARCHAR(40),cellname VARCHAR(40),num int )
	DECLARE @OrderNo varchar(40)
	DECLARE @num INT =0
	SELECT TOP 1 @OrderNo = OrderNo FROM dbo.AGVDeliverMaster WHERE AGVDeliverMasterID = @I_PKId
	SELECT @num = MAX(num) FROM dbo.AGVDeliverPredictFlow 	WHERE OrderNo = @OrderNo
	
 
	INSERT INTO @AgvDownStatus   ( boxsn, cellname, IsAGVMoveCell,MaxMoveCell  )	
	SELECT DISTINCT a.BoxSN,a.CellName,b.IsAGVMoveCell,0  FROM  dbo.AGVDeliverPredictFlow a 
	   INNER JOIN AGVTaskInstructItem b ON b.sn = a.BoxSN AND b.CellName = a.CellName
	   inner JOIN dbo.AGVTaskInstruct e ON e.AGVTaskInstructId = b.AGVTaskInstructId AND e.TaskType =1 
     WHERE a.OrderNo =@OrderNo
	 UPDATE @AgvDownStatus SET MaxMoveCell = CASE IsAGVMoveCell WHEN 1 THEN 3 WHEN 0 THEN 2 END
	 IF @num >0
	 begin
     INSERT INTO @AgvDeliveryflow
             ( Orderno, cellname, num )
      SELECT Orderno, cellname,MAX(num) FROM AGVDeliverPredictFlow WHERE Orderno = @OrderNo GROUP BY Orderno,cellname


	 INSERT @agvpredist(Orderno,DWCellqty,CurCellqty,Finishedqty,ErrorQty)
     SELECT a.OrderNo,COUNT( a.CellName),SUM(IIF( num = @num AND b.IsAGVMoveCell IN(0,2),1,0)), SUM(IIF(ISNULL(b.IsAGVMoveCell,0) =3,1,0)), 
	   SUM(IIF(isnull(b.IsAGVMoveCell,0)= 0,1,0))--COUNT( a.CellName)-SUM(IIF(ISNULL(b.IsAGVMoveCell,0) =3,1,0))--
	    FROM @AgvDeliveryflow a 
	   LEFT JOIN (SELECT cellname,MAX(MaxMoveCell) AS IsAGVMoveCell  FROM @AgvDownStatus  GROUP BY cellname)
	    b ON  b.CellName = a.CellName
	     WHERE Orderno = @OrderNo
	    GROUP BY OrderNo
     UPDATE @agvpredist SET CurCellqty = 0 WHERE DWCellqty = Finishedqty
	end

			SELECT     
                a.OrderNo,
                CASE OrderState WHEN 0 THEN '正常' WHEN 1  THEN '发料完成' WHEN 2 THEN '取消发料' END OrderState ,
                CASE OrderType WHEN  0 THEN '零星发料' WHEN 1 THEN 'AB 类' WHEN 2 THEN 'C 类' WHEN 3 THEN 'AI类'
				               WHEN 4 THEN '品号调整' END OrderType,
                Qty,
                SentQty,
                IsPriority,
                ModifyDate,b.DWCellqty,b.CurCellqty, b.Finishedqty,b.ErrorQty
			FROM        AGVDeliverMaster a
			  LEFT JOIN @agvpredist b ON b.Orderno = a.OrderNo

			where AGVDeliverMasterId=@I_PKId
			return 0

END

