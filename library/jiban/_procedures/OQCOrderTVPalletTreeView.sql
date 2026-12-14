
-- =============================================
-- Author:		<benson>
-- Create date: <09  4 2016 12:39PM>
-- Description:	为 OQCOrderTVItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OQCOrderTVPalletTreeView]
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


	--***************begin原来代码begin****************************
	--declare @OrderName nvarchar(50)

	--set @OrderName=''

	--declare @Lot table(
	--	LotId char(12)
	--)

	--declare @Temp table(
	--	PalletId nvarchar(50),		
	--	IsSelect bit,
	--	WorkcenterName nvarchar(50),
	--	PalletSN nvarchar(50),
	--	Checkstatus nvarchar(50),
	--	OQCOrderName nvarchar(50),
	--	AffirmResult nvarchar(50)
	--)

	--if @I_ParentPKId<>''
	--begin

	--		select 
	--			@OrderName=OrderName
	--		from OQCOrderTV 
	--		where OQCOrderTVId=@I_ParentPKId

	--	insert into @Lot(LotId)
	--	select LotId from Lot where Lot.OrderName=@OrderName and Lot.LotStatus='1'

	--	insert into @Temp(PalletId,IsSelect,WorkcenterName,PalletSN,Checkstatus,OQCOrderName,AffirmResult)
	--	select distinct
	--		ShipPallet.PalletSN as PalletId,
	--		ISNULL(T2.IsSelect,0) as IsSelect,			
	--		Workcenter.WorkcenterName,
	--		ShipPallet.PalletSN,
	--		CASE T2.IsSelect when 1 then '已送检' else '' end as CheckStatus,
	--		OQCOrderTV.OQCOrderName,
	--		CASE OQCOrderTV.AffirmResult when '0' then '待检' when '1' then '合格' when '2' then '不合格' when '3' then '免检' end as AffirmResult
	--	from ShipPallet
	--	inner join ShipBox on ShipBox.BoxSN=ShipPallet.BoxSN and ShipBox.IsCancel=0
	--	inner join @Lot Lot on Lot.LotId=ShipBox.LotId 
	--	left join SysUser on SysUser.UserId=ShipPallet.UserId
	--	left join Workcenter on Workcenter.WorkcenterId=SysUser.WorkcenterId
	--	left join (select ISNULL(IsSelect,0) as IsSelect,PalletSN,OQCOrderTVId from OQCOrderTVItem 
	--		where  OQCOrderTVItem.IsCancel=0 and OQCOrderTVItem.IsSelect=1) 
	--		T2 on T2.PalletSN=ShipPallet.PalletSN
	--	left join OQCOrderTV on OQCOrderTV.OQCOrderTVId=T2.OQCOrderTVId
	--	where ShipPallet.IsCancel=0

	--	select PalletId,WorkcenterName,PalletSN,Checkstatus,OQCOrderName,AffirmResult 
	--	from @Temp TA 
	--	order by TA.IsSelect,TA.PalletSN
	--	return 0
	--end
	--*******************************end原代码nd****************************



	
	--modify:gc3033  
	--如果父级Id存在  
	if @I_ParentPKId<>''
	begin
		
		declare @OrderName nvarchar(50)
		declare @OQCOrderTVId char(12)
		set @OrderName=''
		set @OQCOrderTVId=''

		--抽检信息表
		create table #OQCOrderTVItem(
			IsSelect bit,
			PalletSN nvarchar(100),
			OQCOrderTVId char(12)
		)
		create table #Pallet(
			PalletSN nvarchar(50),
			ShipPalletId char(12)
		)
		create index Pallet_ShipPalletId on #Pallet(ShipPalletId)

		create table #ShipPallet(
			PalletSN nvarchar(50),
			PalletOffLineDate datetime,
			UserId char(12)
		)
		--create index ShipPallet_1 on #ShipPallet(PalletSN)
		--create index ShipPallet_2 on #ShipPallet(UserId)
		create table #OutTemp (
			PalletId nvarchar(50),		
			IsSelect bit,
			WorkcenterName nvarchar(50),
			PalletSN nvarchar(50),
			Checkstatus nvarchar(50),
			OQCOrderName nvarchar(50),
			AffirmResult nvarchar(50),
			PalletOffLineDate datetime
		)


		create table #OutTempNotWorkcenter(
			PalletSN nvarchar(50),
		)
		--create index OutTempNotWorkcenter on #OutTempNotWorkcenter(PalletSN)

		create table #OutTempGetWorkcenter(
			PalletId nvarchar(50),
			PalletSN nvarchar(50),
			WorkcenterName nvarchar(50),
		)
	


		--获取父级表信息
		select 
			@OrderName=OrderName,
			@OQCOrderTVId=OQCOrderTVId
		from OQCOrderTV (NOLOCK)
		where OQCOrderTVId=@I_ParentPKId


		--获取OQCOrderTVItem
		insert into #OQCOrderTVItem(IsSelect,PalletSN,OQCOrderTVId)
		select ISNULL(IsSelect,0) as IsSelect,PalletSN,OQCOrderTVItem.OQCOrderTVId 
		from OQCOrderTVItem (NOLOCK)
		inner join OQCOrderTV (NOLOCK) ON OQCOrderTVItem.OQCOrderTVId= OQCOrderTV.OQCOrderTVId
		where OQCOrderTV.OrderName=@OrderName and OQCOrderTVItem.IsCancel=0 
		and OQCOrderTVItem.IsSelect=1

		--获取栈板表
		insert into #Pallet(PalletSN,ShipPalletId)
		select a.PalletSN,max(a.ShipPalletId) as ShipPalletId from
		ShipPallet a (NOLOCK)
		inner join PalletInfo b  (NOLOCK) ON a.PalletSN=b.PalletSN
		where b.OrderName=@OrderName and a.IsCancel=0
		group by a.PalletSN
		union all
		select a.PalletSN,max(a.ShipPalletId) as n from
		ShipPallet a(NOLOCK)
		inner join KDPalletInfo b (NOLOCK) on a.PalletSN=b.PalletSN
		inner join KDModuleOrder c (NOLOCK) on b.KDOrderInfoId=c.KDOrderInfoId
		where c.OrderName=@OrderName and a.IsCancel=0
		group by a.PalletSN

		insert into #ShipPallet(PalletSN,PalletOffLineDate,UserId)
		select a.PalletSN,b.CreateDate as PalletOffLineDate,b.UserId
		from #Pallet a
		left join ShipPallet b on a.ShipPalletId=b.ShipPalletId

		--删除临时表
		drop table #Pallet

		insert into #OutTemp(PalletId,IsSelect,WorkcenterName,PalletSN,Checkstatus,OQCOrderName,AffirmResult,PalletOffLineDate)
		select 
			ShipPallet.PalletSN as PalletId,
			ISNULL(T2.IsSelect,0) as IsSelect,			
			Workcenter.WorkcenterName,
			ShipPallet.PalletSN,
			CASE T2.IsSelect when 1 then '已送检' else '' end as CheckStatus,
			OQCOrderTV.OQCOrderName,
			CASE OQCOrderTV.AffirmResult when '0' then '待检' when '1' then '合格' when '2' then '不合格' when '3' then '免检' end as AffirmResult,
			ShipPallet.PalletOffLineDate
		from #ShipPallet ShipPallet
		left join SysUser (NOLOCK) on SysUser.UserId=ShipPallet.UserId
		left join Workcenter (NOLOCK) on Workcenter.WorkcenterId=SysUser.WorkcenterId
		left join #OQCOrderTVItem T2 on T2.PalletSN=ShipPallet.PalletSN
		left join OQCOrderTV (NOLOCK) on OQCOrderTV.OQCOrderTVId=T2.OQCOrderTVId



		
		insert into #OutTempNotWorkcenter(PalletSN)
		select PalletSN
		from #OutTemp where ISNULL(WorkcenterName,'')=''

		if exists(select 1 from #OutTempNotWorkcenter)
		begin
			--create table #Lot(
			--	Lotid char(12),
			--	WorkcenterId char(12)
			--)
			--insert into #Lot(Lotid,WorkcenterId)
			--select a.lotid,b.WorkcenterId from lot a
			--inner join TVAssembleOffline b on a.LotId=b.LotId and b.IsCancel=0
			--where OrderName=@OrderName and LotStatus='1'
			create table #Box(
				PalletSN nvarchar(50),
				BoxSN nvarchar(50)
			)
			insert into #Box
			select a.PalletSN,max(b.BoxSN) as BoxSN from #OutTempNotWorkcenter a
			inner join ShipPallet (NOLOCK) b on a.PalletSN=b.PalletSN and b.IsCancel=0
			group by a.PalletSN


			insert into #OutTempGetWorkcenter(PalletId,PalletSN,WorkcenterName)
			select distinct a.PalletSN as PalletId,a.PalletSN,f.WorkcenterName
			from #Box a
			inner join ShipBox c (NOLOCK) on a.BoxSN=c.BoxSN and c.IsCancel=0
			inner join TVAssembleOffline e (NOLOCK) on c.LotId=e.LotId and e.IsCancel=0
			left join Workcenter f (NOLOCK) on e.WorkcenterId=f.WorkcenterId

			drop table #Box


			--insert into #OutTempGetWorkcenter(PalletId,PalletSN,WorkcenterName)
			--select distinct a.PalletSN as PalletId,a.PalletSN,e.WorkcenterName
			--from  ShipPallet a
			--inner join ShipBox b on a.BoxSN=b.BoxSN and b.IsCancel=0
			--inner join  #OutTempNotWorkcenter c on a.PalletSN=c.PalletSN
			--inner join TVAssembleOffline d on b.LotId=d.LotId 
			--left join Workcenter e on d.WorkcenterId=e.WorkcenterId

			--删除临时表
			--drop table #Lot
		end
		

		--输出
		select
		 case isnull(TA.PalletId,'') when '' then TB.PalletId else TA.PalletId end as PalletId,
		case isnull(TA.WorkcenterName,'') when '' then TB.WorkcenterName else TA.WorkcenterName end as WorkcenterName,
		case isnull(TA.PalletSN,'') when '' then TB.PalletSN else TA.PalletSN end as PalletSN,
		Checkstatus,
		OQCOrderName,
		AffirmResult,
		PalletOffLineDate 
		from #OutTemp TA 
		left join #OutTempGetWorkcenter TB on TA.PalletSN=TB.PalletSN
		order by TA.IsSelect,TA.PalletSN

		drop table #OQCOrderTVItem
		drop table #ShipPallet
		drop table #OutTempNotWorkcenter
		drop table #OutTempGetWorkcenter
		drop table #OutTemp
		return 0
	end







	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		SELECT  
			OQCOrderTVItemId,
			OQCOrderTVId,
			IsSelect,
            PalletSN as PalletId,
			PalletSN
		FROM   OQCOrderTVItem
		where  OQCOrderTVItemId=@I_PKId and OQCOrderTVItem.IsSelect=1
		return 0
	end

	--向前台返回所有的数据时执行
	SELECT  
		OQCOrderTVItemId,
		OQCOrderTVId,
		IsSelect,
        PalletSN as PalletId,
		PalletSN
	FROM   OQCOrderTVItem
	return 0

END
