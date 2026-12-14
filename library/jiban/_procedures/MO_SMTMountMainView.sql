
-- =============================================
-- Author:		<administrator>
-- Create date: <09  2 2009  8:21AM>
-- Description:	为MO_SMTMount创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MO_SMTMountMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT     dbo.MO_SMTMount.MO_SMTMountId, dbo.MO_SMTMount.MOId, dbo.MO_SMTMount.SMTMountId, dbo.SMTMount.SMTMountName, 
								  dbo.SMTMount.UploadFileName, dbo.SMTMount.SMTMountNameDescription, dbo.SMTMount.SMTLineNO, dbo.SMTMount.StationNo, 
								  dbo.SMTMount.Side, dbo.MO_SMTMount.CreateDate
			FROM         dbo.MO_SMTMount INNER JOIN
                      dbo.SMTMount ON dbo.MO_SMTMount.SMTMountId = dbo.SMTMount.SMTMountId
			where MO_SMTMountId=@I_PKId
			return 0

END