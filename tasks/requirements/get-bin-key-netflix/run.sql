DECLARE @returnValue int = 9, @ReturnMessage nvarchar(max) = N'';

EXEC @returnValue = [dbo].[GetBinKey]
    @ReturnMessage = @ReturnMessage OUTPUT,
    @flat = 0,
    @Operator = N'TV',
    @LotSN = N'515C92164M08Y_1011248025-00021',
    @keyName = N'MTC_REF_5.0_DONGMAE_NETFLIX',
    @deviceId = N'',
    @PID = N'GTV_5_0_9216Lite';

SELECT @returnValue AS returnValue, @ReturnMessage AS ReturnMessage;
