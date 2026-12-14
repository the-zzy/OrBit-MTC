-- =============================================
-- API_GetSolderData 正式库回滚脚本
-- 还原到 2026-12-11 发布 Rev5 之前的正式库现网版本
-- （= 2026-12-10 11:00:39 的版本，含「参数[LotSN]不能为空」与条码带在报错文案里）
-- 正式库过程已存在，故用 ALTER；测试库回滚请用 API_GetSolderData.rollback.sql
-- =============================================
ALTER PROCEDURE [dbo].[API_GetSolderData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,
    @InputParParameter NVARCHAR(MAX) = ''  --返回的信息,支持多语言
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    BEGIN TRY

        DECLARE @LotSN NVARCHAR(50) = '';

        IF ISNULL(@InputParParameter, '') = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:参数[InputRequest]不能为空！';
            RETURN -1;
        END;

        INSERT  INTO dbo.xml_tmp ( xmlcol, TriggerProcedure, CreateDate )
        VALUES  ( @InputParParameter, OBJECT_NAME(@@PROCID), GETDATE() );

        IF ISJSON(@InputParParameter) = 0
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:传入的参数[InputRequest]非JSON格式！';
            RETURN -1;
        END;

        SET @LotSN = JSON_VALUE(@InputParParameter, '$.LotSN');

		IF ISNULL(@LotSN,'') = ''
		BEGIN
            SET @I_ReturnMessage = 'ServerMessage:参数[LotSN]不能为空！';
            RETURN -1;
        END;

        IF NOT EXISTS ( SELECT  1
                        FROM    dbo.WW_RMInventory
                        WHERE   LotSN = @LotSN )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:锡膏条码['+@LotSN+']在系统中不存在！';
            RETURN -1;
        END;

        SELECT  a.LotSN, b.prdname AS ProductName, a.ProductionDateCode, a.ProductionLotNO
        FROM    dbo.VendorDeliveryItemLot a
        INNER JOIN dbo.Product b ON b.ProductId = a.ProductId
        WHERE   a.LotSN = @LotSN;

        SET @I_ReturnMessage = 'ServerMessage:锡膏信息获取成功！';

        RETURN 0;

    END TRY

    BEGIN CATCH

        SET @I_ReturnMessage = 'ServerMessage:过程执行失败，失败原因[' + ERROR_MESSAGE() + ']！';

        RETURN -1;

    END CATCH;

    RETURN 0;

END;
