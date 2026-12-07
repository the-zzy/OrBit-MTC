ALTER PROCEDURE dbo.LabelDS_NECDisplayer22Bybtw_PalletPrint
    @Operator nvarchar(50) = '',
    @I_ResourceId char(12) = '',
    @OrderName nvarchar(50) = '',
    @BoxSN nvarchar(100) = '',
    @LotSN nvarchar(100) = '',
    @Weight nvarchar(50) = '',
    @BoxLotQty nvarchar(50) = '',
    @PalletSN nvarchar(50) = '',
    @I_ReturnMessage nvarchar(max) = '' OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        DECLARE @Boxes TABLE (Seq int PRIMARY KEY, BoxSN nvarchar(100) NOT NULL);
        DECLARE @Quantity int;

        INSERT @Boxes (Seq, BoxSN)
        SELECT TOP (73) ROW_NUMBER() OVER (ORDER BY BoxSN), BoxSN
        FROM dbo.ShipPallet
        WHERE PalletSN = @PalletSN
          AND IsCancel = 0
        ORDER BY BoxSN;

        SET @Quantity = @@ROWCOUNT;
        IF @Quantity = 0
            THROW 51000, N'ServerMessage:当前栈板没有有效箱号，无法打印22寸标签。', 1;
        IF @Quantity > 72
            THROW 51001, N'ServerMessage:当前栈板超过72个箱号，无法打印22寸标签。', 1;
        IF EXISTS (SELECT 1 FROM @Boxes WHERE BoxSN NOT LIKE N'%[^0 ]%')
            THROW 51002, N'ServerMessage:当前栈板存在空箱号或全零箱号，无法打印22寸标签。', 1;

        SELECT @PalletSN AS PalletSN, @Quantity AS ZTSL,
                 SN1, SN2, SN3, SN4, SN5, SN6, SN7, SN8,
                 SN9, SN10, SN11, SN12, SN13, SN14, SN15, SN16,
                 SN17, SN18, SN19, SN20, SN21, SN22, SN23, SN24,
                 SN25, SN26, SN27, SN28, SN29, SN30, SN31, SN32,
                 SN33, SN34, SN35, SN36, SN37, SN38, SN39, SN40,
                 SN41, SN42, SN43, SN44, SN45, SN46, SN47, SN48,
                 SN49, SN50, SN51, SN52, SN53, SN54, SN55, SN56,
                 SN57, SN58, SN59, SN60, SN61, SN62, SN63, SN64,
                 SN65, SN66, SN67, SN68, SN69, SN70, SN71, SN72
        FROM (
            SELECT N'SN' + CONVERT(nvarchar(2), Seq) AS FieldName,
                   CONVERT(nvarchar(100), SUBSTRING(BoxSN, PATINDEX(N'%[^0]%', BoxSN), 100)) AS BoxSN
            FROM @Boxes
        ) AS Boxes
        PIVOT (
            MAX(BoxSN) FOR FieldName IN (
                 SN1, SN2, SN3, SN4, SN5, SN6, SN7, SN8,
                 SN9, SN10, SN11, SN12, SN13, SN14, SN15, SN16,
                 SN17, SN18, SN19, SN20, SN21, SN22, SN23, SN24,
                 SN25, SN26, SN27, SN28, SN29, SN30, SN31, SN32,
                 SN33, SN34, SN35, SN36, SN37, SN38, SN39, SN40,
                 SN41, SN42, SN43, SN44, SN45, SN46, SN47, SN48,
                 SN49, SN50, SN51, SN52, SN53, SN54, SN55, SN56,
                 SN57, SN58, SN59, SN60, SN61, SN62, SN63, SN64,
                 SN65, SN66, SN67, SN68, SN69, SN70, SN71, SN72
            )
        ) AS PrintData;

        SET @I_ReturnMessage = N'ServerMessage:标签取数成功!';
        RETURN 0;
    END TRY
    BEGIN CATCH
        SET @I_ReturnMessage = ERROR_MESSAGE();
        IF @I_ReturnMessage NOT LIKE N'ServerMessage:%'
            SET @I_ReturnMessage = N'ServerMessage:' + @I_ReturnMessage;

        -- The shared printing wrapper ignores the nested procedure's return code.
        -- Emit a SQL error so that the client stops before printing default values.
        RAISERROR(N'%s', 16, 1, @I_ReturnMessage);
        RETURN -1;
    END CATCH;
END;
