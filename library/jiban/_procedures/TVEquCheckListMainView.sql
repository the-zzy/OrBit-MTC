
-- =============================================
-- Author:		<1001714>
-- Create date: <07  8 2019  8:31AM>
-- Description:	为TVEquCheckList创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[TVEquCheckListMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  DisplayItem, [Z301], [Z302], [Z303], [Z304], [Z305], [Z306], [Z307], [Z308], [Z401], [Z402], [Z403], [Z404],
            [Z405], [Z406], [Z407], [Z408], [Z501], [Z502], [Z503], [Z504], [Z505], [Z506], [Z507], [Z508]
    FROM    TVEquCheckList
    WHERE   TVEquCheckListId = @I_PKId;
    RETURN 0;

END;
