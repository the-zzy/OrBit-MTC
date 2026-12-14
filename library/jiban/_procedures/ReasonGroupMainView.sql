
-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取ReasonGroup的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[ReasonGroupMainView] 
@I_PKId char(12)=''					--主键>>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	Select ReasonGroupName,ReasonGroupDesc from ReasonGroup where
	ReasonGroupId=@I_PKId
END

