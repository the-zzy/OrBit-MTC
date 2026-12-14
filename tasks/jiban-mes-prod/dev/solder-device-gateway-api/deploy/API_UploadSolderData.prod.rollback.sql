-- =============================================
-- API_UploadSolderData 正式库回滚脚本
-- 还原到 2026-12-11 发布 Rev5 之前的正式库现网版本
-- （= 2026-10-12 18:01:47 的版本：只写 xml_tmp 报文，不落业务表）
-- 正式库过程已存在，故用 ALTER；测试库回滚请用 API_UploadSolderData.rollback.sql
-- =============================================
ALTER PROCEDURE [dbo].[API_UploadSolderData]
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
