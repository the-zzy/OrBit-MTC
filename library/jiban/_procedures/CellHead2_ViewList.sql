-- =============================================
-- Author:		<billy>
-- Create date: <2020.01.10>
-- Description:	<生产阶段>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[CellHead2_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
    BEGIN

        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	 SELECT DISTINCT  CellHeader AS CellHeader2 FROM cell WHERE IsAGVCell = 1

    END;



