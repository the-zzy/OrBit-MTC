
-- =============================================
-- Author:		<gc3033>
-- Create date: <03  7 2018  9:22AM>
-- Description:	为PretreatmentReworMO创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PretreatmentReworkMOMainView]
@I_PKId char(12) =''	,			--主键
@I_parentPKId char(12) =''
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT 
				PretreatmentReworkMOId,    
               -- PretreatmentReworkId,
                MOId,
                MOName
               -- MOQtyRequired,
               -- MOQtyDone,
              --  IsCancel
			FROM        PretreatmentReworkMO
			where PretreatmentReworkId=@I_parentPKId
			return 0

END