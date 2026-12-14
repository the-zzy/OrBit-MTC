-- =============================================
-- Author:		<1002950>
-- Create date: <05 22 2024 12:15PM>
-- Description:	为QC_FAI_InsProblemList创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE dbo.QC_FAI_InsProblemListMainView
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

                ProblemDescription,
                HandlingSuggestion,
                ResponsibleParty
			FROM        QC_FAI_InsProblemList
			where QC_FAI_InsProblemListId=@I_PKId
			return 0

END
