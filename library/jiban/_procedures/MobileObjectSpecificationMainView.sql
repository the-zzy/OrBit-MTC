
-- =============================================
-- Author:		<benson>
-- Create date: <04  1 2016  5:16PM>
-- Description:	为MobileObjectSpecification创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MobileObjectSpecificationMainView]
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
		MobileObjectSpecification.MobileObjectSpecificationId,
		MobileObjectSpecification.MobileObjectId,
		MobileObjectSpecification.SpecificationId,
		SpecificationRoot.SpecificationName,
		MobileObjectSpecification.ModifyDate
	FROM        MobileObjectSpecification
	inner join Specification on Specification.SpecificationId=MobileObjectSpecification.SpecificationId
	inner join SpecificationRoot on SpecificationRoot.SpecificationRootId=Specification.SpecificationRootId
	where MobileObjectSpecificationId=@I_PKId
	
	return 0

END