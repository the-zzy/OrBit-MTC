
-- =============================================
-- Author:		<1001944>
-- Create date: <03 30 2020  2:34PM>
-- Description:	为ProductRoot创建主视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[ProductRootMainView_Root] @I_PKId CHAR(12) = ''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

    SELECT  ProductName, DefaultProductId, ProductFamilyId, ERPDate, Tagid_Name, HTCPONE, EMCC, DeviceID_Name, HTCPTWO,
            ItemName, ProductType, ProductSize, MachineNumber, PackingWay, BoxLength, BoxWidth, BoxHeight, BoxQty,
            ProductWeight, PalletRule, PalletALLRule, Remark
    FROM    ProductRoot
    WHERE   ProductRootId = @I_PKId;
    RETURN 0;

END;


