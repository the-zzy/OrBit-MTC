-- =============================================
-- Author:		<terry>
-- Create date: <02 28 2012  2:02PM>
-- Description:	为Cell创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[CellMainView]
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
		Cell.CellName, 
		Cell.CellDescription,
		Cell.IsActivity,
		Cell.IsSingleProduct,
		LightControl.LightControlId ,
		LightControl.LightControlBarCode,
		LightControl.IPAddress ,
		LightControl.[Port],
		Cell.LightControlItemId,
		LightControlItem.ItemNumber,
		cell.WHPerson,CellType, CASE IsSpiltBox WHEN '0' THEN '整数'   WHEN '1' THEN '尾数' end  IsSpiltBox
	FROM  Cell 
	--left JOIN Workcenter ON Cell.WorkcenterId = Workcenter.WorkcenterId
	--left join Division ON Cell.DivisionId=Division.DivisionId
	left join LightControlItem on LightControlItem.LightControlItemId = Cell.LightControlItemId
	left join LightControl on  LightControl.LightControlID = LightControlItem.LightControlId
	where CellId=@I_PKId
	
	return 0

END






--EXEC Cell_CreateAGVCell_DoMethod

--SELECT LEFT(CellName,LEN(CellName)- 4) FROM dbo.Cell WHERE IsAGVCell = 1



 DECLARE @p1 nvarchar(max)
set @p1=N'ServerMessage:AGV 区域定义完成'
exec Cell_CreateAGVCell_DoMethod @I_ReturnMessage=@p1 output,@I_LanguageId=N'2',@I_Sender=N'CellAreaDefine',@I_OrBitUserId=N'SUR10000018D',@I_OrBitUserName=N'yf1002',@I_ResourceId=N'RES10000012H',@I_ResourceName=N'A4009282N',@I_PlugInCommand=N'CELL',@I_PKId=N'CEL10000M1PL',@I_ParentPKId=N'',@I_Parameter=N'CEL10000M1PL;',@IsSpiltBox=N'尾数',@CellArea=N'SMT'
select @p1
EXEC dbo.CellMainView @I_PKId = '' -- char(12)


