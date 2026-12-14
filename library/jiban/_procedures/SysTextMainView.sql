-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取SysText主显示字段>
-- =============================================
CREATE PROCEDURE [dbo].[SysTextMainView] 
@I_PKId char(12)=''					--主键>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	SELECT     TextOwner, TextModule, TextControl, Text1, Text2, Text3, Text4, Text5, Text6, Text7, Text8
	FROM        SysText
	where SysTextId=@I_PKId
END
