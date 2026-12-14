
-----=====================[IC_PrintMasterMainView](如果存储过程存在,就删除后重新创建)==================================---
--if exists (select * from dbo.sysobjects where id = object_id('IC_PrintMasterMainView') and OBJECTPROPERTY(id, N'IsProcedure') = 1)
--   begin
--	  DROP PROCEDURE IC_PrintMasterMainView
--   end
--GO

-- =============================================
-- Author:		<1003076>
-- Create date: <07 11 2025  4:35PM>
-- Description:	为IC_PrintMaster创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[IC_PrintMasterMainView]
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
                VendorId,
                PartNumber,
                FirstPrintTime,
                BodyPrint,
                RDSign,
                BodyPrintImage ,
                CreateUser,
                LastUpdateUser,
                LastUpdateDate
			FROM        IC_PrintMaster
			where IC_PrintMasterId=@I_PKId
			return 0

END

