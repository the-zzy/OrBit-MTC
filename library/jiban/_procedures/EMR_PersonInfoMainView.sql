
-- =============================================
-- Author:		<ldm>
-- Create date: <11  7 2017  4:21PM>
-- Description:	为EMR_PersonInfo创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[EMR_PersonInfoMainView]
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
                EMR_PersonInfo.CreateUserId,
                EMR_PersonInfo.PersonInfoId,
				PersonInfo.PersonNumber,
                EMR_PersonInfo.ModifyDate
			FROM        EMR_PersonInfo
			inner join PersonInfo on PersonInfo.PersonInfoId=EMR_PersonInfo.PersonInfoId
			where EMR_PersonInfoId=@I_PKId
			return 0

END