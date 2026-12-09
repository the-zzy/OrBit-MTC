

-- =============================================
-- Author:		<OBit Team  H.R.>
-- Create date: <2017.1.6>
-- Description:	<获取商检型号清单>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[CommodityInspectionModels_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
    BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
        SELECT  '' AS Models, '' AS CommodityInspectionName
        UNION ALL
        SELECT DISTINCT
                a.Models, b.CommodityInspectionName
        FROM    CommodityInspectionModel a(NOLOCK)
        LEFT JOIN CommodityInspection b(NOLOCK) ON a.CommodityInspectionId = b.CommodityInspectionId
        ORDER BY  Models,CommodityInspectionName

    END;


