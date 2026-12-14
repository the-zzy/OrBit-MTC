
-- =============================================
-- Author:		<2061399>
-- Create date: <05  7 2025 11:54AM>
-- Description:	为SampleSigningRecords创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SampleSigningRecordsMainView]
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
                Location,
				b.prdname AS ProductName,
				b.ProductDescription,
				c.VendorName,
                a.productid,
                a.vendorid,
                FirstSampleDate,
                SecondSampleDate,
                ThirdSampleDate,
                SpecificationReceiptDate,
                PrintingNumber,
                ImageLink,
                SamplingEngineer,
                IQC,
                FirstDeliveryDate,
                remark,
                createuser
			FROM        SampleSigningRecords a
			 LEFT JOIN product b ON b.ProductId = a.productid
			 LEFT JOIN dbo.Vendor c ON c.VendorId = a.vendorid
			where SampleSigningRecordsId=@I_PKId
			return 0

END
