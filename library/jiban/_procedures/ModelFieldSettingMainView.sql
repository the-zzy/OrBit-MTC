
-- =============================================
-- Author:		<rich>
-- Create date: <05 10 2016  2:33PM>
-- Description:	为ModelFieldSetting创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ModelFieldSettingMainView]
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
        MFS.FieldSettingId,
		FST.FieldName,
		MFS.CustomerFieldDesc,
		FST.FieldDesc,
		MFS.FewHex,
		MFS.AllBits,
		MFS.StartBits,
		MFS.EndBits,
		MFS.IsMainSN,
		MFS.IsTempSN,
        MFS.ModifyDate
	FROM        ModelFieldSetting MFS
	INNER JOIN ModelSetting MST ON MST.ModelSettingId=MFS.ModelSettingId
	INNER JOIN FieldSetting FST ON FST.FieldSettingId=MFS.FieldSettingId
	where MFS.ModelFieldSettingId=@I_PKId
	return 0

END