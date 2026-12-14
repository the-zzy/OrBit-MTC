
-- =============================================
-- Author:		<1001942>
-- Create date: <05  5 2020  4:47PM>
-- Description:	为TVBonusPositionItem创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[TVBonusPositionItemMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  TVBonusPositionItemId, a.TVBonusPositionId,a.TVBonusLevelId ,  BonusLevel, PositionBonus, ChgProductBonus, ChgModelBonus,
            RefTVBonusPositionId, b.PositionName AS RefPersonName,b.DeptName ,  PlusParameter, DivParameter
    FROM    TVBonusPositionItem a
    LEFT JOIN dbo.TVBonusPosition b ON b.TVBonusPositionId = a.RefTVBonusPositionId
    WHERE   TVBonusPositionItemId = @I_PKId;
    RETURN 0;

END;









