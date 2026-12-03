

-- =============================================
-- Author:		<billy>
-- Create date: <2018.01.15>
-- Description:	<数据表数据备份处理方式>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[ExeMode_ViewList] 
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	SELECT  '1' as ExeMode ,'依Lot数据逻辑' as ExeModeName
	union all
	SELECT  '2'  as ExeMode , '依日期全部处理' as ExeModeName
	union all
	SELECT  '3'  as ExeMode , '依数据增量处理' as ExeModeName
END


