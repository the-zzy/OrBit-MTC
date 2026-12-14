
-- =============================================
-- Author:		<zx>
-- Create date: <2018/06/21>
-- Description:	为MO_SpecificationGroup创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[MO_SpecificationGroupMainView]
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
			MO_SpecificationGroup.MO_SpecificationGroupId,
			MO_SpecificationGroup.SpecificationId,
			SpecificationRoot.SpecificationName,
			MO_SpecificationGroup.SpecificationGroupId,
			SpecificationGroup.SpecificationGroupName,
			MO_SpecificationGroup.ModifyDate
			FROM MO_SpecificationGroup
			inner join Specification on Specification.SpecificationId=MO_SpecificationGroup.SpecificationId
			inner join SpecificationRoot on SpecificationRoot.SpecificationRootId=Specification.SpecificationRootId
			inner join SpecificationGroup on SpecificationGroup.SpecificationGroupId=MO_SpecificationGroup.SpecificationGroupId
			where MO_SpecificationGroupId=@I_PKId


			return 0

END