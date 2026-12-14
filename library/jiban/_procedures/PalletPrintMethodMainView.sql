
-- =============================================
-- Author:		<gc3033>
-- Create date: <11  2 2017 10:56AM>
-- Description:	为PalletPrintMethod创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PalletPrintMethodMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView
			
			
			SELECT a.PalletPrintMethodId,
				   b.ModelName,
				   b.ModelDesc,
				   a.IsEnabled,
				   a.CreateType,
				    c.UserName,
				   a.ModifyDate,
				   a.CreateDate,
				   a.ModelSettingId
			FROM   PalletPrintMethod a
			inner join ModelSetting b on a.ModelSettingId=b.ModelSettingId
			left join SysUser c on a.CreateUserId=c.UserId
			where  PalletPrintMethodId=@I_PKId and  a.IsCancel=0

		return 0
	
END