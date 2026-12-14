
-- =============================================
-- Author:		<Andraw>
-- Create date: <03 28 2016 11:39AM>
-- Description:	为ToolLendRecord创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ToolLendRecordMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

	   select 
		        ToolLendRecord.ToolLendRecordId,
		        w.WorkcenterName,
				sy.PersonInfoId as ReceiveUserId  ,
                sy.PersonName as ReceiveUser  ,
                ToolLendRecord.ReceiveDate,
				s.PersonInfoId as LendUserId,
				s.PersonName as LendUser,
				syu.PersonInfoId as GiveBackUserId,
				syu.PersonName as GiveBackUser,				
				ToolLendRecord.GiveBackDate
			FROM        ToolLendRecord
			 left join PersonInfo s on ToolLendRecord.LendUserId=s.PersonInfoId 
			 left join PersonInfo sy on ToolLendRecord.ReceiveUserId=sy.PersonInfoId 
			 left join PersonInfo syu on ToolLendRecord.GiveBackUserId=syu.PersonInfoId 
			 left join Workcenter w on ToolLendRecord.ReceiveWorkcenterId=w.WorkcenterId
			where ToolLendRecordId=@I_PKId
			return 0

END