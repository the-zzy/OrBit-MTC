DECLARE @ReturnValue int, @ReturnMessage nvarchar(max);
EXEC @ReturnValue = dbo.LabelDS_NECDisplayer22Bybtw_PalletPrint
    @PalletSN = N'PSL2130008032-100493',
    @I_ReturnMessage = @ReturnMessage OUTPUT;
SELECT @ReturnValue AS return_value, @ReturnMessage AS I_ReturnMessage;

DECLARE @Rejected bit = 0;
BEGIN TRY
    EXEC dbo.LabelDS_NECDisplayer22Bybtw_PalletPrint @PalletSN = N'';
END TRY
BEGIN CATCH
    IF ERROR_MESSAGE() LIKE N'ServerMessage:当前栈板没有有效箱号%'
        SET @Rejected = 1;
    ELSE
        THROW;
END CATCH;
IF @Rejected = 0
    THROW 51004, N'空栈板应拒绝打印。', 1;
SELECT @Rejected AS empty_pallet_rejected;
