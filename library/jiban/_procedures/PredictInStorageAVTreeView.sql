

-- =============================================
-- Author:		<Andraw>
-- Create date: <11 10 2016 10:51PM>
-- Description:	为PredictInStorage创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PredictInStorageAVTreeView]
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
	
	if @I_PlugInCommand='APIG'
	begin
		SELECT  
			TA.PredictInStorageId,   
			TA.PredictInStorageDate,
			[dbo].[RemoveZero](TA.SOName) as SOName,
			case when T2.AffirmResult='0' then '未确认' when T2.AffirmResult='1' then '部分确认'else '已确认' end AffirmResult,
			isnull(TD.PredictInStorageQty,0) as PredictInStorageQty,
			ProductRoot.ProductName,
			Site.SiteName,
			case when T2.AffirmResult='0' then '[RowColor:Y4Z]' 
				else '[RowColor:YDZ]' end ColorControlId 
		FROM        PredictInStorage TA
		left join Product on Product.ProductId=TA.ProductId
		left join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
		left join (select distinct AffirmResult,PredictInStorageId from PredictInStorageItemPalletSN where AffirmResult='0' and IsCancel=0) 
			T2 on T2.PredictInStorageId=TA.PredictInStorageId
		left join Site on Site.SiteId=TA.SiteId
		inner join Site_User S on Site.SiteId=s.SiteId and S.UserId=@I_OrBitUserId
		left join (select COUNT(PredictInStorageItemLotId) as PredictInStorageQty,TB.PredictInStorageId 
			from PredictInStorageItemLot TC inner join PredictInStorageItemPalletSN TB on TC.PredictInStorageItemPalletSNId=TB.PredictInStorageItemPalletSNId
			where TC.IsCancel=0 and TB.IsCancel=0
			group by TB.PredictInStorageId  ) TD on TD.PredictInStorageId=TA.PredictInStorageId
		where  TA.FactoryName=1010 and (TA.CreateDate>DATEADD(Day,-7,GETDATE()) or T2.AffirmResult='0' ) --增加条件，只查询前10天数据
		order by  TA.CreateDate desc
	end

	if @I_PlugInCommand='APIGA'
	begin
		SELECT  
			TA.PredictInStorageId,   
			TA.PredictInStorageDate,
			[dbo].[RemoveZero](TA.SOName) as SOName,
			case when T2.AffirmResult='0' then '未确认' when T2.AffirmResult='1' then '部分确认'else '已确认' end AffirmResult,
			isnull(TD.PredictInStorageQty,0) as PredictInStorageQty,
			ProductRoot.ProductName,
			Site.SiteName,
			case when T2.AffirmResult='0' then '[RowColor:Y4Z]' 
				else '[RowColor:YDZ]' end ColorControlId 
		FROM        PredictInStorage TA
		left join Product on Product.ProductId=TA.ProductId
		left join ProductRoot on ProductRoot.ProductRootId=Product.ProductRootId
		left join (select distinct AffirmResult,PredictInStorageId from PredictInStorageItemPalletSN where AffirmResult='0' and IsCancel=0) 
			T2 on T2.PredictInStorageId=TA.PredictInStorageId
		left join Site on Site.SiteId=TA.SiteId
		inner join Site_User S on Site.SiteId=s.SiteId and S.UserId=@I_OrBitUserId
		left join (select COUNT(PredictInStorageItemLotId) as PredictInStorageQty,TB.PredictInStorageId 
			from PredictInStorageItemLot TC inner join PredictInStorageItemPalletSN TB on TC.PredictInStorageItemPalletSNId=TB.PredictInStorageItemPalletSNId
			where TC.IsCancel=0 and TB.IsCancel=0
			group by TB.PredictInStorageId  ) TD on TD.PredictInStorageId=TA.PredictInStorageId
		where  TA.FactoryName=1010 --and (TA.CreateDate>DATEADD(Day,-7,GETDATE()) or T2.AffirmResult='0' ) --增加条件，只查询前10天数据
		order by  TA.CreateDate desc
	end

	return 0
END