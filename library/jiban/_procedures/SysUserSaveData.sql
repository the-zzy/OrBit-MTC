
-- =============================================
-- Author:		<OrBit Team >
-- Create date: <2008.8.8>
-- Description:	保存SysUser数据，支持Insert以
-- 及Update以及规则检查
-- =============================================
CREATE PROCEDURE [dbo].[SysUserSaveData]
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_IsNewRow BIT = 0 OUTPUT ,				--向客户端报告是否是新行
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKId CHAR(12) = '' ,				--主键
    @I_SourcePKId CHAR(12) = '' ,			--执行拷贝时传入的源主键  
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = '' ,			--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。
--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。
    @UserName NVARCHAR(100) = '' ,
    @UserDescription NVARCHAR(200) = '' ,
    @IsActivity BIT = 0 ,
    @UserSex CHAR(1) = '' ,
    @DivisionId CHAR(12) = '' ,
    @DivisionName NVARCHAR(50) = '' ,
    @WorkcenterId CHAR(12) = '' ,
    @WorkcenterName NVARCHAR(50) = '' ,
    @SiteId CHAR(12) = '' ,
    @SiteName NVARCHAR(50) = '' ,
    @MailAddress NVARCHAR(100) = 0 ,
    @Phone NVARCHAR(100) = 0 ,
    @Duties NVARCHAR(30) = '' ,
    @IsVendorUser BIT = 0 ,
    @CreateDate DATETIME = '' ,
    @UserPassword NVARCHAR(100) = '' ,
    @UserPasswordVerify NVARCHAR(100) = '' ,
    @IsRunSCADADesigner BIT = 0 ,
    @IsPasswordLongLive BIT = 0 ,
    @IsChangePasswordWhenLogin BIT = 0 ,
    @ChangePasswordDate DATETIME = NULL ,
    @IsInquireOnlineUser BIT = 0 ,
    @PasswordErrorDate DATETIME = NULL ,
    @LatestActiveResource NVARCHAR(50) = '' ,
    @LatestActivePlugin NVARCHAR(50) = '' ,
    @LatestActiveDate NVARCHAR(50) = '' ,
    @FtpPhoto CHAR(12) = '' ,
    @AutoRunPluginCommand NVARCHAR(50) = '' ,
    @userstatus NVARCHAR(10) = '' ,
    @EmployeeNo NVARCHAR(50) = '' ,
    @IsAccount BIT = 0 ,
    @IsAdmin BIT = 0 ,
    @IsOnline BIT = 0 ,
    @SAPUser VARCHAR(30) = '' ,
    @SAPReceive INT = 0 ,
    @factoryid CHAR(12) = '' ,
    @FactoryName NVARCHAR(20) = '' ,
	@LGORT VARCHAR(10) = ''
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

     --初始化一些变量
    DECLARE @ModifyObject NVARCHAR(50);
    DECLARE @ModifyType NVARCHAR(20);
    DECLARE @return_value INT;
    DECLARE @S_ReturnMessage NVARCHAR(100);
    DECLARE @Password VARBINARY(MAX);

    DECLARE @FieldsValueOld NVARCHAR(MAX);
    DECLARE @FieldsValueNew NVARCHAR(MAX);
    DECLARE @FieldsChanged NVARCHAR(MAX);

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'SysUser';
    SET @ModifyType = '';

    SET @Password = dbo.fn_EncryptString(@UserPassword);
	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

	--各种规则检查段开始
	--判断是否有命名冲突
    IF EXISTS ( SELECT  UserId
                FROM    SysUser
                WHERE   UserName = @UserName AND UserId != @I_PKId )
    BEGIN
        SET @I_ReturnMessage = 'NamingConflicts';
        SET @I_ExceptionFieldName = 'UserName';
        RETURN -1;
    END;

	--密码是否一致
    IF @UserPassword <> @UserPasswordVerify
    BEGIN
        SET @I_ReturnMessage = 'Password verify error';
        SET @I_ExceptionFieldName = 'UserPasswordVerify';
        RETURN -1;
    END;

	--判断是否是新增的记录
    IF NOT EXISTS ( SELECT  UserId
                    FROM    SysUser
                    WHERE   UserId = @I_PKId )
    BEGIN		
		--执行主表的Insert
        IF @I_PlugInCommand = 'UDIV1' 
        BEGIN
            SET @I_ReturnMessage = '你不能增加用户！';
            RETURN -1;
        END;
        INSERT  INTO SysUser ( UserId, UserName, UserDescription, IsActivity, IsAdmin, UserSex, SiteId, DivisionId,
                               WorkcenterId, MailAddress, Phone, Duties, IsVendorUser, UserPassword, IsPasswordLongLive,
                               IsChangePasswordWhenLogin, IsInquireOnlineUser, ChangePasswordDate, SAPUser, SAPReceive,
                               FactoryId, EmployeeNo,LGORT )
        VALUES  ( @I_PKId, @UserName, @UserDescription, @IsActivity, @IsAdmin, @UserSex, @SiteId, @DivisionId,
                  @WorkcenterId, @MailAddress, @Phone, @Duties, @IsVendorUser, @Password, @IsPasswordLongLive,
                  @IsChangePasswordWhenLogin, @IsInquireOnlineUser, @ChangePasswordDate, @SAPUser, @SAPReceive,
                  @factoryid, @EmployeeNo,@LGORT);

        SET @I_IsNewRow = 1;		
        SET @ModifyType = 'Insert';
		--获取刚刚插入的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsChanged OUTPUT;

    END;
    ELSE
    BEGIN
		--检查记录是否受到保护
        DECLARE @Protected BIT;	
        SELECT  @Protected = Protected
        FROM    SysUser
        WHERE   UserId = @I_PKId; 
		
        IF @Protected = 1
        BEGIN
            SET @I_ReturnMessage = 'Data has been protected';			
            RETURN -1;
        END;

		--获更新前的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueOld OUTPUT;

		--更新
		--begin tran
        IF @I_PlugInCommand <> 'UDIV1'
        BEGIN
            UPDATE  SysUser
            SET     UserName = @UserName, UserDescription = @UserDescription, UserSex = @UserSex,
                    IsActivity = @IsActivity, IsAdmin = @IsAdmin, SiteId = @SiteId, DivisionId = @DivisionId,
                    WorkcenterId = @WorkcenterId, MailAddress = @MailAddress, Phone = @Phone, Duties = @Duties,
                    IsVendorUser = @IsVendorUser, UserPassword = @Password, IsPasswordLongLive = @IsPasswordLongLive,
                    IsChangePasswordWhenLogin = @IsChangePasswordWhenLogin, IsInquireOnlineUser = @IsInquireOnlineUser,
                    PasswordErrorDate = @PasswordErrorDate, ChangePasswordDate = GETDATE(), SAPUser = @SAPUser,
                    SAPReceive = ISNULL(@SAPReceive, ''), FactoryId = @factoryid, EmployeeNo = @EmployeeNo,LGORT = @LGORT
            WHERE   UserId = @I_PKId; 
        END;
        ELSE
        BEGIN
            UPDATE  SysUser
            SET     DivisionId = @DivisionId, WorkcenterId = @WorkcenterId
            WHERE   UserId = @I_PKId; 
        END;
		--commit tran 

        SET @ModifyType = 'Update';

		--获更新后的记录,并进行比较
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueNew OUTPUT;
        EXEC SysGetTableFieldsCompare
            @FieldsValueOld ,
            @FieldsValueNew ,
            @FieldsChanged OUTPUT;

    END;

	--最后将所做的修改写入修改历史中
    IF @FieldsChanged <> ''
        EXEC [dbo].[SysWriteInModifyHistory]
            @ObjectName = @ModifyObject ,
            @TablePKId = @I_PKId ,
            @ModifyType = @ModifyType ,
            @UserName = @I_OrBitUserName ,
            @ModifyHistory = @FieldsChanged;

    RETURN 0;
END;




