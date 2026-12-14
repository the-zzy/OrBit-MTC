

-- =============================================
-- Author:		<benson>
-- Create date: <06  3 2015  9:26AM>
-- Description:	为SMTMountItemReplace创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[SMTMountItemReplaceSaveData]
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
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！
    @ProductId CHAR(12) = '' ,
    @MaterialName NVARCHAR(50) = '' ,
    @MaterialDescription NVARCHAR(500) = '' ,
    @IsProtect BIT = 0 ,
    @ModifyUserName NVARCHAR(50) = '' ,
    @ModifyDate DATETIME = NULL ,
    @Password NVARCHAR(50) = ''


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

    DECLARE @FieldsValueOld NVARCHAR(MAX);
    DECLARE @FieldsValueNew NVARCHAR(MAX);
    DECLARE @FieldsChanged NVARCHAR(MAX);
    DECLARE @SMTMountid CHAR(12)= '';

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'SMTMountItemReplace';   --这里必须要是当前操作的表名
    SET @ModifyType = '';

	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

    DECLARE @STMId VARCHAR(20) ,
        @count VARCHAR(20) ,
        @SMTName VARCHAR(50);
    SELECT  @STMId = SMTMountId
    FROM    dbo.SMTMountItem
    WHERE   SMTMountItemId = @I_ParentPKId;
    SELECT  @SMTName = SMTMountName
    FROM    dbo.SMTMount
    WHERE   SMTMountId = @STMId;
	--同样的Name有两个，在这个前提下的MOid为空或者ID为空的
    IF (
         SELECT COUNT(1)
         FROM   dbo.SMTMount
         WHERE  SMTMountName = @SMTName
       ) > =2
    BEGIN
        IF EXISTS ( SELECT  1
                    FROM    dbo.SMTMount
                    WHERE   SMTMountId = @STMId AND MOId = '')
        BEGIN
            IF ( @Password = '' )
            BEGIN
                SET @I_ReturnMessage = 'ServerMessage:请输入密码！';
                RETURN -1;
            END;

            IF ( @Password <> '203618' )
            BEGIN
                SET @I_ReturnMessage = 'ServerMessage:密码有误！请重新输入';
                RETURN -1;
            END;	
        END;		
    END;

	IF EXISTS(SELECT 1 FROM dbo.SMTMount
				WHERE   SMTMountId = @STMId AND MOId='')
	BEGIN
		IF ( @Password = '' )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:请输入密码！';
            RETURN -1;
        END;

        IF ( @Password <> '203618' )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:密码有误！请重新输入';
            RETURN -1;
        END;
	END
    
    


    IF @ProductId = ''
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:请选择物料!';
        RETURN -1;
    END;

    IF EXISTS ( SELECT  1
                FROM    SMTMountItemReplace
                WHERE   SMTMountItemId = @I_ParentPKId AND ProductId = @ProductId AND SMTMountItemReplaceId != @I_PKId )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:不允许重复维护!';
        RETURN -1;
    END;

    SELECT  @SMTMountid = SMTMountId
    FROM    SMTMountItem
    WHERE   SMTMountItemId = @I_ParentPKId;
    IF NOT EXISTS ( SELECT  SMTMountItemReplaceId
                    FROM    SMTMountItemReplace
                    WHERE   SMTMountItemReplaceId = @I_PKId )
    BEGIN
        INSERT  INTO SMTMountItemReplace ( SMTMountItemReplaceId, SMTMountItemId, SMTMountId, ProductId, IsProtect,
                                           CreateUserId, ModifyUserId )
        VALUES  ( @I_PKId, @I_ParentPKId, @SMTMountid, @ProductId, 0, @I_OrBitUserId, @I_OrBitUserId );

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
		--检查是否受保护
        IF EXISTS ( SELECT TOP 1
                            SMTMountItemReplaceId
                    FROM    SMTMountItemReplace
                    WHERE   SMTMountItemReplaceId = @I_PKId AND IsProtect = 1 )
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:此记录受保护，为文件导入记录，不允许修改!';
            RETURN -1;
        END;

		--获更新前的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueOld OUTPUT;

        UPDATE  SMTMountItemReplace
        SET     ProductId = @ProductId, ModifyUserId = @I_OrBitUserId, ModifyDate = GETDATE()
        WHERE   SMTMountItemReplaceId = @I_PKId;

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

	-- 刷新物料的类别 Add by Wang AL 2022/03/31
    EXEC RefreshProductSTDIDDoMethod; 

    --最后将所做的修改入修改历史中
    IF @FieldsChanged <> ''
        EXEC [dbo].[SysWriteInModifyHistory]
            @ObjectName = @ModifyObject ,
            @TablePKId = @I_PKId ,
            @ModifyType = @ModifyType ,
            @UserName = @I_OrBitUserName ,
            @ModifyHistory = @FieldsChanged;

	-----------------------------------raoym 20240729 -----------------
	IF EXISTS(SELECT  1 FROM dbo.SMTMountItem a (NOLOCK) INNER JOIN dbo.SMTMountItemReplace b (NOLOCK) ON b.SMTMountItemId = a.SMTMountItemId
				INNER JOIN dbo.StockListSMTMount c (NOLOCK) ON c.SMTMountItemId = a.SMTMountItemId WHERE a.SMTMountItemId=@I_ParentPKId)
	BEGIN
		DELETE FROM dbo.StockListSMTMount WHERE StockListId IN(
		SELECT  c.StockListId FROM dbo.SMTMountItem a (NOLOCK) INNER JOIN dbo.SMTMountItemReplace b (NOLOCK) ON b.SMTMountItemId = a.SMTMountItemId
				INNER JOIN dbo.StockListSMTMount c (NOLOCK) ON c.SMTMountItemId = a.SMTMountItemId WHERE a.SMTMountItemId=@I_ParentPKId
		)
	END
    -----------------------------------raoym 20240729 -----------------

    RETURN 0;

END;



