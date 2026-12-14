
-- =============================================
-- Author:		<1003153>
-- Create date: <07  2 2025  8:57AM>
-- Description:	为DCRepairAnalysisHis创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DCRepairAnalysisHisMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView


	SELECT   CASE WHEN   StatusComment=1 THEN 'PE分析' WHEN   StatusComment=2 THEN 'IQC改善对策'  WHEN   StatusComment=3 THEN '品质确认'  ELSE '其他' END CurrentStatus,
			RecordComments AS ActionReason,
			CreateUserName,
			CreateDate
			FROM        DCRepairAnalysisHis
			where DCRepairAnalysisHisId=@I_PKId 
			return 0

END