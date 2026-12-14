
-- =============================================
-- Author:		<yf1002>
-- Create date: <11  4 2022  9:24AM>
-- Description:	为AGVCAR创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[AGVCARMainView]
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
                carNo,
                CASE AGVStatus WHEN 0 THEN '闲' when 1 THEN '忙' END AS AGVStatus,
                Siteid,
                CASE AGVType WHEN 'U' THEN '上储' when 'D' THEN '下储' END AGVType
			FROM        AGVCAR
			where AGVCARId=@I_PKId
			return 0

END

