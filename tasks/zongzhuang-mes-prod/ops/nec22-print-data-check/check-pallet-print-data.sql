-- Reproduce DCPZ PrintBoxData for the existing 72-box pallet.
-- This diagnostics batch returns the print data and status only.
DECLARE @ReturnValue int,
        @ReturnMessage nvarchar(max);

EXEC @ReturnValue = dbo.Txn_DCPrintOfflineLabelAuto
    @I_ReturnMessage = @ReturnMessage OUTPUT,
    @Operator = N'1003439',
    @I_ResourceId = 'RES100000239',
    @OrderName = N'201017910200',
    @PalletSN = N'P20101791020000013',
    @ProcName = N'LabelDS_TVPrint_ZHONGDONG_PalletPrint';

SELECT @ReturnValue AS return_value,
       @ReturnMessage AS I_ReturnMessage;
