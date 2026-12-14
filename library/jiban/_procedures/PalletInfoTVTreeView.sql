
-- =============================================
-- Author:		<benson>
-- Create date: <06  8 2016  1:31PM>
-- Description:	为PalletInfo创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PalletInfoTVTreeView]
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

	declare @OrderName nvarchar(50)

	set @OrderName=''

	select @OrderName=OrderName from OrderFieldSetting where OrderFieldSettingId=@I_ParentPKId

	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		SELECT 
			distinct 
			PalletInfoId,
			PalletInfo.PalletSN,
			ShipPallet.BoxSN,
			PrintCount,
			CASE when ISNULL(ShipPallet.ShipPalletId,'')='' then '' else 'Y' end IsUsed
		FROM        PalletInfo
		left join ShipPallet on ShipPallet.PalletSN=PalletInfo.PalletSN and ShipPallet.IsCancel=0
		--left join (select ISNULL(ShipPalletId,'') as ShipPalletId,PalletSN from ShipPallet where IsCancel=0) T2 on T2.PalletSN=PalletInfo.PalletSN
		where PalletInfo.OrderName=@OrderName and PalletInfo.IsCancel=0
		   order by PalletInfo.PalletSN,ShipPallet.BoxSN
		return 0
	end

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		SELECT 
			distinct  
			PalletInfoId,
			PalletInfo.PalletSN,
			ShipPallet.BoxSN,
			PrintCount,
			CASE when ISNULL(ShipPallet.ShipPalletId,'')='' then '' else 'Y' end IsUsed
		FROM        PalletInfo
		left join ShipPallet on ShipPallet.PalletSN=PalletInfo.PalletSN and ShipPallet.IsCancel=0
		--left join (select ISNULL(ShipPalletId,'') as ShipPalletId,PalletSN from ShipPallet where IsCancel=0) T2 on T2.PalletSN=PalletInfo.PalletSN
		where PalletInfoId=@I_PKId  and PalletInfo.IsCancel=0
		 order by PalletInfo.PalletSN,ShipPallet.BoxSN
		return 0
	end
			
	--向前台返回所有的数据时执行
	SELECT  			
			PalletInfoId,
			--IsTemp,
			PalletInfo.PalletSN,
			ShipPallet.BoxSN as LotSN,
			PrintCount,
			CASE when ISNULL(ShipPallet.ShipPalletId,'')='' then '' else 'Y' end IsUsed
			--CASE (select ISNULL(COUNT(ShipPalletId),0) from ShipPallet where PalletSN=PalletInfo.PalletSN and IsCancel=0) when 0 then '' else 'Y' end IsUsed 
	FROM        PalletInfo
	   		  left join ShipPallet on ShipPallet.PalletSN=PalletInfo.PalletSN and ShipPallet.IsCancel=0
			  where   PalletInfo.IsCancel=0
	 order by PalletInfo.PalletSN,ShipPallet.BoxSN
	return 0
END