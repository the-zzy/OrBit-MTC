
-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取ReasonGroup_UserCode的主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[ReasonGroup_UserCode_MainView]  
@I_PKId char(12)=''					--主键>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT     ReasonGroup_UserCode.UserCodeId,UserCode.UserCodeName, UserCode.UserCodeDescription
	FROM         ReasonGroup_UserCode INNER JOIN
						  UserCode ON ReasonGroup_UserCode.UserCodeId = UserCode.UserCodeId
	WHERE     (ReasonGroup_UserCode.ReasonGroup_UserCodeId = @I_PKId)

END

