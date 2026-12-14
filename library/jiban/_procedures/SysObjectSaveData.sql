
-- =============================================
-- Author:		<OrBit Team >
-- Create date: <2008.8.8>
-- Description:	保存表对象表的数据，支持Insert以
-- 及Update以及规则检查
-- =============================================
CREATE PROCEDURE [dbo].[SysObjectSaveData]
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
    @ObjectName NVARCHAR(100) = '' ,
    @ObjectDescription NVARCHAR(200) = '' ,
    @ObjectType NVARCHAR(10) = '' ,
    @ObjectRev NVARCHAR(100) = '' ,
    @ObjectPKHeader CHAR(4) = '' ,
    @ObjectPKCounter BIGINT = 0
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
    DECLARE @FieldsValueOld NVARCHAR(MAX);
    DECLARE @FieldsValueNew NVARCHAR(MAX);
    DECLARE @FieldsChanged NVARCHAR(MAX);


    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'SysObject';   --这里必须要是当前操作的表名
    SET @ModifyType = '';
	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

	--各种规则检查段开始
	--判断是否有命名冲突
    IF EXISTS ( SELECT  ObjectId
                FROM    SysObject
                WHERE   ObjectName = @ObjectName AND ObjectId != @I_PKId )
    BEGIN
        SET @I_ReturnMessage = 'NamingConflicts';
        SET @I_ExceptionFieldName = 'ObjectName';
        RETURN -1;
    END;

	--判断主键头是否是唯一
    IF EXISTS ( SELECT  ObjectId
                FROM    SysObject
                WHERE   ObjectPKHeader = @ObjectPKHeader AND ObjectId != @I_PKId )
    BEGIN
        SET @I_ReturnMessage = 'PkHeaderConflicts';
        SET @I_ExceptionFieldName = 'ObjectPKHeader';
        RETURN -1;
    END;

	--判断是否是新增的记录
    IF NOT EXISTS ( SELECT  ObjectId
                    FROM    SysObject
                    WHERE   ObjectId = @I_PKId )
    BEGIN		

		--新增
        IF NOT EXISTS ( SELECT  *
                        FROM    sysindexes
                        WHERE   id = OBJECT_ID(@ObjectName) AND name = 'PK_' + @ObjectName )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:表[' + @ObjectName + ']没有创建主键索引,请创建后再添加表对象。';
            SET @I_ExceptionFieldName = 'ObjectName';
            RETURN -1;
        END;

		--检查该表对象是否所有的字段都有创建索引
        DECLARE @Tmp TABLE
            (
              ObjectColumnName NVARCHAR(100)
            );
        DECLARE @NoCommentField NVARCHAR(100)= NULL;
        INSERT  INTO @Tmp
                SELECT  c.name AS ObjectColumnName
                FROM    syscolumns c
                LEFT OUTER JOIN sys.extended_properties ex ON ex.major_id = c.id AND ex.minor_id = c.colid AND ex.name = 'MS_Description'
                WHERE   c.id = OBJECT_ID(@ObjectName) AND (
                                                            ISNULL(ex.value, '') = '' OR LTRIM(CAST(ex.value AS NVARCHAR(100))) = ''
                                                          );

        SELECT  @NoCommentField = STUFF((
                                          SELECT    ',' + ObjectColumnName
                                          FROM      @Tmp
                                        FOR
                                          XML PATH('')
                                        ), 1, 1, '')
        FROM    @Tmp; 
        IF ( @NoCommentField IS NOT NULL )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:表[' + @ObjectName + ']的一些字段[' + @NoCommentField + ']没有加注释说明,请在后台管理工具中添加其注释。';
            SET @I_ExceptionFieldName = 'ObjectName';
            RETURN -1;
        END;

        IF NOT EXISTS ( SELECT  1 AS dataType
                        FROM    sysobjects o ,
                                syscolumns c ,
                                systypes t
                        WHERE   o.id = c.id AND c.xtype = t.xtype AND o.name = @ObjectName AND c.name = @ObjectName + 'Id' AND t.name + CAST(c.prec AS NVARCHAR(10)) = 'char12' )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:表主键字段[' + @ObjectName + 'Id]数据类型不是char12,请修改。';
            SET @I_ExceptionFieldName = 'ObjectName';
            RETURN -1;
        END;
		
		--执行主表的Insert
        INSERT  INTO SysObject ( ObjectId, ObjectName, ObjectDescription, ObjectRev, ObjectType, ObjectPKHeader,
                                 ObjectPKCounter )
        VALUES  ( @I_PKId, @ObjectName, @ObjectDescription, @ObjectRev, @ObjectType, @ObjectPKHeader, @ObjectPKCounter );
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
        FROM    SysObject
        WHERE   ObjectId = @I_PKId; 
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
        UPDATE  SysObject
        SET     ObjectName = @ObjectName, ObjectDescription = @ObjectDescription, ObjectRev = @ObjectRev,
                ObjectType = @ObjectType, ObjectPKHeader = @ObjectPKHeader
        WHERE   ObjectId = @I_PKId; 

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

	--检查这个表对象是否有创建序列对象，如果没有创建序列对象，则自动创建
    IF OBJECT_ID(@ObjectName, N'U') IS NOT NULL
    BEGIN
        DECLARE @SeqObj NVARCHAR(100)= '';
        SET @SeqObj = RTRIM(LTRIM(@ObjectName)) + '_PK';
        IF NOT EXISTS ( SELECT  1
                        FROM    sysobjects
                        WHERE   type = 'SO' AND name = @SeqObj )
        BEGIN
			--如果这个序列对象不存在，则创建这个序列对象
            DECLARE @query NVARCHAR(MAX);  
            SET @query = 'create sequence ' + @SeqObj + ' as bigint start with ' + CAST(@ObjectPKCounter + 1000 AS NVARCHAR(30)) + ' increment by 1 no cycle cache 1000';  
            EXEC sp_executesql
                @query;
        END;
    END;

    RETURN 0;
END;


