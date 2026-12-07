DECLARE @PalletSN nvarchar(50) = N'P20101791020000013';
DECLARE @ReturnValue int, @ReturnMessage nvarchar(max);
EXEC @ReturnValue = dbo.Txn_DCPrintOfflineLabelAuto
    @I_ReturnMessage = @ReturnMessage OUTPUT,
    @Operator = N'1003439',
    @I_ResourceId = 'RES100000239',
    @OrderName = N'201017910200',
    @PalletSN = @PalletSN,
    @ProcName = N'LabelDS_NECDisplayer22Bybtw_PalletPrint';
SELECT @ReturnValue AS return_value, @ReturnMessage AS I_ReturnMessage;
