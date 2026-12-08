SET NOCOUNT ON;

DECLARE @WorkNo nvarchar(50) = @InputWorkNo;
DECLARE @ProductCode nvarchar(50) = @InputProductCode;
DECLARE @Description nvarchar(max) = N'';
DECLARE @ReturnCode int;

BEGIN TRY
    BEGIN TRANSACTION;
    IF NOT EXISTS (
    SELECT 1
    FROM dbo.MO AS m WITH (HOLDLOCK)
    INNER JOIN dbo.Product AS p WITH (HOLDLOCK) ON p.ProductId = m.ProductId
    WHERE m.MOName = N'00' + RIGHT(@WorkNo, 10)
      AND p.prdname = @ProductCode
    )
        THROW 51000, N'Expected work order and product are unavailable in this database. Procedure was not called.', 1;

    EXEC @ReturnCode = dbo.BAL_TableToJson
        @WORK_NO = @WorkNo OUTPUT,
        @prdname = @ProductCode OUTPUT,
        @ProductDescription = @Description OUTPUT;
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT @ReturnCode AS return_code, @WorkNo AS work_order,
       @ProductCode AS product_code, @Description AS product_description;
