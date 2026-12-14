
-- =============================================
-- Author:		<andraw>
-- Create date: <09  4 2016 12:39PM>
-- Description:	为 OQCOrderTVItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OQCOrderTVItemTreeView]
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
	--if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	--begin
			
	--	SELECT  
	--		OQCOrderTVItem.OQCOrderTVItemId,
	--		OQCOrderTVItem.OQCOrderTVId,
	--		--OQCOrderTVItem.IsSelect,
	--		SysUser.WorkcenterId,
	--		Workcenter.WorkcenterName,
 --           OQCOrderTVItem.PalletSN,
	--		COUNT(ShipPallet.BoxSN) as BoxQty,
	--		CASE IsSelect when '1' then '已送检' else '' end as CheckStatus,
	--		CONVERT(varchar(16),max(ShipPallet.CreateDate),120) as PalletOffLineDate
	--	FROM        OQCOrderTVItem
	--	inner join ShipPallet on OQCOrderTVItem.PalletSN=ShipPallet.PalletSN
	--	left join SysUser on SysUser.UserId=ShipPallet.UserId
	--	left join Workcenter on Workcenter.WorkcenterId=SysUser.WorkcenterId
	--	where  OQCOrderTVId=@I_ParentPKId and OQCOrderTVItem.IsSelect=1-- and OQCOrderTVItem.IsCancel=0
	--	group by  OQCOrderTVItem.OQCOrderTVItemId,OQCOrderTVItem.OQCOrderTVId, OQCOrderTVItem.IsSelect,OQCOrderTVItem.PalletSN,
	--			SysUser.WorkcenterId,Workcenter.WorkcenterName
	--	order by OQCOrderTVItem.PalletSN
	--	return 0
	--end
	--******************end原来代码end****************************



	--modify:gc3033  
	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		create table #OutTemp(
			OQCOrderTVItemId char(12),
			WorkcenterName nvarchar(50),
			PalletSN nvarchar(100),
			BoxQty int,
			CheckStatus nvarchar(20),
			PalletOffLineDate datetime
		)
		create table #OutTempNoWork(
			PalletSN nvarchar(100)
		)
		create table #OutTempGetWork(
			PalletSN nvarchar(100),
			WorkcenterName nvarchar(50)
		)


		insert into #OutTemp(
			OQCOrderTVItemId,
			WorkcenterName,
			PalletSN,
			BoxQty,
			CheckStatus,
			PalletOffLineDate
			)
		SELECT  
			OQCOrderTVItem.OQCOrderTVItemId,
			Workcenter.WorkcenterName,
            OQCOrderTVItem.PalletSN,
			COUNT(ShipPallet.BoxSN) as BoxQty,
			CASE IsSelect when '1' then '已送检' else '' end as CheckStatus,
			CONVERT(varchar(16),max(ShipPallet.CreateDate),120) as PalletOffLineDate
		FROM        OQCOrderTVItem
		inner join ShipPallet on OQCOrderTVItem.PalletSN=ShipPallet.PalletSN
		left join SysUser on SysUser.UserId=ShipPallet.UserId
		left join Workcenter on Workcenter.WorkcenterId=SysUser.WorkcenterId
		where  OQCOrderTVId=@I_ParentPKId and OQCOrderTVItem.IsSelect=1-- and OQCOrderTVItem.IsCancel=0
		group by  OQCOrderTVItem.OQCOrderTVItemId,OQCOrderTVItem.PalletSN,
		OQCOrderTVItem.IsSelect,Workcenter.WorkcenterName
		
		insert into #OutTempNoWork(PalletSN)
		select PalletSN 
		from #OutTemp where ISNULL(WorkcenterName,'')=''
		
		if exists(select 1 from #OutTempNoWork)
		begin
			create table #Box(
				PalletSN nvarchar(50),
				BoxSN nvarchar(50)
			)
			insert into #Box
			select a.PalletSN,b.BoxSN from #OutTempNoWork a
			inner join ShipPallet b on a.PalletSN=b.PalletSN and b.IsCancel=0

			insert into #OutTempGetWork(PalletSN,WorkcenterName)
			select distinct a.PalletSN,f.WorkcenterName
			from #Box a
			inner join ShipBox c on a.BoxSN=c.BoxSN and c.IsCancel=0
			inner join TVAssembleOffline e on c.LotId=e.LotId and e.IsCancel=0
			left join Workcenter f on e.WorkcenterId=f.WorkcenterId

			drop table #Box
			--insert into #OutTempGetWork(PalletSN,WorkcenterName)
			--select distinct a.PalletSN,f.WorkcenterName
			--from #OutTempNoWork a
			--inner join ShipPallet b on a.PalletSN=b.PalletSN and b.IsCancel=0
			--inner join ShipBox c on b.BoxSN=c.BoxSN and c.IsCancel=0
			--left join TVAssembleOffline e on c.LotId=e.LotId and e.IsCancel=0
			--left join Workcenter f on e.WorkcenterId=f.WorkcenterId

		end


		select 
			a.OQCOrderTVItemId,
			case isnull(a.WorkcenterName,'') when '' then b.WorkcenterName else a.WorkcenterName end WorkcenterName,
			a.PalletSN,
			a.BoxQty,
			a.CheckStatus,
			a.PalletOffLineDate
		from  #OutTemp a
		left join #OutTempGetWork b on a.PalletSN=b.PalletSN
		order by a.PalletSN

		drop table #OutTemp
		drop table #OutTempNoWork
		drop table #OutTempGetWork

		return 0
	end


	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		SELECT  
			OQCOrderTVItemId,
			-- OQAOrderTVId,
			IsSelect,
            PalletSN
		FROM         OQCOrderTVItem
		where  OQCOrderTVItemId=@I_PKId and OQCOrderTVItem.IsSelect=1
		return 0
	end
			
	--向前台返回所有的数据时执行
			
	SELECT  
		OQCOrderTVItemId,
		OQCOrderTVId,
		IsSelect,
        PalletSN
	FROM         OQCOrderTVItem

	return 0
END