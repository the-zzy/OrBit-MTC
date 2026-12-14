
-- =============================================
-- Author:      <OrBit Team Orbchay HH0102>
-- Create date: <06  4 2021  4:01PM>
-- Description: 为OrBitUserDialog创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrBitUserDialogSaveData]
@I_ReturnMessage NVARCHAR(MAX)='' OUTPUT,      --返回的信息,支持多语言
@I_IsNewRow BIT = 0 OUTPUT,                    --向客户端报告是否是新行
@I_ExceptionFieldName NVARCHAR(100)='' OUTPUT, --向客户端报告引起冲突的字段
@I_LanguageId CHAR(1)='1',                     --客户端传入的语言ID
@I_PlugInCommand VARCHAR(5)='',                --插件命令
@I_OrBitUserId CHAR(12)='',                    --用户ID
@I_OrBitUserName NVARCHAR(100)='',             --用户名
@I_ResourceId CHAR(12)='',                     --资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName NVARCHAR(100)='',              --资源名
@I_PKId CHAR(12) = '',                         --主键
@I_SourcePKId CHAR(12)='',                     --执行拷贝时传入的源主键  
@I_ParentPKId CHAR(12)='',                     --父级主键
@I_Parameter NVARCHAR(100)='',                 --插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现.

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！
@PluginTypeCode CHAR(1)='',
@PluginType NVARCHAR(50)='',
@DialogCode NVARCHAR(50)='',
@DialogName NVARCHAR(200)='',
@DialogStyle VARCHAR(2)='',
@WidthRatio INT=0,
@HeightRatio INT=0,
@IsCloseFrmAlerts BIT=0,
@IsCloseFrmRfTreeView BIT=0,
@IsFullScreen BIT=0,
@IsDisableMaxBox BIT=0,
@IsProtected BIT=0,
@UDialogHint NVARCHAR(200)='',
@Remark NVARCHAR(300)='',
@Tab1Name NVARCHAR(50)='',
@Tab1Submit_Proc NVARCHAR(200)='',
@Tab1Submit_format VARCHAR(20)='',
@Tab1Submit_BtnName NVARCHAR(50)='',
@Tab1UD_SelectPkidML BIT=0,
@Tab1Submit_IsCHideData BIT=0,
@Tab1Submit_BtnHide BIT=0,
@Tab1Submit_IsOKAutoQuery BIT=0,
@Tab1Submit_IsOKRfTreeView BIT=0,
@Tab1Query_BtnHide BIT=0,
@Tab1Delete_Proc NVARCHAR(200)='',
@Tab1Delete_IsOKAutoQuery BIT=0,
@Tab1Grid_IsRowNum BIT=0,
@Tab1Grid_IsRowSelectSummary BIT=0,
@Line1 VARCHAR(1)='',
@Tab1AG_Name NVARCHAR(50)='',
@Tab1AG_Proc NVARCHAR(200)='',
@Tab1AG_QueryAutoFilte BIT=0,
@Tab1AG_AreaPercent INT=0,
@Tab1AG_NewRowFilte BIT=0,
@Tab1AG_QueryRowColumnQty INT=0,
@Tab1AG_QueryColumnWidth INT=0,
@Tab1AG_IsHide BIT=0,
@Tab1AG_QueryLinkFields NVARCHAR(MAX)='',
@Tab1AG_QueryReadFields NVARCHAR(MAX)='',
@Tab1AG_QueryNotInputFields NVARCHAR(MAX)='',
@Tab1AG_QueryEnterFields NVARCHAR(MAX)='',
@Tab1AG_QueryColumnNeedRow NVARCHAR(MAX)='',
@Tab1AG_QueryMainViewValue NVARCHAR(MAX)='',
@Tab1AG_Fixed NVARCHAR(MAX)='',
@Tab1AG_Edit NVARCHAR(MAX)='',
@Tab1AG_ViewList NVARCHAR(MAX)='',
@Tab1AG_ViewListFilter NVARCHAR(MAX)='',
@Tab1AG_ViewListLink NVARCHAR(MAX)='',
@Tab1AG_NotCopyField NVARCHAR(MAX)='',
@Tab1AG_DateShowTime NVARCHAR(MAX)='',
@Tab1AG_MergedCell NVARCHAR(MAX)='',
@Tab1AG_Summary NVARCHAR(MAX)='',
@Line2 VARCHAR(1)='',
@Tab1BG_Name NVARCHAR(50)='',
@Tab1BG_Proc NVARCHAR(200)='',
@Tab1BG_NewRowFilte BIT=0,
@Tab1BG_Fixed NVARCHAR(MAX)='',
@Tab1BG_Edit NVARCHAR(MAX)='',
@Tab1BG_ViewList NVARCHAR(MAX)='',
@Tab1BG_ViewListFilter NVARCHAR(MAX)='',
@Tab1BG_ViewListLink NVARCHAR(MAX)='',
@Tab1BG_NotCopyField NVARCHAR(MAX)='',
@Tab1BG_DateShowTime NVARCHAR(MAX)='',
@Tab1BG_MergedCell NVARCHAR(MAX)='',
@Tab1BG_Summary NVARCHAR(MAX)='',
@Tab2Name NVARCHAR(50)='',
@Tab2Submit_Proc NVARCHAR(200)='',
@Tab2Submit_format VARCHAR(20)='',
@Tab2Submit_BtnName NVARCHAR(50)='',
@Tab2UD_SelectPkidML BIT=0,
@Tab2Submit_IsCHideData BIT=0,
@Tab2Submit_BtnHide BIT=0,
@Tab2Submit_IsOKAutoQuery BIT=0,
@Tab2Submit_IsOKRfTreeView BIT=0,
@Tab2Query_BtnHide BIT=0,
@Tab2Delete_Proc NVARCHAR(200)='',
@Tab2Delete_IsOKAutoQuery BIT=0,
@Tab2Grid_IsRowNum BIT=0,
@Tab2Grid_IsRowSelectSummary BIT=0,
@Line3 VARCHAR(1)='',
@Tab2AG_Name NVARCHAR(50)='',
@Tab2AG_Proc NVARCHAR(200)='',
@Tab2AG_QueryAutoFilte BIT=0,
@Tab2AG_AreaPercent INT=0,
@Tab2AG_NewRowFilte BIT=0,
@Tab2AG_QueryRowColumnQty INT=0,
@Tab2AG_QueryColumnWidth INT=0,
@Tab2AG_IsHide BIT=0,
@Tab2AG_QueryLinkFields NVARCHAR(MAX)='',
@Tab2AG_QueryReadFields NVARCHAR(MAX)='',
@Tab2AG_QueryNotInputFields NVARCHAR(MAX)='',
@Tab2AG_QueryEnterFields NVARCHAR(MAX)='',
@Tab2AG_QueryColumnNeedRow NVARCHAR(MAX)='',
@Tab2AG_QueryMainViewValue NVARCHAR(MAX)='',
@Tab2AG_Fixed NVARCHAR(MAX)='',
@Tab2AG_Edit NVARCHAR(MAX)='',
@Tab2AG_ViewList NVARCHAR(MAX)='',
@Tab2AG_ViewListFilter NVARCHAR(MAX)='',
@Tab2AG_ViewListLink NVARCHAR(MAX)='',
@Tab2AG_NotCopyField NVARCHAR(MAX)='',
@Tab2AG_DateShowTime NVARCHAR(MAX)='',
@Tab2AG_MergedCell NVARCHAR(MAX)='',
@Tab2AG_Summary NVARCHAR(MAX)='',
@Line4 VARCHAR(1)='',
@Tab2BG_Name NVARCHAR(50)='',
@Tab2BG_Proc NVARCHAR(200)='',
@Tab2BG_NewRowFilte BIT=0,
@Tab2BG_Fixed NVARCHAR(MAX)='',
@Tab2BG_Edit NVARCHAR(MAX)='',
@Tab2BG_ViewList NVARCHAR(MAX)='',
@Tab2BG_ViewListFilter NVARCHAR(MAX)='',
@Tab2BG_ViewListLink NVARCHAR(MAX)='',
@Tab2BG_NotCopyField NVARCHAR(MAX)='',
@Tab2BG_DateShowTime NVARCHAR(MAX)='',
@Tab2BG_MergedCell NVARCHAR(MAX)='',
@Tab2BG_Summary NVARCHAR(MAX)=''

AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

	DECLARE @ModifyObject NVARCHAR(50)
	DECLARE @ModifyType NVARCHAR(20)
	DECLARE	@return_value INT
	DECLARE @S_ReturnMessage NVARCHAR(100)

	DECLARE @FieldsValueOld NVARCHAR(MAX)
	DECLARE @FieldsValueNew NVARCHAR(MAX)
	DECLARE @FieldsChanged NVARCHAR(MAX)

	SET @I_ReturnMessage=''
	SET @I_IsNewRow = 0
	SET @I_ExceptionFieldName=''
	SET @ModifyObject='OrBitUserDialog'   --这里必须要是当前操作的表名
	SET @ModifyType =''
	
	--没有申请到主键就退出
	IF LTRIM(@I_PKId)=''
	BEGIN
		SET @I_ReturnMessage='No PKId applied'
		RETURN -1
	END


	--各种规则检查段开始
	--判断是否有命名冲突
	-- if exists(select XXXXId from XXXX 
	--	where XXXXName=@XXXXName and XXXId  != @I_PKId)		
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='XXXName'
	--		return -1
	--	end

	IF EXISTS(SELECT 1 FROM dbo.OrBitUserDialog WHERE DialogCode=@DialogCode AND OrBitUserDialogId<>@I_PKId)
	BEGIN
		SET @I_ReturnMessage='ServerMessage:对话框【'+@DialogCode+'】重复！'
		RETURN -1
	END


	--IF @PluginTypeCode='2'
	--BEGIN
	--	IF ISNULL(@Tab1Submit_Proc,'')<>''
	--	BEGIN
	--		SET @I_ReturnMessage='ServerMessage:插件类型为【MES事务对象】时，【页签1】的提交存储过程不用输入，使用的是“MES事务对象的方法”，请检查！'
	--		SET @I_ExceptionFieldName='Tab1Submit_Proc'
	--		RETURN -1
	--	END

	--	IF ISNULL(@Tab2Submit_Proc,'')<>''
	--	BEGIN
	--		SET @I_ReturnMessage='ServerMessage:插件类型为【MES事务对象】时，【页签2】的提交存储过程不用输入，使用的是“MES事务对象的方法”，请检查！'
	--		SET @I_ExceptionFieldName='Tab2Submit_Proc'
	--		RETURN -1
	--	END
	--END



	IF NOT EXISTS(SELECT OrBitUserDialogId FROM dbo.OrBitUserDialog WHERE OrBitUserDialogId=@I_PKId)
	BEGIN
		INSERT INTO dbo.OrBitUserDialog
			(
				OrBitUserDialogId,
				DialogCode,
				DialogName,
				DialogStyle,
				WidthRatio,
				HeightRatio,
				PluginType,
				IsCloseFrmRfTreeView,
				IsCloseFrmAlerts,
				UDialogHint,
				Remark,
				IsProtected,
				IsFullScreen,
				IsDisableMaxBox,
				Tab1Name,
				Tab1AG_Name,
				Tab1AG_Proc,
				Tab1AG_Fixed,
				Tab1AG_Edit,
				Tab1AG_ViewList,
				Tab1AG_ViewListFilter,
				Tab1AG_ViewListLink,
				Tab1AG_AreaPercent,
				Tab1AG_NewRowFilte,
				Tab1AG_NotCopyField,
				Tab1AG_DateShowTime,
				Tab1AG_MergedCell,
				Tab1AG_Summary,
				Tab1AG_QueryLinkFields,
				Tab1AG_QueryReadFields,
				Tab1AG_QueryNotInputFields,
				Tab1AG_QueryAutoFilte,
				Tab1AG_QueryEnterFields,
				Tab1AG_QueryRowColumnQty,
				Tab1AG_QueryColumnWidth,
				Tab1AG_QueryColumnNeedRow,
				Tab1AG_QueryMainViewValue,
				Tab1AG_IsHide,
				Tab1BG_Name,
				Tab1BG_Proc,
				Tab1BG_Fixed,
				Tab1BG_Edit,
				Tab1BG_ViewList,
				Tab1BG_ViewListFilter,
				Tab1BG_ViewListLink,
				Tab1BG_NewRowFilte,
				Tab1BG_NotCopyField,
				Tab1BG_DateShowTime,
				Tab1BG_MergedCell,
				Tab1BG_Summary,
				Tab1Submit_Proc,
				Tab1Submit_format,
				Tab1Submit_BtnName,
				Tab1Submit_IsCHideData,
				Tab1Query_BtnHide,
				Tab1Submit_BtnHide,
				Tab1UD_SelectPkidML,
				Tab1Delete_Proc,
				Tab1Submit_IsOKAutoQuery,
				Tab1Submit_IsOKRfTreeView,
				Tab1Delete_IsOKAutoQuery,
				Tab1Grid_IsRowNum,
				Tab1Grid_IsRowSelectSummary,
				Tab2Name,
				Tab2AG_Name,
				Tab2AG_Proc,
				Tab2AG_Fixed,
				Tab2AG_Edit,
				Tab2AG_ViewList,
				Tab2AG_ViewListFilter,
				Tab2AG_ViewListLink,
				Tab2AG_AreaPercent,
				Tab2AG_NewRowFilte,
				Tab2AG_NotCopyField,
				Tab2AG_DateShowTime,
				Tab2AG_MergedCell,
				Tab2AG_Summary,
				Tab2AG_QueryLinkFields,
				Tab2AG_QueryReadFields,
				Tab2AG_QueryNotInputFields,
				Tab2AG_QueryAutoFilte,
				Tab2AG_QueryEnterFields,
				Tab2AG_QueryRowColumnQty,
				Tab2AG_QueryColumnWidth,
				Tab2AG_QueryColumnNeedRow,
				Tab2AG_QueryMainViewValue,
				Tab2AG_IsHide,
				Tab2BG_Name,
				Tab2BG_Proc,
				Tab2BG_Fixed,
				Tab2BG_Edit,
				Tab2BG_ViewList,
				Tab2BG_ViewListFilter,
				Tab2BG_ViewListLink,
				Tab2BG_NewRowFilte,
				Tab2BG_NotCopyField,
				Tab2BG_DateShowTime,
				Tab2BG_MergedCell,
				Tab2BG_Summary,
				Tab2Submit_Proc,
				Tab2Submit_format,
				Tab2Submit_BtnName,
				Tab2Submit_IsCHideData,
				Tab2Query_BtnHide,
				Tab2Submit_BtnHide,
				Tab2UD_SelectPkidML,
				Tab2Delete_Proc,
				Tab2Submit_IsOKAutoQuery,
				Tab2Submit_IsOKRfTreeView,
				Tab2Delete_IsOKAutoQuery,
				Tab2Grid_IsRowNum,
				Tab2Grid_IsRowSelectSummary,
				CreateDate,
				CreateUserName
			)
		VALUES
			(
				@I_PKId,
				@DialogCode,
				@DialogName,
				@DialogStyle,
				@WidthRatio,
				@HeightRatio,
				@PluginTypeCode,
				@IsCloseFrmRfTreeView,
				@IsCloseFrmAlerts,
				@UDialogHint,
				@Remark,
				@IsProtected,
				@IsFullScreen,
				@IsDisableMaxBox,
				@Tab1Name,
				@Tab1AG_Name,
				@Tab1AG_Proc,
				@Tab1AG_Fixed,
				@Tab1AG_Edit,
				@Tab1AG_ViewList,
				@Tab1AG_ViewListFilter,
				@Tab1AG_ViewListLink,
				@Tab1AG_AreaPercent,
				@Tab1AG_NewRowFilte,
				@Tab1AG_NotCopyField,
				@Tab1AG_DateShowTime,
				@Tab1AG_MergedCell,
				@Tab1AG_Summary,
				@Tab1AG_QueryLinkFields,
				@Tab1AG_QueryReadFields,
				@Tab1AG_QueryNotInputFields,
				@Tab1AG_QueryAutoFilte,
				@Tab1AG_QueryEnterFields,
				@Tab1AG_QueryRowColumnQty,
				@Tab1AG_QueryColumnWidth,
				@Tab1AG_QueryColumnNeedRow,
				@Tab1AG_QueryMainViewValue,
				@Tab1AG_IsHide,
				@Tab1BG_Name,
				@Tab1BG_Proc,
				@Tab1BG_Fixed,
				@Tab1BG_Edit,
				@Tab1BG_ViewList,
				@Tab1BG_ViewListFilter,
				@Tab1BG_ViewListLink,
				@Tab1BG_NewRowFilte,
				@Tab1BG_NotCopyField,
				@Tab1BG_DateShowTime,
				@Tab1BG_MergedCell,
				@Tab1BG_Summary,
				@Tab1Submit_Proc,
				@Tab1Submit_format,
				@Tab1Submit_BtnName,
				@Tab1Submit_IsCHideData,
				@Tab1Query_BtnHide,
				@Tab1Submit_BtnHide,
				@Tab1UD_SelectPkidML,
				@Tab1Delete_Proc,
				@Tab1Submit_IsOKAutoQuery,
				@Tab1Submit_IsOKRfTreeView,
				@Tab1Delete_IsOKAutoQuery,
				@Tab1Grid_IsRowNum,
				@Tab1Grid_IsRowSelectSummary,
				@Tab2Name,
				@Tab2AG_Name,
				@Tab2AG_Proc,
				@Tab2AG_Fixed,
				@Tab2AG_Edit,
				@Tab2AG_ViewList,
				@Tab2AG_ViewListFilter,
				@Tab2AG_ViewListLink,
				@Tab2AG_AreaPercent,
				@Tab2AG_NewRowFilte,
				@Tab2AG_NotCopyField,
				@Tab2AG_DateShowTime,
				@Tab2AG_MergedCell,
				@Tab2AG_Summary,
				@Tab2AG_QueryLinkFields,
				@Tab2AG_QueryReadFields,
				@Tab2AG_QueryNotInputFields,
				@Tab2AG_QueryAutoFilte,
				@Tab2AG_QueryEnterFields,
				@Tab2AG_QueryRowColumnQty,
				@Tab2AG_QueryColumnWidth,
				@Tab2AG_QueryColumnNeedRow,
				@Tab1AG_QueryMainViewValue,
				@Tab2AG_IsHide,
				@Tab2BG_Name,
				@Tab2BG_Proc,
				@Tab2BG_Fixed,
				@Tab2BG_Edit,
				@Tab2BG_ViewList,
				@Tab2BG_ViewListFilter,
				@Tab2BG_ViewListLink,
				@Tab2BG_NewRowFilte,
				@Tab2BG_NotCopyField,
				@Tab2BG_DateShowTime,
				@Tab2BG_MergedCell,
				@Tab2BG_Summary,
				@Tab2Submit_Proc,
				@Tab2Submit_format,
				@Tab2Submit_BtnName,
				@Tab2Submit_IsCHideData,
				@Tab2Query_BtnHide,
				@Tab2Submit_BtnHide,
				@Tab2UD_SelectPkidML,
				@Tab2Delete_Proc,
				@Tab2Submit_IsOKAutoQuery,
				@Tab2Submit_IsOKRfTreeView,
				@Tab2Delete_IsOKAutoQuery,
				@Tab2Grid_IsRowNum,
				@Tab2Grid_IsRowSelectSummary,
				GETDATE(),
				@I_OrBitUserName
			)

		SET @I_IsNewRow=1
		SET @ModifyType='Insert'
		--获取刚刚插入的记录
		EXEC dbo.SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged OUTPUT

	END
	ELSE
	BEGIN
		DECLARE @TempStr NVARCHAR(50)=''

		SELECT @TempStr=DialogCode
		FROM dbo.OrBitUserDialog
		WHERE OrBitUserDialog.OrBitUserDialogId=@I_PKId

		IF ISNULL(@TempStr,'')<>'' 
		AND  EXISTS(SELECT 1 FROM dbo.SysMetadataMethod WHERE SysMetadataMethod.UDialogParameter=@TempStr)
		BEGIN
			UPDATE dbo.SysMetadataMethod SET 
				UDialogParameter=@DialogCode
			WHERE SysMetadataMethod.UDialogParameter=@TempStr
		END

		
		--获更新前的记录
		EXEC dbo.SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld OUTPUT

		UPDATE dbo.OrBitUserDialog SET 
			DialogCode=@DialogCode,
			DialogName=@DialogName,
			DialogStyle=@DialogStyle,
			WidthRatio=@WidthRatio,
			HeightRatio=@HeightRatio,
			PluginType=@PluginTypeCode,
			IsCloseFrmRfTreeView=@IsCloseFrmRfTreeView,
			IsCloseFrmAlerts=@IsCloseFrmAlerts,
			UDialogHint=@UDialogHint,
			Remark=@Remark,
			IsProtected=@IsProtected,
			IsFullScreen=@IsFullScreen,
			IsDisableMaxBox=@IsDisableMaxBox,
			Tab1Name=@Tab1Name,
			Tab1AG_Name=@Tab1AG_Name,
			Tab1AG_Proc=@Tab1AG_Proc,
			Tab1AG_Fixed=@Tab1AG_Fixed,
			Tab1AG_Edit=@Tab1AG_Edit,
			Tab1AG_ViewList=@Tab1AG_ViewList,
			Tab1AG_ViewListFilter=@Tab1AG_ViewListFilter,
			Tab1AG_ViewListLink=@Tab1AG_ViewListLink,
			Tab1AG_AreaPercent=@Tab1AG_AreaPercent,
			Tab1AG_NewRowFilte=@Tab1AG_NewRowFilte,
			Tab1AG_NotCopyField=@Tab1AG_NotCopyField,
			Tab1AG_DateShowTime=@Tab1AG_DateShowTime,
			Tab1AG_MergedCell=@Tab1AG_MergedCell,
			Tab1AG_Summary=@Tab1AG_Summary,
			Tab1AG_QueryLinkFields=@Tab1AG_QueryLinkFields,
			Tab1AG_QueryReadFields=@Tab1AG_QueryReadFields,
			Tab1AG_QueryNotInputFields=@Tab1AG_QueryNotInputFields,
			Tab1AG_QueryAutoFilte=@Tab1AG_QueryAutoFilte,
			Tab1AG_QueryEnterFields=@Tab1AG_QueryEnterFields,
			Tab1AG_QueryRowColumnQty=@Tab1AG_QueryRowColumnQty,
			Tab1AG_QueryColumnWidth=@Tab1AG_QueryColumnWidth,
			Tab1AG_QueryColumnNeedRow=@Tab1AG_QueryColumnNeedRow,
			Tab1AG_QueryMainViewValue=@Tab1AG_QueryMainViewValue,
			Tab1AG_IsHide=@Tab1AG_IsHide,
			Tab1BG_Name=@Tab1BG_Name,
			Tab1BG_Proc=@Tab1BG_Proc,
			Tab1BG_Fixed=@Tab1BG_Fixed,
			Tab1BG_Edit=@Tab1BG_Edit,
			Tab1BG_ViewList=@Tab1BG_ViewList,
			Tab1BG_ViewListFilter=@Tab1BG_ViewListFilter,
			Tab1BG_ViewListLink=@Tab1BG_ViewListLink,
			Tab1BG_NewRowFilte=@Tab1BG_NewRowFilte,
			Tab1BG_NotCopyField=@Tab1BG_NotCopyField,
			Tab1BG_DateShowTime=@Tab1BG_DateShowTime,
			Tab1BG_MergedCell=@Tab1BG_MergedCell,
			Tab1BG_Summary=@Tab1BG_Summary,
			Tab1Submit_Proc=@Tab1Submit_Proc,
			Tab1Submit_format=@Tab1Submit_format,
			Tab1Submit_BtnName=@Tab1Submit_BtnName,
			Tab1Submit_IsCHideData=@Tab1Submit_IsCHideData,
			Tab1Query_BtnHide=@Tab1Query_BtnHide,
			Tab1Submit_BtnHide=@Tab1Submit_BtnHide,
			Tab1UD_SelectPkidML=@Tab1UD_SelectPkidML,
			Tab1Delete_Proc=@Tab1Delete_Proc,
			Tab1Submit_IsOKAutoQuery=@Tab1Submit_IsOKAutoQuery,
			Tab1Submit_IsOKRfTreeView=@Tab1Submit_IsOKRfTreeView,
			Tab1Delete_IsOKAutoQuery=@Tab1Delete_IsOKAutoQuery,
			Tab1Grid_IsRowNum=@Tab1Grid_IsRowNum,
			Tab1Grid_IsRowSelectSummary=@Tab1Grid_IsRowSelectSummary,
			Tab2Name=@Tab2Name,
			Tab2AG_Name=@Tab2AG_Name,
			Tab2AG_Proc=@Tab2AG_Proc,
			Tab2AG_Fixed=@Tab2AG_Fixed,
			Tab2AG_Edit=@Tab2AG_Edit,
			Tab2AG_ViewList=@Tab2AG_ViewList,
			Tab2AG_ViewListFilter=@Tab2AG_ViewListFilter,
			Tab2AG_ViewListLink=@Tab2AG_ViewListLink,
			Tab2AG_AreaPercent=@Tab2AG_AreaPercent,
			Tab2AG_NewRowFilte=@Tab2AG_NewRowFilte,
			Tab2AG_NotCopyField=@Tab2AG_NotCopyField,
			Tab2AG_DateShowTime=@Tab2AG_DateShowTime,
			Tab2AG_MergedCell=@Tab2AG_MergedCell,
			Tab2AG_Summary=@Tab2AG_Summary,
			Tab2AG_QueryLinkFields=@Tab2AG_QueryLinkFields,
			Tab2AG_QueryReadFields=@Tab2AG_QueryReadFields,
			Tab2AG_QueryNotInputFields=@Tab2AG_QueryNotInputFields,
			Tab2AG_QueryAutoFilte=@Tab2AG_QueryAutoFilte,
			Tab2AG_QueryEnterFields=@Tab2AG_QueryEnterFields,
			Tab2AG_QueryRowColumnQty=@Tab2AG_QueryRowColumnQty,
			Tab2AG_QueryColumnWidth=@Tab2AG_QueryColumnWidth,
			Tab2AG_QueryColumnNeedRow=@Tab2AG_QueryColumnNeedRow,
			Tab2AG_QueryMainViewValue=@Tab2AG_QueryMainViewValue,
			Tab2AG_IsHide=@Tab2AG_IsHide,
			Tab2BG_Name=@Tab2BG_Name,
			Tab2BG_Proc=@Tab2BG_Proc,
			Tab2BG_Fixed=@Tab2BG_Fixed,
			Tab2BG_Edit=@Tab2BG_Edit,
			Tab2BG_ViewList=@Tab2BG_ViewList,
			Tab2BG_ViewListFilter=@Tab2BG_ViewListFilter,
			Tab2BG_ViewListLink=@Tab2BG_ViewListLink,
			Tab2BG_NewRowFilte=@Tab2BG_NewRowFilte,
			Tab2BG_NotCopyField=@Tab2BG_NotCopyField,
			Tab2BG_DateShowTime=@Tab2BG_DateShowTime,
			Tab2BG_MergedCell=@Tab2BG_MergedCell,
			Tab2BG_Summary=@Tab2BG_Summary,
			Tab2Submit_Proc=@Tab2Submit_Proc,
			Tab2Submit_format=@Tab2Submit_format,
			Tab2Submit_BtnName=@Tab2Submit_BtnName,
			Tab2Query_BtnHide=@Tab2Query_BtnHide,
			Tab2Submit_BtnHide=@Tab2Submit_BtnHide,
			Tab2Submit_IsCHideData=@Tab2Submit_IsCHideData,
			Tab2UD_SelectPkidML=@Tab2UD_SelectPkidML,
			Tab2Delete_Proc=@Tab2Delete_Proc,
			Tab2Submit_IsOKAutoQuery=@Tab2Submit_IsOKAutoQuery,
			Tab2Submit_IsOKRfTreeView=@Tab2Submit_IsOKRfTreeView,
			Tab2Delete_IsOKAutoQuery=@Tab2Delete_IsOKAutoQuery,
			Tab2Grid_IsRowNum=@Tab2Grid_IsRowNum,
			Tab2Grid_IsRowSelectSummary=@Tab2Grid_IsRowSelectSummary
		WHERE OrBitUserDialogId=@I_PKId

		SET @ModifyType='Update'
		--获更新后的记录,并进行比较
		EXEC dbo.SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew OUTPUT
		EXEC dbo.SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

	END

	--最后将所做的修改入修改历史中
	IF @FieldsChanged<>''
	EXEC [dbo].[SysWriteInModifyHistory]
		 @ObjectName = @ModifyObject,
		 @TablePKId = @I_PKId ,
		 @ModifyType = @ModifyType,
		 @UserName = @I_OrBitUserName,
		 @ModifyHistory =  @FieldsChanged

	RETURN 0

END




