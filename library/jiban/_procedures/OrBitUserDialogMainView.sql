
-- =============================================
-- Author:      <OrBit Team Orbchay HH0102>
-- Create date: <06  4 2021  4:01PM>
-- Description: 为OrBitUserDialog创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrBitUserDialogMainView]
@I_PKId CHAR(12) ='' --主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	SELECT
		PluginType AS PluginTypeCode,
		CAST(
			(CASE PluginType 
				WHEN '1' THEN '元对象'
				WHEN '2' THEN 'MES事务对象'
				ELSE '' END
			)
			AS NVARCHAR(50)
		) AS PluginType,
		DialogCode,
		DialogName,
		DialogStyle,
		WidthRatio,
		HeightRatio,
		IsCloseFrmAlerts,
		IsCloseFrmRfTreeView,
		IsFullScreen,
		IsDisableMaxBox,
		IsProtected,
		UDialogHint,
		Remark,
		------------------
		Tab1Name,
		Tab1Submit_Proc,
		Tab1Submit_format,
		Tab1Submit_BtnName,
		Tab1UD_SelectPkidML,
		Tab1Submit_IsCHideData,
		Tab1Submit_BtnHide,
		Tab1Submit_IsOKAutoQuery,
		Tab1Submit_IsOKRfTreeView,
		Tab1Query_BtnHide,
		Tab1Delete_Proc,
		Tab1Delete_IsOKAutoQuery,
		Tab1Grid_IsRowNum,
		Tab1Grid_IsRowSelectSummary,
		'' AS Line1,
		Tab1AG_Name,
		Tab1AG_Proc,
		Tab1AG_QueryAutoFilte,
		Tab1AG_AreaPercent,
		Tab1AG_NewRowFilte,
		Tab1AG_QueryRowColumnQty,
		Tab1AG_QueryColumnWidth,
		Tab1AG_IsHide,
		Tab1AG_QueryLinkFields,
		Tab1AG_QueryReadFields,
		Tab1AG_QueryNotInputFields,
		Tab1AG_QueryEnterFields,
		Tab1AG_QueryColumnNeedRow,
		Tab1AG_QueryMainViewValue,
		Tab1AG_Fixed,
		Tab1AG_Edit,
		Tab1AG_ViewList,
		Tab1AG_ViewListFilter,
		Tab1AG_ViewListLink,
		Tab1AG_NotCopyField,
		Tab1AG_DateShowTime,
		Tab1AG_MergedCell,
		Tab1AG_Summary,
		'' AS Line2,
		Tab1BG_Name,
		Tab1BG_Proc,
		Tab1BG_NewRowFilte,
		Tab1BG_Fixed,
		Tab1BG_Edit,
		Tab1BG_ViewList,
		Tab1BG_ViewListFilter,
		Tab1BG_ViewListLink,
		Tab1BG_NotCopyField,
		Tab1BG_DateShowTime,
		Tab1BG_MergedCell,
		Tab1BG_Summary,
		---------------------
		Tab2Name,
		Tab2Submit_Proc,
		Tab2Submit_format,
		Tab2Submit_BtnName,
		Tab2UD_SelectPkidML,
		Tab2Submit_IsCHideData,
		Tab2Submit_BtnHide,
		Tab2Submit_IsOKAutoQuery,
		Tab2Submit_IsOKRfTreeView,
		Tab2Query_BtnHide,
		Tab2Delete_Proc,
		Tab2Delete_IsOKAutoQuery,
		Tab2Grid_IsRowNum,
		Tab2Grid_IsRowSelectSummary,
		'' AS Line3,
		Tab2AG_Name,
		Tab2AG_Proc,
		Tab2AG_QueryAutoFilte,
		Tab2AG_AreaPercent,
		Tab2AG_NewRowFilte,
		Tab2AG_QueryRowColumnQty,
		Tab2AG_QueryColumnWidth,
		Tab2AG_IsHide,
		Tab2AG_QueryLinkFields,
		Tab2AG_QueryReadFields,
		Tab2AG_QueryNotInputFields,
		Tab2AG_QueryEnterFields,
		Tab2AG_QueryColumnNeedRow,
		Tab2AG_QueryMainViewValue,
		Tab2AG_Fixed,
		Tab2AG_Edit,
		Tab2AG_ViewList,
		Tab2AG_ViewListFilter,
		Tab2AG_ViewListLink,
		Tab2AG_NotCopyField,
		Tab2AG_DateShowTime,
		Tab2AG_MergedCell,
		Tab2AG_Summary,
		'' AS Line4,
		Tab2BG_Name,
		Tab2BG_Proc,
		Tab2BG_NewRowFilte,
		Tab2BG_Fixed,
		Tab2BG_Edit,
		Tab2BG_ViewList,
		Tab2BG_ViewListFilter,
		Tab2BG_ViewListLink,
		Tab2BG_NotCopyField,
		Tab2BG_DateShowTime,
		Tab2BG_MergedCell,
		Tab2BG_Summary
	FROM dbo.OrBitUserDialog
	WHERE OrBitUserDialogId=@I_PKId

	RETURN 0

END




