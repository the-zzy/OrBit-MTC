-- =============================================
-- Author:		<1002873>
-- Create date: <07 28 2023  3:21PM>
-- Description:	为InspectionRecord创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[InspectionRecordMainView]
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
                InspectionName,
                InspectionType,
                b.WorkcenterName,
                CASE WHEN Status = 0 THEN  '未提交'
                	WHEN Status = 1 THEN '已提交'
                	WHEN Status = 2 THEN '提交失败'
                	ELSE '错误' END AS SubmitStatus,
                SyncDate,
                --ModifyUser,
                --ModifyDate,
                c.PersonName AS CreateUser,
                Remark
			FROM        InspectionRecord a
			INNER JOIN dbo.Workcenter b ON a.WorkcenterId = b.WorkcenterId
			LEFT JOIN dbo.PersonInfo c ON a.CreateUser = c.PersonNumber
			where InspectionRecordId=@I_PKId
			return 0

END