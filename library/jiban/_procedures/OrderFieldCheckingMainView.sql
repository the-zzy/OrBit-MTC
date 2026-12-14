
-- =============================================
-- Author:		<YF1004>
-- Create date: <05 23 2018 11:08AM>
-- Description:	为OrderFieldChecking创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrderFieldCheckingMainView]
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
				OrderFieldChecking.OrderFieldCheckingId,  
				OrderFieldChecking.OrderFieldSettingId,
				OrderFieldChecking.Sequence,
				OrderFieldChecking.SpecificationId,
				SpecificationRoot.SpecificationName,	
				OrderFieldChecking.FieldSettingId,		
				FieldSetting.FieldName,
				IsCheckRule,
				OrderFieldChecking.CreateUserId,
                OrderFieldChecking.ModifyDate,
                OrderFieldChecking.createdate
			FROM        OrderFieldChecking
			left join FieldSetting on FieldSetting.FieldSettingId=OrderFieldChecking.FieldSettingId
			left join Specification on Specification.SpecificationId=OrderFieldChecking.SpecificationId
			left join SpecificationRoot on SpecificationRoot.SpecificationRootId=Specification.SpecificationRootId
			where OrderFieldCheckingId=@I_PKId and OrderFieldChecking.iscancel =0
			return 0

END