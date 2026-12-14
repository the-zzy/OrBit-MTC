
-- =============================================
-- Author:		<2061399>
-- Create date: <04 10 2024  6:41PM>
-- Description:	为QACheckReport创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[QACheckReportMainView]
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
				CustomerName,FactoryModel,ProductName,ProductType,
				SOName,SOQty,InStorageQty,NGQty,CheckQty,LineName,
				BatchName,CustomerName,SKDOrCKD,
				CheckResult,CheckDate,MOName,
				MAAC,MARE,MIAC,MIRE,CheckOperator,AffirmUserId ,
				a.ACTMAAC,a.ACTMARE,a.ACTMIAC,a.ACTMIRE,
				PassUserId ,b.UserName AS AffirmUserName, c.UserName AS PassUserName,
				SoftVersion,OANumber,a.CustomerModel
			FROM        QACheckReport a 
			left JOIN dbo.SysUser b ON b.UserId=a.AffirmUserId
			left JOIN dbo.SysUser c ON c.UserId = a.PassUserId
			where QACheckReportId=@I_PKId
			return 0

END
