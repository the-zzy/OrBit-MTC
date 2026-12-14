-- =============================================
-- Author:		<Andraw>
-- Create date: <2016.0.12>
-- Description:	删除OrderFieldSettingItem表的数据
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrderFieldSettingItemAVMainView]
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
		OFS.OrderFieldSettingItemId,
		OFS.OrderFieldSettingId,
		OFS.FieldSettingId,
		FDS.FieldName,
        OFS.FewHex,
        OFS.AllBits,
        OFS.PrefixBits,
		OFS.StartBits,
		OFS.EndBits,
		OFS.MinValue,
		OFS.MaxValue,
        OFS.IsSole,
		OFS.JumpQty,
		OFS.ContainsChar,
		OFS.IsContinuous,
		OFS.Mode as IsPreset,
		OFS.PackField,
		OFS.ModifyDate
	FROM        OrderFieldSettingItem OFS
	INNER JOIN OrderFieldSetting ODF ON OFS.OrderFieldSettingId=ODF.OrderFieldSettingId
	INNER JOIN DBO.FieldSetting FDS ON FDS.FieldSettingId=OFS.FieldSettingId
	where OFS.OrderFieldSettingItemId=@I_PKId 
	return 0

END