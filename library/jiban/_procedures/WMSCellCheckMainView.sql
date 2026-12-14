
-- =============================================
-- Author:		<yf1002>
-- Create date: <11 22 2022  3:04PM>
-- Description:	为WMSCellCheck创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[WMSCellCheckMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;


    SELECT  Result, Lotsn, CheckName, Cellname
    FROM    WMSCellCheck
    WHERE   WMSCellCheckID = @I_PKId;
    RETURN 0;

END;
