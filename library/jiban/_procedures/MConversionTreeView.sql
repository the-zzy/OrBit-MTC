
-- =============================================
-- Author:		<hualei01>
-- Create date: <12  4 2020  2:55PM>
-- Description:	为MConversion创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MConversionTreeView]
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

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
			SELECT   
				MConversion.MConversionId ,  
                MConversion.ConversionName,
                LTRIM(RTRIM(MConversion.ConversionStates))+' '+TA.BillStatesDes AS ConversionStates,
				CASE ISNULL(dbo.MConversion.ConverType,'') WHEN '1' THEN '料车' WHEN '2' THEN '非料车' ELSE '' END AS ConverType,
				OrgMaterialIssuance.MaterialIssuanceNO AS OrgMaterialIssuanceNO ,
				MaterialIssuance.MaterialIssuanceNO ,
				LTRIM(RTRIM(MaterialIssuance.MaterialIssuanceState))+' '+TC.BillStatesDes AS MaterialIssuanceState,
				dbo.ProductAllot.ProductAllotName ,
				LTRIM(RTRIM(dbo.ProductAllot.ProductAllotStatus))+' '+TD.BillStatesDes AS ProductAllotStatus,
				ProductBack.ProductBackName ,
				LTRIM(RTRIM(ProductBack.ProductBackStatus))+' '+TE.BillStatesDes AS ProductBackStatus ,
				FromWorkcenter.WorkcenterName AS FromWorkcenterName ,
				ToWorkcenter.WorkcenterName AS ToWorkcenterName ,
				Factory.FactoryName ,
                MConversion.Operator,
                CONVERT(NVARCHAR(50),MConversion.CreateDate,120) AS CreateDate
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
	end
		
			
	--向前台返回所有的数据时执行
	SELECT   
		MConversion.MConversionId ,  
        MConversion.ConversionName,
        LTRIM(RTRIM(MConversion.ConversionStates))+' '+TA.BillStatesDes AS ConversionStates,
		CASE ISNULL(dbo.MConversion.ConverType,'') WHEN '1' THEN '料车' WHEN '2' THEN '非料车' ELSE '' END AS ConverType,
		OrgMaterialIssuance.MaterialIssuanceNO AS OrgMaterialIssuanceNO ,
		MaterialIssuance.MaterialIssuanceNO ,
		LTRIM(RTRIM(MaterialIssuance.MaterialIssuanceState))+' '+TC.BillStatesDes AS MaterialIssuanceState,
		dbo.ProductAllot.ProductAllotName ,
		LTRIM(RTRIM(dbo.ProductAllot.ProductAllotStatus))+' '+TD.BillStatesDes AS ProductAllotStatus,
		ProductBack.ProductBackName ,
		LTRIM(RTRIM(ProductBack.ProductBackStatus))+' '+TE.BillStatesDes AS ProductBackStatus ,
		FromWorkcenter.WorkcenterName AS FromWorkcenterName ,
		ToWorkcenter.WorkcenterName AS ToWorkcenterName ,
		Factory.FactoryName ,
        MConversion.Operator,
        CONVERT(NVARCHAR(50),MConversion.CreateDate,120) AS CreateDate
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
	return 0
END

