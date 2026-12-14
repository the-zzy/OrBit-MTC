
-- =============================================
-- Author:		<hb0005>
-- Create date: <08 25 2020 11:07AM>
-- Description:	为OrDroidPluginSpecification创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrDroidPluginSpecificationMainView]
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
				OrDroidPluginSpecification.OrDroidPluginSpecificationId, 
                OrDroidPluginSpecification.OrDroidPluginId,
                OrDroidPluginSpecification.SpecificationId,
				SpecificationRoot.SpecificationName,
                OrDroidPluginSpecification.ModifyDate
			FROM        OrDroidPluginSpecification
			inner join dbo.Specification on Specification.SpecificationId=OrDroidPluginSpecification.SpecificationId
			inner join dbo.SpecificationRoot on SpecificationRoot.SpecificationRootId = Specification.SpecificationRootId
			where OrDroidPluginSpecificationId=@I_PKId
			return 0

END