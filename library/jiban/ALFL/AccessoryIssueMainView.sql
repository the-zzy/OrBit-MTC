
-- =============================================
-- Author:		<1002443>
-- Create date: <12  2 2021  2:19PM>
-- Description:	为AccessoryIssue创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AccessoryIssueMainView]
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
                a.AccessoryIssueName,
                a.IssueFlag,
                a.IsCancel,
                a.CreateUserId,
				d.CustomerName,
				a.CustomerId,
                a.SiteName,a.siteid,  a.UploadStatus,
                a.Remark,
                a.SAPPickingName,
                a.SAPMessage,
                a.UploadDesc,
                a.UploadDate,
                a.IsUpload
			,c.MOName

				FROM        AccessoryIssue a LEFT JOIN dbo.AccessoryIssueItem b ON b.AccessoryIssueId = a.AccessoryIssueId
			LEFT JOIN dbo.MO c ON c.MOId = b.MOId
			LEFT JOIN dbo.Customer d ON d.CustomerId=a.CustomerId
			where a.AccessoryIssueId=@I_PKId
			return 0

END



