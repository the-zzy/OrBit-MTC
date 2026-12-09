
-- =============================================
-- Author:		<Andraw>
-- Create date: <12  1 2016  2:51PM>
-- Description:	为CustomerInspection创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[CustomerInspectionTreeView]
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

	--RETURN 

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		SELECT    
			TA.CustomerInspectionId, 
			TA.InStorageDate,
			TA.SOName,
			case when T2.AffirmResult='0' then '未确认' when T2.AffirmResult='1' then '部分确认'else '已确认' end AffirmResult,
			--TA.DetectedQty,
			ISNULL(T3.DetectedQty,0) as DetectedQty,
			TA.InStoragePlace
		FROM CustomerInspection TA WITH(NOLOCK)
		left join (select distinct JudgementResult as AffirmResult,CustomerInspectionId from CustomerInspectionItem WITH(NOLOCK) where JudgementResult='0') 
			T2 on T2.CustomerInspectionId=TA.CustomerInspectionId
		left join (select count(ShipBox.LotId) as DetectedQty,CustomerInspectionItem.CustomerInspectionId from CustomerInspectionItem WITH(NOLOCK) 
			inner join ShipPallet (NOLOCK) on ShipPallet.PalletSN=CustomerInspectionItem.PalletSN 
			inner join ShipBox (NOLOCK) on ShipBox.BoxSN=ShipPallet.BoxSN 
			WHERE ShipBox.IsCancel=0 AND CustomerInspectionItem.JudgementResult='0' and ShipPallet.IsCancel=0
			group by CustomerInspectionItem.CustomerInspectionId) T3 on T3.CustomerInspectionId=TA.CustomerInspectionId
		where TA.CustomerInspectionId=@I_PKId 
			order by InStorageDate desc
		return 0
	END
			
	--向前台返回所有的数据时执行
	SELECT    
		TA.CustomerInspectionId, 
        TA.InStorageDate,
		TA.SOName,
		case when T2.AffirmResult='0' then '未确认' when T2.AffirmResult='1' then '部分确认'else '已确认' end AffirmResult,
		ISNULL(T3.DetectedQty,0) as DetectedQty,
        TA.InStoragePlace,
		case when T2.AffirmResult='0' then '[RowColor:Y4Z]' 
			else '[RowColor:YDZ]' end ColorControlId 
	FROM CustomerInspection TA WITH(NOLOCK)
	left join (select distinct JudgementResult as AffirmResult,CustomerInspectionId from CustomerInspectionItem 
	     WITH(NOLOCK) where JudgementResult='0' AND CreateDate >= GETDATE() -90  and IsCancel=0) 
		T2 on T2.CustomerInspectionId=TA.CustomerInspectionId
	left join (select ISNULL(SUM(CurrentQty),0) as DetectedQty,CustomerInspectionId from CustomerInspectionItem WITH(NOLOCK) WHERE IsCancel=0 AND CreateDate >= GETDATE() -90
		group by CustomerInspectionItem.CustomerInspectionId) T3 on T3.CustomerInspectionId=TA.CustomerInspectionId
	inner join Site on Site.SiteId=TA.SiteId
	inner join Site_User S on Site.SiteId=S.SiteId 
	where S.UserId=@I_OrBitUserId

	order by InStorageDate desc

	return 0
END


--SELECT * FROM dbo.Site_User WHERE UserId ='SUR1000003IK' 
--SELECT * FROM dbo.SysUser WHERE UserName ='PZ3002'

--SELECT * FROM CustomerInspection WHERE CreateDate >='2021-04-02'

--SELECT    
--		TA.CustomerInspectionId, 
--        TA.InStorageDate,
--		TA.SOName,
--		case when T2.AffirmResult='0' then '未确认' when T2.AffirmResult='1' then '部分确认'else '已确认' end AffirmResult,
--		ISNULL(T3.DetectedQty,0) as DetectedQty,
--        TA.InStoragePlace,
--		case when T2.AffirmResult='0' then '[RowColor:Y4Z]' 
--			else '[RowColor:YDZ]' end ColorControlId 
--	FROM CustomerInspection TA WITH(NOLOCK)
--	left join (select distinct JudgementResult as AffirmResult,CustomerInspectionId from CustomerInspectionItem 
--	     WITH(NOLOCK) where JudgementResult='0' AND CreateDate >= GETDATE() -90  and IsCancel=0) 
--		T2 on T2.CustomerInspectionId=TA.CustomerInspectionId
--	left join (select ISNULL(SUM(CurrentQty),0) as DetectedQty,CustomerInspectionId from CustomerInspectionItem WITH(NOLOCK) WHERE IsCancel=0 AND CreateDate >= GETDATE() -90
--		group by CustomerInspectionItem.CustomerInspectionId) T3 on T3.CustomerInspectionId=TA.CustomerInspectionId
--	inner join Site on Site.SiteId=TA.SiteId
--	inner join Site_User S on Site.SiteId=S.SiteId 
--	where S.UserId='SUR1000003IK'







