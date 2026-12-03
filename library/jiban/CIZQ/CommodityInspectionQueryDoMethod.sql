
-- =============================================
-- Author:		<Billy>
-- Create date: <2017.11.10>
-- Description:	整查条码查询维修记录
-- Revision: 1.00
-- =============================================
CREATE PROCEDURE [dbo].[CommodityInspectionQueryDoMethod]
@I_Sender nvarchar(200)='', --客户端执行按钮
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_ExceptionFieldName nvarchar(100)='' output, --向客户端报告引起冲突的字段
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKid char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)='',		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
@SerialNumber nvarchar(50)='',    -- 整机条码
@CommodityInspectionId char(12) ='',
@CommodityInspectionName nvarchar(100) ='' ,
@date datetime =null


AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
    


	select  CommodityInspection.CommodityInspectionId,CommodityInspection.CommodityInspectionName,CommodityInspectionItem.SerialNumber,CommodityInspectionItem.Models,
			CommodityInspectionItem.ReturnedMaterialBadnessReason,CommodityInspectionItem.RealBadnessReason,CommodityInspectionItem.SwingingBase,
			CommodityInspectionItem.RemoteControl,CommodityInspectionItem.InstructionBook,
			CommodityInspectionLog.ActualBadnessReason,CommodityInspectionLog.ReplaceParts,CommodityInspectionLog.TestCount,CommodityInspectionLog.CreateDate as [维修日期],
			CommodityInspectionPCBRepair.BarCodeSN,CommodityInspectionPCBRepair.RepairDate,CommodityInspectionPCBRepair.BadnessStatus,
			CommodityInspectionPCBRepair.BadnessReason,CommodityInspectionPCBRepair.PlaceNum
	 from CommodityInspectionItem
	left join CommodityInspectionLog on CommodityInspectionLog.CommodityInspectionItemId=CommodityInspectionItem.CommodityInspectionItemId and CommodityInspectionLog.LogType=0
	left join CommodityInspection  on CommodityInspection.CommodityInspectionId=CommodityInspectionItem.CommodityInspectionId
	left join CommodityInspectionPCBRepair on CommodityInspectionPCBRepair.BarCodeSN=CommodityInspectionLog.ObligateOptions4
	where   (CommodityInspectionItem.SerialNumber=@SerialNumber or @SerialNumber='')
	    and (CommodityInspection.CommodityInspectionId=@CommodityInspectionId or @CommodityInspectionId='')
		and (CONVERT(nvarchar(10),CommodityInspectionLog.CreateDate,112)=CONVERT(nvarchar(10),@date,112) or ISNULL(@date,'')='')
		order by CommodityInspection.CommodityInspectionId,CommodityInspectionItem.SerialNumber

	return 0
END