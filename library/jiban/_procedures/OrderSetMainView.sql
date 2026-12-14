
-- =============================================
-- Author:		<phoenix>
-- Create date: <04 21 2016  3:28PM>
-- Description:	为OrderSet创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrderSetMainView]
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
                MTCOrderNO,
                MachineModel,
                OrderHistory,
                CustomerID,
                CustomerModel,
                OrderQTY,
                CompanyModel,
                PlanNo,
                IsLock,
                SNTotalNum,
                SNHead,
                SNNumStart,
                SNNumEnd,
                SNNumMin,
                SNNumMax,
                MACNum,
                MACHead,
                GDSNNum,
                GDSNHead,
                CartonNum,
                CartonHead,
                CartonStart,
                CartonEnd,
                PalletNum,
                PalletHead,
                ADTNum,
                ADTHead,
                ADTStart,
                ADTEnd,
                RCNum,
                RCHead,
                RCStart,
                RCEnd,
                ModifyDate,
                ModifyUserID,
				c.UserDescription as ModifyUserName,
				a.Createdate,
				b.UserDescription as CreateUserName,
                a.CreateUserId
			FROM        OrderSet a left join SysUser b on a.createuserid=b.UserId
						left join SysUser c on a.modifyuserid=c.userid
			where OrderSetId=@I_PKId
			return 0

END