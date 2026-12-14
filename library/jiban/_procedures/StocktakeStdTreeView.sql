-- =============================================
-- Author:		<neil>
-- Create date: <03 27 2012  2:13PM>
-- Description:	为Stocktake创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[StocktakeStdTreeView]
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
			Stocktake.StocktakeId ,
			Stocktake.StocktakeDescription ,
			b.BillStates + ' ' + b.BillStatesDescription as StocktakeStatus ,
			factory.FactoryName +factory.FactoryDescription                         AS FactoryName,
			Workcenter.WorkcenterName as WareHouseName,
			Stocktake.ApproveUser,
			Stocktake.ApproveDate,
			Stocktake.CreateUser,
			Stocktake.CreateDate,
			Stocktake.ModifyUser,
			Stocktake.ModifyDate
		FROM
			Stocktake
		inner JOIN factory on factory.FactoryId=Stocktake.factoryid
		left join Workcenter on Workcenter.WorkcenterId = Stocktake.WorkcenterId
		left join (select BillStates.BillStatesId,BillStates.BillStates, BillStates.BillStatesDescription
					from Bill 
					inner join BillStates  on Bill.BillId = BillStates.BillId 
					where Bill.BillId = 'BILL00000009') as b 
		on Stocktake.StocktakeStatus = b.BillStates
		where StocktakeId=@I_PKId -- AND IsSAPPlan=0 
		AND  Stocktake.stocktakestatus <> '40'

		return 0
	end

	SELECT
		Stocktake.StocktakeId ,
		Stocktake.StocktakeDescription ,
		b.BillStates + ' ' + b.BillStatesDescription as StocktakeStatus ,
		factory.FactoryName +factory.FactoryDescription                         AS FactoryName,
		Workcenter.WorkcenterName,
		Stocktake.ApproveUser,
		Stocktake.ApproveDate,
		Stocktake.CreateUser,
		Stocktake.CreateDate,
		Stocktake.ModifyUser,
		Stocktake.ModifyDate
	FROM
	Stocktake
		inner JOIN factory on factory.FactoryId=Stocktake.factoryid
		left join Workcenter on Workcenter.WorkcenterId = Stocktake.WorkcenterId
	left join (select BillStates.BillStatesId,BillStates.BillStates, BillStates.BillStatesDescription
				from Bill 
				inner join BillStates  on Bill.BillId = BillStates.BillId 
				where Bill.BillId = 'BILL00000009') as b 
	on Stocktake.StocktakeStatus = b.BillStates
	--WHERE  IsSAPPlan=0 and Stocktake.stocktakestatus <> '40'
	order by Stocktake.CreateDate
	return 0

END



