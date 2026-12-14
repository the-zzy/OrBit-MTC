
-- =============================================
-- Author:		<1001714>
-- Create date: <03 24 2021  3:41PM>
-- Description:	为RecyclePallet创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[RecyclePalletMainView] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  PalletSN, PalletSize, ProductSize, IsCancel, UseCount, CASE WHEN UseStatus = 1 THEN '空闲中（默认）'
	                                                                    WHEN UseStatus=2 THEN '使用中' 
                                                                        WHEN UseStatus = 3 THEN '维修'
                                                                        WHEN UseStatus = 4 THEN '报废'
                                                                   END AS UseStatus, LastUseDate
    FROM    RecyclePallet
    WHERE   RecyclePalletId = @I_PKId;
    RETURN 0;

END;



