
-- =============================================
-- Author:		<benson>
-- Create date: <01  5 2018  5:33PM>
-- Description:	为ReportExportLog创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ReportExportLogMainView]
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
		ExcelExportRecord.ExcelExportRecordId,
		ReportExportProject.ReportExportProjectId,
		ExcelExportRecord.StartDate,
		ExcelExportRecord.CreateDate as EndDate,
		Resource.ResourceName,
		SysUser.UserName,
		ExcelExportRecord.FileName
	FROM        ExcelExportRecord
	left join Resource on Resource.ResourceId=ExcelExportRecord.ResourceId
	left join SysUser on SysUser.UserId=ExcelExportRecord.UserId
	left join ReportExportProject on ReportExportProject.ProjectName=ExcelExportRecord.ProjectName
	where ExcelExportRecord.ExcelExportRecordId=@I_PKId
			
	return 0

END