
-- =============================================
-- Author:		<Andraw>
-- Create date: <2016.08.12>
-- Description:	删除OrderSetItem表的数据
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrderSetItemTVTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine	
	SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		declare @sql nvarchar(max)
		declare @fieldName nvarchar(4000)

		set @sql=''
		set @fieldName=''

		select @fieldName=@fieldName+',TA.'+FieldSetting.FieldName+' AS '+FieldSetting.FieldName+'_' from OrderFieldSettingItem 
		inner join FieldSetting on FieldSetting.FieldSettingId=OrderFieldSettingItem.FieldSettingId
		where OrderFieldSettingId=@I_ParentPKId

		set @fieldName=SUBSTRING(@fieldName,2,len(@fieldName))

		set @sql='SELECT TA.OrderSetItemId,TA.OrderFieldSettingId,TA.IsUsed,'+@fieldName+',TB.PrintCount,TA.Isprint as IsReworked,TA.Iscancel,ta.option1,ta.option9
					FROM OrderSetItem TA
					LEFT JOIN OrderSetItemPrint TB ON TB.OrderSetItemId=TA.OrderSetItemId
					WHERE TA.OrderFieldSettingId='''+@I_ParentPKId+''' 
					ORDER BY TA.CreateDate '

		exec (@sql)

		return 0

	end

	--向前台返回所有的数据时执行
	SELECT     
		OrderSetItemId,
        SNSTB as SNSTB_,
        SNUnit as SNUnit_,
        MacEth as MacEth_,
		CAID as CAID_,
        ChipId as ChipId_,
        MacBT as MacBT_,
        MacWifi2G4 as MacWifi2G4_,
        MacWifi5G as MacWifi5G_,
		EMMCID AS EMMCID,
        MacNrc as MacNrc_,
        MacCm as MacCm_,
        NuId as NuId_,
        SnSTBID as SnSTBID_,
        SnGD as SnGD_,
        SnPcba as SnPcba_,
        SnFinger as SnFinger_,
        SnPSU as SnPSU_,
        SnHdmiCable as SnHdmiCable_,
        SnRemote as SnRemote_,
        SnCard as SnCard_,
        IsPrint as IsReworked,
		Iscancel,option1
	FROM        OrderSetItem
	where OrderSetItemid=@I_PKId
	return 0
END