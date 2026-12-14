-- =============================================
-- Author:		<Zheng WB>
-- Create date: <2023.05.03>
-- Description:	<获取WorkCenterHoursFile主视图>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[WorkCenterHoursFileMainView] 
@I_PKId char(12)=''					--主键>>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--SELECT * FROM dbo.ProcessFileMaintenance WHERE PFileId = @I_PKId
	SELECT WorkingSection,Factory,DFactory ,ProductName, WorkCenter AS WorkingCenter,WorkingSectionNum,
		StandardProduction,WorkingHours,ControlKey, CommUsedTo, CommStatus, CKSELKZ,ProcessFileMaintenanceId,
		CreateDate 
	FROM WorkCenterHoursFile
	WHERE WorkCenterHoursFileId = @I_PKId
END


