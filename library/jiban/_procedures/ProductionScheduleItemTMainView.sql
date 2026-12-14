
-- =============================================
-- Author:		<andraw>
-- Create date: <07  6 2016  6:38PM>
-- Description:	为ProductionScheduleItemT创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductionScheduleItemTMainView]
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
                F1,
				F2,
				F3,
				F4,
				F5,
				F6,
				F7,
				F8,
				F9,
				F10,
				F11,
				F12,
				F13,
				F14,
				F15,
				F16,
				F17,
				F18,
				F19,
				F20,
				F21,
				F22,
				F23,
				F24,
				F25,
				F26,
				F27,
				F28,
				F29,
				F30,
				F31,
				F32,
				F33,
				F34,
				F35

			FROM        ProductionScheduleItemDetail
			where ProductionScheduleItemDetailId=@I_PKId
			return 0

END