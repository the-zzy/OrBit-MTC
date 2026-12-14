

-- =============================================
-- Author:		<Zheng WeiBin>
-- Create date: <2023.01.07>
-- Description:	<通用配置>
-- =============================================
CREATE PROCEDURE [dbo].[UserCodeConfigDeleteData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKid CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = '' ,			--插件参数
--以上变量为系统服务固定接口参数，必须在每一个Delete过程中实现.>
    @UserCodeName NVARCHAR(100) = '' ,
    @UserCodeDescription NVARCHAR(200) = '' ,
    @ParentUserCodeId CHAR(12) = ''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

	--set @I_ReturnMessage='ServerMessage:不允许删除!'
	--return -1

	--判断当前用户是否有权限删除,自己创建的可以自己删除

	DECLARE @OPUserID CHAR(20);
	SELECT @OPUserID = UserName 
	FROM dbo.UserCode
	INNER JOIN dbo.SysUser ON SysUser.DivisionId = UserCode.Divisionid
	WHERE UserCodeId = @I_PKid AND UserName = @I_OrBitUserName 
	
	IF @OPUserID<>@I_OrBitUserName OR (@OPUserID IS NULL)
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:当前用户没有权限删除！';
        RETURN -1;
    END;



	--检查记录是否受到保护
	--declare @Protected bit	
	--select @Protected=Protected from UserCode where UserCodeId = @I_PKId 
	--if @Protected=1
	--begin
	--	set @I_ReturnMessage='Data has been protected'			
	--	return -1
	--end

	--获取删除前的记录	
    DECLARE @FieldsChanged NVARCHAR(MAX);
    EXEC SysGetTableFieldsCombine
        'UserCode' ,
        @I_PKid ,
        @FieldsChanged OUTPUT;

	--执行Delete
    BEGIN TRAN;
    DELETE  UserCode
    WHERE   UserCodeId = @I_PKid; 
    DELETE  UserCode
    WHERE   ParentUserCodeId = @I_PKid;
    COMMIT TRAN;


	--将所做的删除写入修改历史中
    EXEC [dbo].[SysWriteInModifyHistory]
        @ObjectName = 'UserCode' ,
        @TablePKId = @I_PKid ,
        @ModifyType = 'Delete' ,
        @UserName = @I_OrBitUserName ,
        @ModifyHistory = @FieldsChanged;

END;






