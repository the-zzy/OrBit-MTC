
-- =============================================
-- Author:		<1001714>
-- Create date: <08 24 2021  9:58AM>
-- Description:	为XMStockMoveMaster创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[XMStockMoveMasterMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  batch_id, busi_type, vendor, purc_org, busi_date, midoc_num, vndoc_num, ori_bc_num, comm_hdr, remark1,
            remark2, Remarks, FailNum, FromTable, FromTableId, CreateDate, IsCheck, CheckUserId, CheckDate, IsUpload,
            UpLoadDate, UpLoadDesc
    FROM    XMStockMoveMaster
    WHERE   XMStockMoveMasterId = @I_PKId;
    RETURN 0;

END;

