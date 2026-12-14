




-- =============================================
-- Author:		<OBit Team >
-- Create date: <2008.8.8>
-- Description:	<获取UserCode导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[UserCodeFLDCSSendEmailTreeView]
    @I_PlugInCommand VARCHAR(5) = '' ,			--插件命令
    @I_OrBitUserId CHAR(12) = '' ,				--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,		--用户名
    @I_ResourceId CHAR(12) = '' ,			--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,		--资源名
    @I_FiltCondition NVARCHAR(MAX) = '' ,	--过滤条件表达式
    @I_PKId CHAR(12) = '' ,					--主键
    @I_ParentPKId CHAR(12) = '' ,				--用于过滤的上级主键
    @I_Parameter NVARCHAR(100) = ''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @FiltPKID CHAR(12);

	
		
    SELECT  UserCodeId, UserCodeName, UserCodeDescription, Protected, ParentUserCodeId, CreateDate, Divisionid,
            ItemSequence
    FROM    dbo.UserCode
    WHERE   ParentUserCodeId = 'URC1000002IQ'
    ORDER  BY CreateDate DESC;


    IF @I_PKId <> ''
    BEGIN
        SELECT  UserCodeId, UserCodeName, UserCodeDescription, Protected, ParentUserCodeId, CreateDate, Divisionid,
                ItemSequence
        FROM    dbo.UserCode
        WHERE   ParentUserCodeId = 'URC1000002IQ'  AND UserCodeId=@I_PKId
        ORDER  BY CreateDate DESC;
        RETURN 0;
    END;
	
		
	
    IF @I_ParentPKId <> ''
    BEGIN
        SELECT  UserCodeId, UserCodeName, UserCodeDescription, Protected, ParentUserCodeId, CreateDate, Divisionid,
                ItemSequence
        FROM    dbo.UserCode
        WHERE   ParentUserCodeId = 'URC1000002IQ' AND UserCodeId=@I_ParentPKId
        ORDER  BY CreateDate DESC;
        RETURN 0;
    END;


    RETURN 0;
END;








