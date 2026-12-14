
-- =============================================
-- Author:		<yf1002>
-- Create date: <05  7 2019  4:22PM>
-- Description:	为FOSOrder创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[FOSOrderMainView]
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
                Id,
                OrderCode,
                Shop,
                FromName,
                ToName,
                ToProvince,
                ToDistrict,
                Transport,
                GoodsName,
                GoodsCategory,
                GoodsLevel,
                Qty,
                OutStatus,
                ApprovalDate,
                Memo,
                FinishTime,
                ToCity,donqty
               -- IsFinish,
              --  IsCancel,
               -- UploadTime
			FROM        FOSOrder
			where FOSOrderId=@I_PKId
			return 0

END