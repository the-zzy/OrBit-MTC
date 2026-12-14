
-- =============================================
-- Author:		<benson>
-- Create date: <2016-12-12>
-- Description:	为PredictInStorageItemPalletSN创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[KDPredictInStorageItemTreeView]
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
		SELECT     
			KDPredictInStorageItem.KDPredictInStorageItemId,
			KDPredictInStorageItem.IsSelect,
			KDPredictInStorageItem.PalletSN,
			T2.BoxQty,
			case when KDPredictInStorageItem.AffirmResult='0' then '待确认' 
				when KDPredictInStorageItem.AffirmResult='1' then '已确认入库' else '确认NG' end as AffirmResult,
			PersonInfo.PersonName as AffirmOperator,
			CONVERT(varchar(100),KDPredictInStorageItem.AffirmDate, 120) AffirmDate
		FROM        KDPredictInStorageItem
		left join PersonInfo on PersonInfo.PersonNumber=KDPredictInStorageItem.AffirmOperator
		left join (select count(distinct BoxSN) as BoxQty,KDPalletInfo.PalletSN from ShipPallet 
			inner join KDPalletInfo on KDPalletInfo.PalletSN=ShipPallet.PalletSN 
			where ShipPallet.IsCancel=0  group by KDPalletInfo.PalletSN) 
			T2 on T2.PalletSN=KDPredictInStorageItem.PalletSN and KDPredictInStorageItem.IsCancel=0
		where KDPredictInStorageItem.KDPredictInStorageId=@I_ParentPKId 
		order by KDPredictInStorageItem.PalletSN

		return 0
	end
		
	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
	    SELECT     
			KDPredictInStorageItem.KDPredictInStorageItemId,
			KDPredictInStorageItem.IsSelect,
			KDPredictInStorageItem.PalletSN,
			T2.BoxQty,
			case when KDPredictInStorageItem.AffirmResult='0' then '待确认' 
				when KDPredictInStorageItem.AffirmResult='1' then '已确认入库' else '确认NG' end as AffirmResult,
			PersonInfo.PersonName as AffirmOperator,
			CONVERT(varchar(100),KDPredictInStorageItem.AffirmDate, 120) AffirmDate
		FROM        KDPredictInStorageItem
		left join PersonInfo on PersonInfo.PersonNumber=KDPredictInStorageItem.AffirmOperator
		left join (select count(distinct BoxSN) as BoxQty,KDPalletInfo.PalletSN from ShipPallet 
			inner join KDPalletInfo on KDPalletInfo.PalletSN=ShipPallet.PalletSN 
			where ShipPallet.IsCancel=0  group by KDPalletInfo.PalletSN) 
			T2 on T2.PalletSN=KDPredictInStorageItem.PalletSN and KDPredictInStorageItem.IsCancel=0
		where KDPredictInStorageItemId=@I_PKId 
		order by KDPredictInStorageItem.CreateDate desc

		return 0
	end
	
	--向前台返回所有的数据时执行
	SELECT     
		KDPredictInStorageItem.KDPredictInStorageItemId,
		KDPredictInStorageItem.IsSelect,
		KDPredictInStorageItem.PalletSN,
		T2.BoxQty,
		case when KDPredictInStorageItem.AffirmResult='0' then '待确认' 
			when KDPredictInStorageItem.AffirmResult='1' then '已确认入库' else '确认NG' end as AffirmResult,
		PersonInfo.PersonName as AffirmOperator,
		CONVERT(varchar(100),KDPredictInStorageItem.AffirmDate, 120) AffirmDate
	FROM        KDPredictInStorageItem
	left join PersonInfo on PersonInfo.PersonNumber=KDPredictInStorageItem.AffirmOperator
	left join (select count(distinct BoxSN) as BoxQty,KDPalletInfo.PalletSN from ShipPallet 
		inner join KDPalletInfo on KDPalletInfo.PalletSN=ShipPallet.PalletSN 
		where ShipPallet.IsCancel=0  group by KDPalletInfo.PalletSN) 
		T2 on T2.PalletSN=KDPredictInStorageItem.PalletSN and KDPredictInStorageItem.IsCancel=0
	order by KDPredictInStorageItem.CreateDate desc

	return 0
END