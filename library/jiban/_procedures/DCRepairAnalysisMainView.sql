
-- =============================================
-- Author:		<1003153>
-- Create date: <06 30 2025  9:05PM>
-- Description:	为DCRepairAnalysis创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DCRepairAnalysisMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
	 
		--向前台返回所有的数据时执行
			SELECT  DCRepairAnalysisId,LotSN,
			CASE WHEN CurrentStatus=0 THEN '待PE分析原因' WHEN  CurrentStatus=1 THEN '待IQC提供改善对策' WHEN CurrentStatus=2 THEN '待品质确认' ELSE '已完成'END CurrentStatus,
			CreateTime,s.UserDescription AS CreateUser ,
					PEAnalysis,
					AnalysisBy,
					AnalysisTime,
					IQCPropose,
					ProposedBy,
					ProposedTime,
					ConfirmationResult,
					ConfirmedBy,
					ConfirmationTime,
					NG_ReturnTo,
					ConfirmComments,
					CompleteTime 
			FROM	DCRepairAnalysis  
			LEFT JOIN dbo.SysUser s WITH(NOLOCK) ON s.UserId = DCRepairAnalysis.CreateUserId
			WHERE   DCRepairAnalysisId=@I_PKId
			ORDER BY DCRepairRecordId DESC 
			return 0

END