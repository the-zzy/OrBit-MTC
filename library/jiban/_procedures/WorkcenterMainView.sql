-- =============================================
-- Author:		<OrBit Team：Joey>
-- Create date: <2009.4.21>
-- Description:	<获取Workcenter的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[WorkcenterMainView] @I_PKId CHAR(12) = ''					--主键>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	SELECT
		Workcenter.WorkcenterName ,
		Workcenter.IsBilateral ,
		Workcenter.IsNewLine ,
		Workcenter.WorkcenterDescription ,
		Workcenter.FactoryId,
		Factory.FactoryName,
		Workcenter.Divisionid,
		Division.DivisionName,
		dbo.Site.SiteId ,
		dbo.Site.SiteName ,
		Workcenter.Worktime ,
		Workcenter.Overtime ,
		Workcenter.PlanCapacity ,
		Workcenter.IsClosed ,
		Workcenter.IsAllProductFamily ,
		t1.ProductStoreTypeID ,
		t1.ProductStoreType ,
		Workcenter.WorkCenterTypeId ,
		UserCode.UserCodeName AS workcentertype ,
		Workcenter.IsPCBBackFlush,
		Workcenter.ModifyDate ,
		Workcenter.CloseClear ,
		Workcenter.WorkTimeGroup ,
		Workcenter.WorkModelId ,
		Workcenter.WorkRhythm ,
		Division.DivisionName ,
		Workcenter.WorkPersonQty ,
		WorkMachineQty ,
		SMTMachinePoint ,
		PMCStaff ,
		PMCManager,
		DepositCode,
		PackMaterialLGORT, /* 1003076 Z116 PackMaterialLGORT MainView */
		MaterielOperator,
		IsIPQCCheck,
		IsWarehouseCheck,
		QCChecker 
	FROM Workcenter
	left join Factory on Factory.FactoryId = Workcenter.FactoryId
	left join Division on Division.DivisionId = Workcenter.Divisionid
	LEFT OUTER JOIN
	(
		SELECT TOP (100) PERCENT
			   ParameterValue       AS ProductStoreTypeID ,
			   ParameterDescription AS ProductStoreType
		FROM dbo.SysParameter
		WHERE
			(ParameterName = '[ProductStore Type]')
		ORDER BY
			ProductStoreTypeID
	)                  AS t1 ON Workcenter.ProductStoreType = t1.ProductStoreTypeID
	LEFT  JOIN dbo.Site ON Workcenter.SiteId = dbo.Site.SiteId
	LEFT JOIN dbo.UserCode ON Workcenter.WorkCenterTypeId = dbo.UserCode.UserCodeId
	WHERE
		(WorkcenterId = @I_PKId);
END;


















