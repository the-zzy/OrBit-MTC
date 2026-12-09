 
CREATE  PROCEDURE [dbo].[Txn_AcerPalletLabelCancelDoMethod]
    -- ====== 标准接口参数 ======
    @I_Sender NVARCHAR(200) = '',
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT,
    @I_LanguageId CHAR(1) = '1',
    @I_PlugInCommand VARCHAR(5) = '',
    @I_OrBitUserId CHAR(12) = '',
    @I_OrBitUserName NVARCHAR(100) = '',
    @I_ResourceId CHAR(12) = '',
    @I_ResourceName NVARCHAR(100) = '', 
	  @I_PKid CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = '' ,      --插件参数
	 


    -- ====== 业务参数 ======
    @OrderFieldSettingId CHAR(12) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	DECLARE @AcerPalletLabelId CHAR(12)=''
	DECLARE @OrderName NVARCHAR(50)=''
	 

    -- ====== 报废处理 ======
    IF @I_Sender = 'DiscardBtn'
    BEGIN
		-- 1. 验证必填
        IF @OrderFieldSettingId = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:请选择订单!';
            SET @I_ExceptionFieldName = 'OrderName';
            RETURN -1;
        END

		SELECT @AcerPalletLabelId=AcerPalletLabelId,@OrderName=b.OrderName FROM   AcerPalletLabel  a 
		INNER JOIN dbo.OrderFieldSetting b ON b.OrderName = a.OrderName AND a.IsCancel=0 AND a.IsFinished=0
		WHERE b.OrderFieldSettingId=@OrderFieldSettingId
		  
        -- 2. 验证记录存在
		IF @AcerPalletLabelId = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:暂无需要报废的打印记录!';
            SET @I_ExceptionFieldName = 'TotalPrintQty';
            RETURN -1;
        END 

        -- 4. 执行报废
        UPDATE dbo.AcerPalletLabel
        SET IsCancel = 1
        WHERE AcerPalletLabelId = @AcerPalletLabelId;

        -- 5. 返回结果
        SELECT '' AS TotalPrintQty;
        SET @I_ReturnMessage = 'ServerMessage:订单号['+@OrderName+']标签报废成功!';
        SET @I_ExceptionFieldName = 'TotalPrintQty';
        RETURN 0;
    END

    -- ====== 默认返回 ======
    RETURN 0;
END;
