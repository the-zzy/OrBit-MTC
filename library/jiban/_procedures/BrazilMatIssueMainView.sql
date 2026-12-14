
-- =============================================
-- Author:		<1001714>
-- Create date: <01  3 2020  4:27PM>
-- Description:	为BrazilMatIssue创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[BrazilMatIssueMainView] 
@I_PKId CHAR(12)=''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
      SET NOCOUNT ON;
      SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
      --DECLARE @BrazilMatIssueId VARCHAR(12)= '';
      --DECLARE @remark NVARCHAR(500)= '';
      --DECLARE mycursor CURSOR
      --FOR
      --SELECT BrazilMatIssueId
      --  FROM dbo.Brazi lMatIssue
      --  WHERE ISNULL(remark, '')=''; 
      --OPEN mycursor;
      --WHILE @@fetch_status=0
      --      BEGIN	
      --            FETCH NEXT FROM mycursor	INTO @BrazilMatIssueId;
      --            SET @remark='';
      --            SELECT  @remark=RTRIM(@remark)+RTRIM(b.MOName)+'/'
      --              FROM dbo.BrazilMatIssueItem a
      --              INNER JOIN dbo.MO b ON b.MOId=a.MOId
      --              WHERE a.BrazilMatIssueId=@BrazilMatIssueId;
      --            UPDATE dbo.BrazilMatIssue
      --              SET Remark=@remark
      --              WHERE BrazilMatIssueId=@BrazilMatIssueId;

      --      END;




      SELECT a.CustomerId, a.MatIssueNo, b.CustomerName, b.CustomerAbbr, a.SAPPickNo, a.Modelname, a.PoNo, a.PickingFrom,
            a.IssueFlag, CAST(0 AS BIT) IsNew,a.Remark,a.MaterialIssuanceId,c.MaterialIssuanceNO
        FROM dbo.BrazilMatIssue a ( NOLOCK )
        LEFT JOIN dbo.Customer b ( NOLOCK ) ON b.CustomerId=a.CustomerId
		LEFT JOIN dbo.MaterialIssuance C ON c.MaterialIssuanceID = a.MaterialIssuanceId
        WHERE a.BrazilMatIssueId=@I_PKId;
      RETURN 0;

END;

--SELECT * FROM dbo.ShipBox WHERE lotsn LIKE '536DMP0400251006999%'
