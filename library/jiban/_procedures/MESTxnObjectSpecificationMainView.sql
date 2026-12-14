
-- =============================================
-- Author:		<benson>
-- Create date: <04  1 2016  5:08PM>
-- Description:	为MESTxnObjectSpecification创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MESTxnObjectSpecificationMainView]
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
		MESTxnObjectSpecification.MESTxnObjectSpecificationId,
		MESTxnObjectSpecification.MESTxnObjectId,
		MESTxnObjectSpecification.SpecificationId,
		SpecificationRoot.SpecificationName,
		MESTxnObjectSpecification.ModifyDate
	FROM        MESTxnObjectSpecification
	inner join Specification on Specification.SpecificationId=MESTxnObjectSpecification.SpecificationId
	inner join SpecificationRoot on SpecificationRoot.SpecificationRootId=Specification.SpecificationRootId
	where MESTxnObjectSpecificationId=@I_PKId
	
	return 0

END