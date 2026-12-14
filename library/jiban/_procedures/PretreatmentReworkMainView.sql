
-- =============================================
-- Author:		<gc3033>
-- Create date: <03  2 2018  9:21AM>
-- Description:	为PretreatmentRework创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PretreatmentReworkMainView]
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
                PRName,
				OrderName,
                SOName,
                Convert(int,ReworkQty) as ReworkQty ,
                Operator,
				IsClose,
                case PReStates when '0' then '1.品质创建-->2.品质待确认'
				when '1' then '1.品质创建-->2.品质已确认-->2.工程待操作确认'
				when '2' then '1.品质创建-->2.品质已确认-->3.工程已确认--4.仓库待扫描'
				when '3' then '1.品质创建-->2.品质已确认-->3.工程已确认--4.仓库已扫描'
				end
				as PReStatesDescription,
                PZDescription,
                b.UserName,
				a.CreateDate
			FROM        PretreatmentRework a
			left join SysUser b on a.UserId=b.UserId
			where PretreatmentReworkId=@I_PKId
			return 0

END