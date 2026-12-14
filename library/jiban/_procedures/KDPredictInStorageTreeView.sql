
-- =============================================
-- Author:		<benson>
-- Create date: <12 12 2016 12:35PM>
-- Description:	为KDPredictInStorage创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[KDPredictInStorageTreeView]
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

	if @I_PKId<>''
	begin
		SELECT  
			TA.KDPredictInStorageId,   
			TA.PredictInStorageDate,
			TA.OrderName +'->'+
				case when T2.AffirmResult='0' then '未确认' when T2.AffirmResult='1' then '部分确认'else '已确认' end OrderName,
			KDOrderInfo.ProductCode as ProductName
		FROM        KDPredictInStorage TA
		inner join KDOrderInfo on KDOrderInfo.OrderName=TA.OrderName
		left join (select distinct AffirmResult,KDPredictInStorageId from KDPredictInStorageItem where AffirmResult='0') T2 on T2.KDPredictInStorageId=TA.KDPredictInStorageId
		where TA.KDPredictInStorageID=@I_PKId 
		order by  TA.CreateDate desc

		return 0
	end
			
	SELECT  
		TA.KDPredictInStorageId,   
		TA.PredictInStorageDate,
		TA.OrderName +'->'+
			case when T2.AffirmResult='0' then '未确认' when T2.AffirmResult='1' then '部分确认'else '已确认' end OrderName,
		KDOrderInfo.ProductCode as ProductName,
		S.SiteName
	FROM        KDPredictInStorage TA
	inner join KDOrderInfo on KDOrderInfo.OrderName=TA.OrderName
	left join (select distinct AffirmResult,KDPredictInStorageId from KDPredictInStorageItem where AffirmResult='0') T2 on T2.KDPredictInStorageId=TA.KDPredictInStorageId
	left join Site S on TA.SiteId=S.SiteId
	inner Join Site_User u on s.SiteId=u.SiteId and u.UserId=@I_OrBitUserId
	order by  TA.CreateDate desc

	return 0
END