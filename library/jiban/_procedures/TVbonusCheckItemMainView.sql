
-- =============================================
-- Author:		<1001942>
-- Create date: <05 15 2020  1:36PM>
-- Description:	为TVbonusCheckItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[TVbonusCheckItemMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  TVBonusCheckId, d.PositionName,b.PersonName, b.PersonNumber, AvgLineRate, MonthTotalBonus, CheckBonus, a.BonusDescription
    FROM    TVbonusCheckItem a
    LEFT JOIN dbo.PersonInfo b ON b.PersonInfoId = a.PersonInfoId
	LEFT JOIN dbo.TVBonusPositionPerson c ON c.PersonInfoId = a.PersonInfoId
	LEFT JOIN dbo.TVBonusPosition d ON d.TVBonusPositionId = c.TVBonusPositionId
    WHERE   TVbonusCheckItemId = @I_PKId;
    RETURN 0;

END;


