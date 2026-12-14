
-- =============================================
-- Author:		<HUALEI02>
-- Create date: <06  4 2020  3:26PM>
-- Description:	为MaterialIssuance创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MaterialIssuanceMainView]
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
		MaterialIssuance.MaterialIssuanceNO,
		MaterialIssuance.MaterialIssuanceDescribe ,
		MaterialIssuance.MaterialIssuanceType ,
		ToWorkcenterId ,isDesitp,CASE  IsDesitp WHEN 0 THEN '按需求出' 
		       WHEN 1 THEN '转寄存' WHEN 2 THEN '超发' END AS IssuedType,
		Workcenter.WorkcenterName as ToWorkcenterName
	FROM
		MaterialIssuance 
	LEFT join Division on Division.DivisionId = MaterialIssuance.DivisionId
	LEFT join Workcenter  on Workcenter.WorkcenterId = MaterialIssuance.ToWorkcenterId
	where MaterialIssuance.MaterialIssuanceId=@I_PKId
		return 0

END

