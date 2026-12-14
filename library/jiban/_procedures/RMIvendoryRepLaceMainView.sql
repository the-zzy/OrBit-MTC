
-- =============================================
-- Author:		<yf1002>
-- Create date: <04 29 2019 10:26AM>
-- Description:	为RMIvendoryRepLace创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[RMIvendoryRepLaceMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    SELECT  d.BoxSN, d.LotSN, b.prdname AS ProductName, c.prdname AS ReplaceProductName, a.Lgort, a.Tlgort, a.CreateDate
    FROM    dbo.RMIvendoryRepLace a
    LEFT JOIN dbo.Product b ON b.ProductId = a.FromProductid
    LEFT JOIN dbo.Product c ON c.ProductId = a.ToProductid
    LEFT JOIN dbo.WW_RMInventory d ON d.WWId = a.WWId
    WHERE   RMIvendoryRepLaceid = @I_PKId;

    RETURN 0;

END;


