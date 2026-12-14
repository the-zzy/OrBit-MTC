
-- =============================================
-- Author:		<benson>
-- Create date: <03 17 2015  1:44PM>
-- Description:	为PersonInfo创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[PersonInfoMainView]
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
		PersonInfo.PersonInfoId,
        PersonInfo.PersonNumber,
        PersonInfo.PersonName,
		PersonInfo.IsActivity,
		PersonInfo.PersonDescription,
        PersonInfo.PersonSex,
		PersonInfo.Position,
        PersonInfo.Phone,
        PersonInfo.MailAddress,
        PersonInfo.DivisionId,
		Division.DivisionName,
        PersonInfo.WorkcenterId,
		Workcenter.WorkcenterName,
        PersonInfo.ModifyDate,
        PersonInfo.CreateDate,
		PersonInfo.Building,
		PersonInfo.Flooer,
		PersonInfo.Zone,PersonInfo.ToolTypeid ,
		dbo.PersonInfo.FactoryId ,
		dbo.Factory.FactoryName+' '+dbo.Factory.FactoryDescription AS FactoryName ,
		dbo.PersonInfo.IsFIFOControl
	FROM        PersonInfo
	left join Division on Division.DivisionId=PersonInfo.DivisionId
	left join Workcenter on Workcenter.WorkcenterId=PersonInfo.WorkcenterId
	LEFT JOIN dbo.Factory ON dbo.Factory.FactoryId = dbo.PersonInfo.FactoryId
	where PersonInfoId=@I_PKId
	return 0

END
