
-- =============================================
-- Author:		<hualei01>
-- Create date: <07 13 2020 10:39AM>
-- Description:	为ProductMove创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductMoveMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN

	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT     
                ProductMoveNumber,
				ProductMove.BillsType,
				ProductMoveDescription,
				ChangeDivisionId,
				CD.DivisionName as ChangeDivisionName,
                SourceMOId,
				SM.MOName as SourceMOName,
                SourceWorkcenterId,
				SW.WorkcenterName as SourceWorkcenterName,
				TM.MOName as TargetMOName,
                TargetMOId,
                TargetWorkcenterId,
				TW.WorkcenterName as TargetWorkcenterName		
			FROM        ProductMove (nolock) 
			inner join (Select
						BillTypeName as BillsType
					from Bill
					inner join BillType on BillType.BillId = Bill.BillId
					where  BillName = 'ProductMove') AS BillType on BillType.BillsType = ProductMove.BillsType
			inner join Division CD  (nolock) on ProductMove.ChangeDivisionId= CD.DivisionId 
			inner join MO SM  (nolock) on ProductMove.SourceMOId=SM.MOId and ProductMove.FactoryId=SM.FactoryId
			inner join MO TM  (nolock) on ProductMove.TargetMOId=TM.MOId and ProductMove.FactoryId=TM.FactoryId
			inner join Workcenter SW (nolock) on ProductMove.SourceWorkcenterId =sw.WorkcenterId
			inner join Workcenter TW (nolock) on ProductMove.TargetWorkcenterId=tw.WorkcenterId
			where ProductMoveId=@I_PKId
			return 0

END

