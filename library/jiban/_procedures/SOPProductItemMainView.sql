
-- =============================================
-- Author:		<gc3033>
-- Create date: <07 17 2017  2:11PM>
-- Description:	为SOPProductItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SOPProductItemMainView]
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
                a.SOPProductId,     
                a.SOPUrlId,
				d.SOPTableId,
				d.SOPTypeName,
				c.SOPItemId,
				c.SOPModel,
				b.SOPDescription,
				f.FtpFileName,
                e.Username as modifyUserName,
                a.ModifyDate,
                a.CreateDate
			FROM        SOPProductItem a
			left join SOPUrl b on a.SOPUrlId=b.SOPUrlId
			Left join SOPItem c on b.SOPItemId=c.SOPItemId
			left join SOPTable d on d.SOPTableId=c.SOPTableId
			left join SysUser e on a.modifyUserid=e.userId
			left join FtpFile f on b.SOPUrl=f.FtpFileId
			where SOPProductItemId=@I_PKId
			return 0

END