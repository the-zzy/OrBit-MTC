-- =============================================
-- Author:		<OrBit Team：Joey>
-- Create date: <2009.4.21>
-- Description:	<获取Workcenter的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[WarehouseMainView] 
@I_PKId char(12)=''					--主键>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--SELECT     
	--	Workcenter.WorkcenterName WarehouseName, 
	--	Workcenter.IsActivity,
	--	Workcenter.WorkcenterDescription, 
	--	Workcenter.FactoryId,
	--	Factory.FactoryName,
	--	 Workcenter.Divisionid,
	--	Division.DivisionName,
	--	Site.SiteId, 
	--	Site.SiteName, 
	--	Workcenter.Worktime, 
	--	Workcenter.Overtime, 
 --       Workcenter.IsClosed, 
	--	Workcenter.IsAllProductFamily, 
	--	t1.ProductStoreTypeID, 
	--	t1.ProductStoreType,
	--	Workcenter.WorkCenterTypeId ,
	--	UserCode.UserCodeName AS WorkcenterType,
	--	Workcenter.IsCellManage,
	--	Workcenter.ModifyDate,
	--	Workcenter.IsCellManage
	--FROM         Workcenter
	--left join Factory on Factory.FactoryId = Workcenter.FactoryId
	--left join Division on Division.DivisionId = Workcenter.Divisionid
	--LEFT  JOIN (SELECT     TOP (100) PERCENT ParameterValue AS ProductStoreTypeID, ParameterDescription AS ProductStoreType
 --                           FROM          SysParameter
 --                           WHERE      (ParameterName = '[ProductStore Type]')
 --                           ORDER BY ProductStoreTypeID) AS t1 ON Workcenter.ProductStoreType = t1.ProductStoreTypeID 
	--LEFT  JOIN Site ON Workcenter.SiteId = Site.SiteId LEFT JOIN UserCode ON workcenter.workcentertypeid=UserCode.UserCodeId 
	--WHERE     (WorkcenterId = @I_PKId)
	SELECT     
		Workcenter.WorkcenterName as WarehouseName, 
		Workcenter.IsActivity,
		Workcenter.WorkcenterDescription WareHouseDescription, 
		Workcenter.FactoryId,
		Factory.FactoryName,
		 Workcenter.Divisionid,
		Division.DivisionName,
		Site.SiteId, 
		Site.SiteName, 
		Workcenter.Worktime, 
		Workcenter.Overtime, 
        Workcenter.IsClosed, 
		Workcenter.IsAllProductFamily, 
		t1.ProductStoreTypeID, 
		t1.ProductStoreType,
		Workcenter.WorkCenterTypeId ,
		UserCode.UserCodeName AS WorkcenterType,
		Workcenter.IsCellManage
	FROM         Workcenter
	left join Factory on Factory.FactoryId = Workcenter.FactoryId
	left join Division on Division.DivisionId = Workcenter.Divisionid
	LEFT  JOIN (SELECT     TOP (100) PERCENT ParameterValue AS ProductStoreTypeID, ParameterDescription AS ProductStoreType
                            FROM          SysParameter
                            WHERE      (ParameterName = '[ProductStore Type]')
                            ORDER BY ProductStoreTypeID) AS t1 ON Workcenter.ProductStoreType = t1.ProductStoreTypeID 
	LEFT  JOIN Site ON Workcenter.SiteId = Site.SiteId LEFT JOIN UserCode ON workcenter.workcentertypeid=UserCode.UserCodeId 
	WHERE     (WorkcenterId = @I_PKId)
END


