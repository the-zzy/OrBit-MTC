
-- =============================================
-- Author:		<neil>
-- Create date: <04  5 2012  1:57PM>
-- Description:	为ProductAllotItem创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductAllotItemTreeView]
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
	--DECLARE @ProductAllotid VARCHAR(12)=''
	DECLARE @Isdepits INT = 0
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	
	if @I_ParentPKId <> ''
	begin
		
	   IF @I_PlugInCommand IN('MTISA','MTIS')
	   BEGIN
	    
          SELECT @I_ParentPKId = IIF(IsDesitp = 1,ProductAllotId,LxPickinglistid),@Isdepits = IsDesitp 
		  FROM dbo.MaterialIssuance WHERE MaterialIssuanceID = @I_ParentPKId 
	   END

	   -----------------raoym 2023-10-19----------------
	   IF @I_PlugInCommand IN('PIWXX')
	   BEGIN
			SELECT @I_ParentPKId=ProductAllotId FROM dbo.ProductIssue WHERE ProductIssueId=@I_ParentPKId
			IF ISNULL(@I_ParentPKId,'') <> ''
			BEGIN
				SET @Isdepits = 1
			END
            
	   END
	   --------------------------------------------------

	   IF @Isdepits = 1
	   begin
		SELECT
            PAI.ProductAllotItemId ,FW.WorkcenterName AS FromWareHouseName ,TW.WorkcenterName AS ToWareHouseName  ,
            p.prdname AS Productname,P.ProductDescription ,PAI.ItemQty,PAI.AllotQty,PAI.IsCompete,
            PAI.Operator,PAI.IsOK,PAI.IsSelected,PAI.BillNumber,PAI.ProveNumber,
            PAI.ProveYear ,PAI.UpLoadDate
		FROM ProductAllotItem as PAI(nolock)
		Inner join Product     as P(nolock) on PAI.ProductId = P.ProductId
		left join Workcenter as FW on  PAI.FromWareHouseId = FW.WorkcenterId
		left join Workcenter as TW on PAI.ToWareHouseId = TW.WorkcenterId
		where
			PAI.ProductAllotId = @I_ParentPKId
		AND PAI.IsCancel = 0
		END
        ELSE
		SELECT '这是超发的订单，没有调拨数据,请到超发页签检查' AS Remark

  --       SELECT
  --          PAI.LXPickingListItemId  ,FW.WorkcenterName AS ToWareHouseName  ,
  --          p.prdname AS Productname,P.ProductDescription ,PAI.PickQty,PAI.SureQty,PAI.IsCompete,
  --          PAI.Operator,PAI.IsOK,1 AS IsSelected,PAI.BillNumber,PAI.ProveNumber,
  --          PAI.ProveYear ,PAI.UpLoadDate
		--FROM dbo.LXPickingListItem as PAI(nolock)
		--Inner join Product     as P(nolock) on PAI.ProductId = P.ProductId
		--left join Workcenter as FW on  PAI.PickWareHouseId = FW.WorkcenterId
		--where
		--	PAI.LXPickingListId = @I_ParentPKId

		return 0
	end
	
	if @I_PKId<>''
	begin

		SELECT
			PAI.ProductAllotItemId ,
			FW.WorkcenterName AS FromWareHouseName ,
			TW.WorkcenterName AS ToWareHouseName  ,
			PR.ProductName,
			P.ProductDescription ,
			PAI.ItemQty,
			PAI.AllotQty,
			PAI.IsCompete,
			PAI.Operator,
			PAI.IsOK,PAI.IsSelected,
			PAI.BillNumber,
			PAI.ProveNumber,
			PAI.ProveYear ,
			PAI.UpLoadDate
		FROM ProductAllotItem as PAI(nolock)
		Inner join Product     as P(nolock) on PAI.ProductId = P.ProductId
		Inner join ProductRoot as PR(nolock) on PR.ProductRootId = P.ProductRootId
		left join Workcenter as FW on  PAI.FromWareHouseId = FW.WorkcenterId
		left join Workcenter as TW on PAI.ToWareHouseId = TW.WorkcenterId
		where
			ProductAllotItemId = @I_PKId
		AND PAI.IsCancel = 0

		return 0

	end

		SELECT
			PAI.ProductAllotItemId ,
			PAI.ProductAllotId ,
			PAI.ProductId ,
			PR.ProductName ,
			P.ProductDescription ,
			PAI.ItemQty,
			PAI.AllotQty,PAI.IsSelected
		FROM ProductAllotItem as PAI(nolock)
		Inner join Product     as P(nolock) on PAI.ProductId = P.ProductId
		Inner join ProductRoot as PR(nolock) on P.ProductId = PR.DefaultProductId
		WHERE PAI.IsCancel = 0

	return 0
END


