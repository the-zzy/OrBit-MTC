
-- =============================================
-- Author:		<benson>
-- Create date: <06 30 2016 10:21AM>
-- Description:	为BoxInfo创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[BoxInfoAVTreeView]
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
		  if exists(select 1 from BoxInfo where BoxInfo.OrderName=@OrderName and ISNULL (BoxInfo.LotSN,'')='' and BoxInfo.IsCancel=0)
		  begin
		      	SELECT distinct
					BoxInfo.BoxSN,
					ShipBox.LotSN ,
					PrintCount,
					CASE (select ISNULL(COUNT(ShipBoxId),0) from ShipBox where BoxSN=BoxInfo.BoxSN and IsCancel=0) when 0 then '' else 'Y' end IsUsed,
					Workcenter.WorkcenterName
				FROM        BoxInfo
				left join Workcenter on Workcenter.WorkcenterId=BoxInfo.WorkcenterId
				   left join ShipBox on ShipBox.BoxSN=BoxInfo.BoxSN
					 where BoxInfo.OrderName=@OrderName and BoxInfo.IsCancel=0
				order by BoxInfo.BoxSN,LotSN
				return 0

		  end
		  else
		  begin
		       	SELECT distinct
					BoxInfo.BoxSN,
					BoxInfo.LotSN ,
					PrintCount,
					CASE (select ISNULL(COUNT(ShipBoxId),0) from ShipBox where BoxSN=BoxInfo.BoxSN and IsCancel=0) when 0 then '' else 'Y' end IsUsed,
					Workcenter.WorkcenterName
				FROM        BoxInfo
				left join Workcenter on Workcenter.WorkcenterId=BoxInfo.WorkcenterId
					 where BoxInfo.OrderName=@OrderName and BoxInfo.IsCancel=0
				order by BoxInfo.BoxSN,LotSN
				return 0

		  end

	end

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
         if exists(select 1 from BoxInfo where BoxInfo.OrderName=@OrderName and ISNULL (BoxInfo.LotSN,'')='' and BoxInfo.IsCancel=0)
		  begin
		      	SELECT distinct
					BoxInfo.BoxSN,
					ShipBox.LotSN ,
					PrintCount,
					CASE (select ISNULL(COUNT(ShipBoxId),0) from ShipBox where BoxSN=BoxInfo.BoxSN and IsCancel=0) when 0 then '' else 'Y' end IsUsed,
					Workcenter.WorkcenterName
				FROM        BoxInfo
				left join Workcenter on Workcenter.WorkcenterId=BoxInfo.WorkcenterId
				   left join ShipBox on ShipBox.BoxSN=BoxInfo.BoxSN
					 where BoxInfo.BoxInfoId=@I_PKId  and BoxInfo.IsCancel=0
				order by BoxInfo.BoxSN
				return 0

		  end
		  else
		  begin
		       	SELECT distinct
					BoxInfo.BoxSN,
					BoxInfo.LotSN ,
					PrintCount,
					CASE (select ISNULL(COUNT(ShipBoxId),0) from ShipBox where BoxSN=BoxInfo.BoxSN and IsCancel=0) when 0 then '' else 'Y' end IsUsed,
					Workcenter.WorkcenterName
				FROM        BoxInfo
				left join Workcenter on Workcenter.WorkcenterId=BoxInfo.WorkcenterId
					 where BoxInfo.BoxInfoId=@I_PKId  and BoxInfo.IsCancel=0
				order by BoxInfo.BoxSN
				return 0

		  end

	end
			
	--向前台返回所有的数据时执行
	     if exists(select 1 from BoxInfo where BoxInfo.OrderName=@OrderName and ISNULL (BoxInfo.LotSN,'')='' and BoxInfo.IsCancel=0)
         begin
		      	SELECT distinct
					BoxInfo.BoxSN,
					ShipBox.LotSN ,
					PrintCount,
					CASE (select ISNULL(COUNT(ShipBoxId),0) from ShipBox where BoxSN=BoxInfo.BoxSN and IsCancel=0) when 0 then '' else 'Y' end IsUsed,
					Workcenter.WorkcenterName
				FROM        BoxInfo
				left join Workcenter on Workcenter.WorkcenterId=BoxInfo.WorkcenterId
				   left join ShipBox on ShipBox.BoxSN=BoxInfo.BoxSN
					 where BoxInfo.BoxInfoId=@I_PKId  and BoxInfo.IsCancel=0
				order by BoxInfo.BoxSN
				return 0

		  end
		  else
		  begin
		       	SELECT distinct
					BoxInfo.BoxSN,
					BoxInfo.LotSN ,
					PrintCount,
					CASE (select ISNULL(COUNT(ShipBoxId),0) from ShipBox where BoxSN=BoxInfo.BoxSN and IsCancel=0) when 0 then '' else 'Y' end IsUsed,
					Workcenter.WorkcenterName
				FROM       BoxInfo
				left join Workcenter on Workcenter.WorkcenterId=BoxInfo.WorkcenterId
	                where BoxInfo.IsCancel=0 
	      end


	return 0
END