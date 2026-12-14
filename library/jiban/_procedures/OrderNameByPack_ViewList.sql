
-- =============================================
-- Author:		<OBit Team benson>
-- Create date: <2016.06.30>
-- Description:	<获取订单列表>
-- Rev:1.00
-- =============================================
CREATE PROCEDURE [dbo].[OrderNameByPack_ViewList]
    @QueryParameter NVARCHAR(100) = ''
AS
    BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

        SELECT DISTINCT
                OrderFieldSetting.OrderFieldSettingId, OrderFieldSetting.OrderName,
                [dbo].[RemoveZero](MO.MOName) AS MOName, [dbo].[RemoveZero](ProductRoot.ProductName) AS ProductName,
                ISNULL(OrderFieldSetting.BoxLotQty, 0) AS BoxLotQty, Label.LabelName, Label.LabelFile,
                ISNULL(OrderFieldSetting.IsBoxWeight, 'N') AS IsBoxWeight,Label.ModelSettingId,
                OrderFieldSetting.BoxWeightMin AS MOBoxWeightMin, OrderFieldSetting.BoxWeightMax AS MOBoxWeightMax
        FROM    OrderFieldSetting(NOLOCK)
        LEFT JOIN MO(NOLOCK) ON MO.MOId = OrderFieldSetting.MOId
        LEFT JOIN Product(NOLOCK) ON Product.ProductId = OrderFieldSetting.ProductId
        LEFT JOIN ProductRoot(NOLOCK) ON ProductRoot.ProductRootId = Product.ProductRootId
        LEFT JOIN Label(NOLOCK) ON Label.LabelId = OrderFieldSetting.BoxSNLabelId
        WHERE   OrderFieldSetting.IsClose = 0
        ORDER BY OrderFieldSetting.OrderName DESC;

        RETURN 0;

    END;


