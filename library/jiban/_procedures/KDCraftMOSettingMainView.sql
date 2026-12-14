
-- =============================================
-- Author:		<1001942>
-- Create date: <08 15 2023 11:15AM>
-- Description:	为KDCraftMOIngredients创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[KDCraftMOSettingMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  a.SOName, b.MOName, c.prdname AS ProductName, a.MOQtyRequired,     		
   			d.UserName AS GCCheckUser, g.PersonName AS GCCheckPersonName, a.GCCheckDate, a.GCCheckRemark, e.UserName AS PMCCheckUser,
            h.PersonName AS PMCCheckPersonName, a.PMCCheckDate, a.PMCCheckRemark, a.UpLoadDate, a.NoScreenSparePartQty,
            a.ShipmentType + ' ' + f.UserCodeDescription AS ShipmentType, a.UpLoadDesc, a.MONameStr,
            a.TradeMark, a.Area, a.Model
    FROM    dbo.KDCraftMOSetting a
    LEFT JOIN dbo.MO b ON b.MOId = a.MOId
    LEFT JOIN dbo.Product c ON c.ProductId = a.ProductId
    LEFT JOIN dbo.SysUser d ON d.UserId = a.GCCheckUserId
    LEFT JOIN dbo.SysUser e ON e.UserId = a.PMCCheckUserId
    LEFT JOIN dbo.UserCode f ON f.UserCodeName = a.ShipmentType AND f.ParentUserCodeId = 'URC1000002R6'
    LEFT JOIN dbo.PersonInfo g ON g.PersonNumber = a.GCCheckOperator
    LEFT JOIN dbo.PersonInfo h ON h.PersonNumber = a.PMCCheckOperator
    WHERE   a.KDCraftMOSettingId = @I_PKId;

    RETURN 0;

END;





