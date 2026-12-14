
-- =============================================
-- Author:		<1001942>
-- Create date: <07 24 2020 10:41AM>
-- Description:	为BarCodeConfiguration创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[BarCodeConfigurationMainView] 
@I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  BarCodeConfigurationId, OrderName, BarCodeSNHead, BarCodeSNTrail, LenBarCodeSN, BarCodeSNMin, BarCodeSNMax, BarCodeSNCounter, a.TotalLen, a.IsCancel, a.CreateDate,
            b.UserName AS CreateUserId, ModifyDate, c.UserName AS ModifyUserId
    FROM    BarCodeConfiguration a
	LEFT JOIN dbo.SysUser b ON b.UserId = a.CreateUserId
	LEFT JOIN dbo.SysUser c ON c.UserId = a.ModifyUserId
    WHERE   BarCodeConfigurationId = @I_PKId;
    RETURN 0;

END;










