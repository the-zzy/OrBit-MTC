
-- =============================================
-- Author:		<yf1002>
-- Create date: <03  3 2020  6:18PM>
-- Description:	为BrazilMatIssueSplit创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[BrazilMatIssueSplitMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT     
			    a.BrazilMatIssueId,
                a.Productid,
				a.BrazilMatissueName,
				b.prdname AS Productname,
                a.IssuedQty,
                a.SplitQty,(A.IssuedQty - A.SplitQty) AS NostartQty,
                a.ModifyDate,a.MinSN AS StartLotsn,a.MAXSN AS EndLotsn
			FROM        BrazilMatIssueSplit a
			    INNER JOIN product b ON b.ProductId = a.Productid

			where BrazilMatIssueSplitId=@I_PKId
			return 0

END