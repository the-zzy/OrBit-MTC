
-- =============================================
-- Author:		<andraw>
-- Create date: <09  7 2016 11:43AM>
-- Description:	为ShipmentsOffer创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ShipmentsOfferMainView]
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
                ShipmentsOfferName,
                OfferFile,
                ExportUserId,
				m.UserName ExportPerson,
                ExportDate,
                CheckUserId,
				n.UserName CheckPerson,
                CheckDate,
                WorkflowStepId,
                WorkflowStatus
			FROM        ShipmentsOffer
			     left join SysUser m on ShipmentsOffer.ExportUserId=m.UserId
				           left join SysUser n on n.UserId=ShipmentsOffer.CheckUserId
			                          where ShipmentsOfferId=@I_PKId
			return 0

END