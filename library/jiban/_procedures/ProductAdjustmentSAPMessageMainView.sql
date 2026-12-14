-- =============================================
-- Author:		<neil>
-- Create date: <04  5 2012  1:57PM>
-- Description:	为ProductAllotItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
create PROCEDURE [dbo].[ProductAdjustmentSAPMessageMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
    SELECT  InterfaceProjectExeReocrdId,BillNumber, 
	--IsOK,
	-- ExeResult,
			--IM_CTRL, 
			--IM_DATA, 
			--ResultXml,
				--ExeResult,
				--ExeMsg,
            --EX_DATA,
				--EX_CTRL,
				--InterfaceResult,
            
			--CONVERT(NVARCHAR(50), ExeDate, 120) ExeDate,
            CONVERT(NVARCHAR(50),CreateDate, 120) CreateDate,
			InterfaceMsg
    FROM    InterfaceProjectExeReocrd 
    
	WHERE InterfaceProjectExeReocrdId=@I_PKId 
			return 0

END





