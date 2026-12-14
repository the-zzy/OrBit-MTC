
-- =============================================
-- Author:		<1002707>
-- Create date: <12 20 2021 10:01AM>
-- Description:	为LabelRuleSetUp创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LabelRuleSetUpSaveData]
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
    @I_Parameter NVARCHAR(100) = '' ,		--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！  .
    @TypeNamen VARCHAR(50) = '' ,
    @RuleType8Description VARCHAR(50) = '' ,
    @Key1 VARCHAR(50) = '' ,
    @Key2 VARCHAR(50) = '' ,
    @LabelCheckRuleId VARCHAR(50) = '' ,
    @RuleTypeDescription VARCHAR(50) = '' ,
    @ComposeContent VARCHAR(50) = '' ,
    @ComposeContentSort INT = 0
--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

    DECLARE @ModifyObject NVARCHAR(50);
    DECLARE @ModifyType NVARCHAR(20);
    DECLARE @return_value INT;
    DECLARE @S_ReturnMessage NVARCHAR(100);

    DECLARE @RuleType INT;
    DECLARE @VendorId CHAR(12);
    DECLARE @RuleType8 INT;
    DECLARE @LabelTypeId CHAR(12);
    DECLARE @LabelRuleSetUpId CHAR(12);
    DECLARE @LabelAttributeTypeId CHAR(12);

    DECLARE @FieldsValueOld NVARCHAR(MAX);
    DECLARE @FieldsValueNew NVARCHAR(MAX);
    DECLARE @FieldsChanged NVARCHAR(MAX);

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'LabelRuleSetUp';   --这里必须要是当前操作的表名
    SET @ModifyType = '';
	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

	--各种规则检查段开始
	--判断是否有命名冲突
	-- if exists(select XXXXId from XXXX 
	--	where XXXXName=@XXXXName and XXXId  != @I_PKId)		
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='XXXName'
	--		return -1
	--	end
	--SELECT @LabelAttributeTypeId=LabelAttributeTypeId FROM LabelAttributeType where TypeNamen=@TypeNamen
	--SELECT @LabelTypeId=LabelTypeId FROM LabelType where LabelTypeName=@LabelTypeName
    SELECT  @VendorId = VendorId
    FROM    LabelType
    WHERE   LabelTypeId = @I_ParentPKId;

    IF NOT EXISTS ( SELECT  LabelRuleSetUpId
                    FROM    LabelRuleSetUp
                    WHERE   LabelRuleSetUpId = @I_PKId )
    BEGIN
		
        SELECT  @RuleType = CAST(a.UserCodeName AS INT)
        FROM    dbo.UserCode a
        LEFT JOIN dbo.UserCode b ON a.ParentUserCodeId = b.UserCodeId
        WHERE   b.UserCodeName = 'RuleType说明';
        IF @RuleType = 4 AND @Key2 <> ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:只需输入开始码，值2请为空';
            RETURN -1; 
        END;
        IF @RuleType = 4 AND @Key1 = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:请在值1输入开始码';
            RETURN -1; 
        END;
        IF @RuleType = 5 AND @Key1 = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:请在值1输入结束码';
            RETURN -1; 
        END;

        SELECT  @RuleType8 = CAST(a.UserCodeName AS INT)
        FROM    dbo.UserCode a
        LEFT JOIN dbo.UserCode b ON a.ParentUserCodeId = b.UserCodeId
        WHERE   b.UserCodeName = 'RuleType8说明' AND a.UserCodeDescription = @RuleType8Description;

        IF @RuleType8 = 1 AND (
                                @Key1 = '' OR @Key2 = ''
                              )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:请在值1输入截取长度，值2输入去除字符位数';
            RETURN -1; 
        END;
        IF @RuleType8 = 5 AND (
                                @Key1 <> '' OR @Key2 <> ''
                              )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:动态位获取，获取其他字符，请勿输入值1值2';
            RETURN -1; 
        END;
        IF @RuleType8 = 4 AND @Key1 = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:请在值1输入从右边截取位数';
            RETURN -1; 
        END;

        INSERT  INTO LabelRuleSetUp ( LabelRuleSetUpId, RuleType, VendorId, Key1, Key2, RuleType8, CreateDate )
        VALUES  ( @I_PKId, @RuleType, @VendorId, @Key1, @Key2, @RuleType8, GETDATE() );


        EXEC SysGetObjectPKId
            '' ,
            'LabelCheckRule' ,
            @LabelCheckRuleId OUTPUT;

        SELECT  @LabelAttributeTypeId = LabelAttributeTypeId
        FROM    LabelAttributeType
        WHERE   TypeNamen = @TypeNamen AND ComposeContent = @ComposeContent;

        INSERT  INTO LabelCheckRule ( LabelCheckRuleId, LabelTypeId, LabelRuleSetUpId, LabelAttributeTypeId,
                                      ComposeContentSort, CreateDate )
        VALUES  ( @LabelCheckRuleId, @I_ParentPKId, @I_PKId, @LabelAttributeTypeId, @ComposeContentSort, GETDATE() );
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
			--获更新前的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueOld OUTPUT;

        SELECT  @RuleType = CAST(a.UserCodeName AS INT)
        FROM    dbo.UserCode a
        LEFT JOIN dbo.UserCode b ON a.ParentUserCodeId = b.UserCodeId
        WHERE   b.UserCodeName = 'RuleType说明' AND a.UserCodeDescription = @RuleTypeDescription;

        IF @RuleType = 4 AND @Key2 <> ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:只需输入开始码，值2请为空';
            RETURN -1; 
        END;
        IF @RuleType = 4 AND @Key1 = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:请在值1输入开始码';
            RETURN -1; 
        END;
        IF @RuleType = 5 AND @Key1 = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:请在值1输入结束码';
            RETURN -1; 
        END;

        SELECT  @RuleType8 = CAST(a.UserCodeName AS INT)
        FROM    dbo.UserCode a
        LEFT JOIN dbo.UserCode b ON a.ParentUserCodeId = b.UserCodeId
        WHERE   b.UserCodeName = 'RuleType8说明' AND a.UserCodeDescription = @RuleType8Description;

        IF @RuleType8 = 1 AND (
                                @Key1 = '' OR @Key2 = ''
                              )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:请在值1输入截取长度，值2输入去除字符位数';
            RETURN -1; 
        END;
        IF @RuleType8 = 5 AND (
                                @Key1 <> '' OR @Key2 <> ''
                              )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:动态位获取，获取其他字符，请勿输入值1值2';
            RETURN -1; 
        END;
        IF @RuleType8 = 4 AND @Key1 = ''
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:请在值1输入从右边截取位数';
            RETURN -1; 
        END;
        UPDATE  LabelRuleSetUp
        SET     RuleType = @RuleType, Key1 = @Key1, Key2 = @Key2, RuleType8 = @RuleType8
        WHERE   LabelRuleSetUpId = @I_PKId;

        SELECT  @LabelAttributeTypeId = LabelAttributeTypeId
        FROM    LabelAttributeType
        WHERE   TypeNamen = @TypeNamen AND ComposeContent = @ComposeContent;

        UPDATE  LabelCheckRule
        SET     LabelAttributeTypeId = @LabelAttributeTypeId, ComposeContentSort = @ComposeContentSort
        WHERE   LabelCheckRuleId = @LabelCheckRuleId AND LabelCheckRuleId = @LabelCheckRuleId;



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

    	--最后将所做的修改入修改历史中
    IF @FieldsChanged <> ''
        EXEC [dbo].[SysWriteInModifyHistory]
            @ObjectName = @ModifyObject ,
            @TablePKId = @I_PKId ,
            @ModifyType = @ModifyType ,
            @UserName = @I_OrBitUserName ,
            @ModifyHistory = @FieldsChanged;

    RETURN 0;

END;



