
-- =============================================
-- Author:            <1003153>
-- Create date:       <2026.10.15>
-- Description:       钢网检测上传记录禁止删除（接口追溯）
-- =============================================
CREATE  PROCEDURE [dbo].[StencilInspectionUploadDeleteData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT,
    @I_LanguageId CHAR(1) = '1',
    @I_PlugInCommand VARCHAR(5) = '',
    @I_OrBitUserId CHAR(12) = '',
    @I_OrBitUserName NVARCHAR(100) = '',
    @I_ResourceId CHAR(12) = '',
    @I_ResourceName NVARCHAR(100) = '',
    @I_PKId CHAR(12) = '',
    @I_ParentPKId CHAR(12) = '',
    @I_Parameter NVARCHAR(100) = ''
AS
BEGIN
    SET NOCOUNT ON;
    SET @I_ReturnMessage = N'ServerMessage:检测记录不允许删除';
    RETURN -1;
END;
