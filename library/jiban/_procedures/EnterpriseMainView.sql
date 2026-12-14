-- =============================================
-- Author:		<OrBit Team:Joey>
-- Create date: <2009.4.20>
-- Description:	<获取Enterprise的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[EnterpriseMainView] 
@I_PKId char(12)=''					--主键>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT     dbo.Enterprise.EnterpriseName,dbo.Enterprise.EnterpriseDescription
	FROM         dbo.Enterprise
	WHERE     (dbo.Enterprise.EnterpriseId = @I_PKId)
END
