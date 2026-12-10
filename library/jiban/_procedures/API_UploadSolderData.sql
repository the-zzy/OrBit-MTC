-- =============================================
-- Author:		<Wang RT>
-- Create date: <2026-04-20>
-- Description:	执行_SampleProject元数据的示例事件
-- =============================================
CREATE PROCEDURE [dbo].[API_UploadSolderData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,
    @InputParParameter NVARCHAR(MAX) = ''  --返回的信息,支持多语言
AS
BEGIN

    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    BEGIN TRY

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

		

        SET @I_ReturnMessage = 'ServerMessage:数据上传成功！';

        RETURN 0;

    END TRY

    BEGIN CATCH
		
        SET @I_ReturnMessage = 'ServerMessage:过程执行失败，失败原因[' + ERROR_MESSAGE() + ']！';

        RETURN -1;

    END CATCH;

    RETURN 0;

END;
