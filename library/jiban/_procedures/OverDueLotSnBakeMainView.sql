
-- =============================================
-- Author:		<yf1002>
-- Create date: <09  4 2019  2:39PM>
-- Description:	为OverDueLotSnBake创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OverDueLotSnBakeMainView]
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
			    a.LotSn,
				b.prdname AS productname,
                a.ProductId,
                a.Operator,
				a.StartTime,
                a.BakeEndTime ,
				a.BakeTime,
                a.BakeNote,                
                a.UserDefinBathId,
                a.WorkCenterid,a.IsOSP               
			FROM        OverDueLotSnBake a
			   INNER JOIN product b ON b.ProductId = a.ProductId
			where OverDueLotSnBakeId=@I_PKId
			return 0

END
