
-- =============================================
-- Author:		<hualei01>
-- Create date: <12  4 2020  2:55PM>
-- Description:	为MConversion创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MConversionMainView]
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
                MConversion.ConversionName,
                LTRIM(RTRIM(MConversion.ConversionStates))+' '+TA.BillStatesDes AS ConversionStates,
                MConversion.ConversionDes,
                MConversion.OrgMaterialIssuanceId,
				OrgMaterialIssuance.MaterialIssuanceNO AS OrgMaterialIssuanceNO ,
                MConversion.MaterialIssuanceId,
				MaterialIssuance.MaterialIssuanceNO ,
				LTRIM(RTRIM(MaterialIssuance.MaterialIssuanceState))+' '+TC.BillStatesDes AS MaterialIssuanceState,
				dbo.ProductAllot.ProductAllotName ,
				LTRIM(RTRIM(dbo.ProductAllot.ProductAllotStatus))+' '+TD.BillStatesDes AS ProductAllotStatus,
                MConversion.ProductBackId,
				ProductBack.ProductBackName ,
				LTRIM(RTRIM(ProductBack.ProductBackStatus))+' '+TE.BillStatesDes AS ProductBackStatus ,
                MConversion.FromWorkcenterId,
				FromWorkcenter.WorkcenterName AS FromWorkcenterName ,
                MConversion.ToWorkcenterId,
				ToWorkcenter.WorkcenterName AS ToWorkcenterName ,
                MConversion.FactoryId,
				Factory.FactoryName ,
                MConversion.Operator,
                MConversion.CreateUserId
			FROM        MConversion
			LEFT JOIN dbo.MaterialIssuance ON MaterialIssuance.MaterialIssuanceID = MConversion.MaterialIssuanceId
			LEFT JOIN dbo.ProductAllot ON MaterialIssuance.ProductAllotId = ProductAllot.ProductAllotId
			LEFT JOIN dbo.ProductBack ON dbo.ProductBack.ProductBackId = MConversion.ProductBackId
			LEFT JOIN dbo.Workcenter AS FromWorkcenter ON FromWorkcenter.WorkcenterId = MConversion.FromWorkcenterId
			LEFT JOIN dbo.Workcenter AS ToWorkcenter ON ToWorkcenter.WorkcenterId = MConversion.ToWorkcenterId
			LEFT JOIN dbo.Factory ON Factory.FactoryId = MConversion.FactoryId
			LEFT JOIN dbo.MaterialIssuance AS OrgMaterialIssuance ON OrgMaterialIssuance.MaterialIssuanceID = MConversion.OrgMaterialIssuanceId
			LEFT JOIN(
				SELECT
					BillStates.BillStates ,
					BillStates.BillStatesDescription AS BillStatesDes
				FROM dbo.Bill
				LEFT JOIN dbo.BillStates ON BillStates.BillId = Bill.BillId
				WHERE dbo.Bill.BillName = 'MatConversion'
			) AS TA ON TA.BillStates = MConversion.ConversionStates
			LEFT JOIN(
				SELECT
					BillStates.BillStates ,
					BillStates.BillStatesDescription AS BillStatesDes
				FROM dbo.Bill
				LEFT JOIN dbo.BillStates ON BillStates.BillId = Bill.BillId
				WHERE dbo.Bill.BillName = 'MaterialIssuance'
			) AS TC ON TC.BillStates = MaterialIssuance.MaterialIssuanceState
			LEFT JOIN(
				SELECT
					BillStates.BillStates ,
					BillStates.BillStatesDescription AS BillStatesDes
				FROM dbo.Bill
				LEFT JOIN dbo.BillStates ON BillStates.BillId = Bill.BillId
				WHERE dbo.Bill.BillName = 'ProductAllot'
			) AS TD ON TD.BillStates = ProductAllot.ProductAllotStatus
			LEFT JOIN(
				SELECT
					BillStates.BillStates ,
					BillStates.BillStatesDescription AS BillStatesDes
				FROM dbo.Bill
				LEFT JOIN dbo.BillStates ON BillStates.BillId = Bill.BillId
				WHERE dbo.Bill.BillName = 'ProductBack'
			) AS TE ON TE.BillStates = ProductBack.ProductBackStatus
			where MConversionId=@I_PKId
			return 0

END



