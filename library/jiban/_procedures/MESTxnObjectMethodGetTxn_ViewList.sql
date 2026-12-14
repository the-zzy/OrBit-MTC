






-- =============================================
-- Author:		<OBit Team  H.R.>
-- Create date: <2008.8.8>
-- Description:	<为元数据获取所有DoEvent存储过程清单>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[MESTxnObjectMethodGetTxn_ViewList]
@QueryParameter nvarchar(100)=''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

		select name as StorProcedureName from SYSOBJECTS where xtype='P'
	 and name like 'Txn\_%' escape '\' 
	order by name
END







