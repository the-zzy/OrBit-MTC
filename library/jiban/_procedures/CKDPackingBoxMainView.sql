
-- =============================================
-- Author:		<yf1002>
-- Create date: <12 25 2019 11:24AM>
-- Description:	为CKDPackingBox创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[CKDPackingBoxMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	   DECLARE @maxbox NVARCHAR(50)=''
	   DECLARE @minbox NVARCHAR(50)=''
	   DECLARE @BrazilMatIssueId VARCHAR(12)=''
	   SELECT @BrazilMatIssueId = BrazilMatIssueId  FROM dbo.CKDPackingBox WHERE CKDPackingBoxId = @I_PKId
	   SELECT @maxbox = MAX(boxsn),@minbox = MIN(boxsn) FROM dbo.CKDPackingBox WHERE BrazilMatIssueId = @BrazilMatIssueId

	   --SELECT MAX(boxsn),MIN(boxsn) FROM dbo.CKDPackingBox


			SELECT     
                MOId,BOXSN,
                boxno,
                LotQty,
                unitNet,TotalNet,GrossWT, IsCancel,a.KDBoxTypeid,b.BoxTypeDesc,
				@minbox as StartBoxsn,@maxbox AS EndBoxsn
			FROM        CKDPackingBox a
			    LEFT JOIN dbo.KDBoxType b ON b.KDBoxTypeId = a.KDBoxTypeid
			where CKDPackingBoxId=@I_PKId 
			return 0

END