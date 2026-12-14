
-- =============================================
-- Author:		<billy>
-- Create date: <2018.12.18>
-- Description:	为DIPOrderFieldSettingItem创建保存过程
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[DIPOrderFieldSettingItemSaveData]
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
    @FieldName NVARCHAR(50) = '' ,
    @IsSole BIT = 0 ,                --是否唯一
    @FewHex VARCHAR(30) = '' ,                --几进制
    @AllBits INT = 0 ,               --总位数
    @PrefixBits VARCHAR(50) = '' ,   --头几位
    @StartBits INT = 0 ,              --起始位
    @EndBits INT = 0 ,                --结束位
    @MinValue VARCHAR(30) = '' ,      --最小值
    @MaxValue VARCHAR(30) = '' ,      --最大值
    @MOdifyDate DATETIME = NULL ,
    @ContainsChar VARCHAR(50) = '' ,
    @JumpQty INT = 0 ,
    @Mode CHAR(1) = '' ,
    @IsAllWriteMAC BIT = 0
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

    SET @I_ReturnMessage = '';
    SET @I_IsNewRow = 0;
    SET @I_ExceptionFieldName = '';
    SET @ModifyObject = 'DIPOrderFieldSettingItem';   --这里必须要是当前操作的表名
    SET @ModifyType = '';
	
	--没有申请到主键就退出
    IF LTRIM(@I_PKId) = ''
    BEGIN
        SET @I_ReturnMessage = 'No PKId applied';
        RETURN -1;
    END;

    IF EXISTS ( SELECT  1
                FROM    dbo.DIPOrderFieldSettingItem
                WHERE   DIPOrderFieldSettingItemId = @I_ParentPKId AND FieldName = @FieldName AND DIPOrderFieldSettingItemId != @I_PKId )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:字段 [' + @FieldName + '] 不允许重复设置!';
        SET @I_ExceptionFieldName = 'FieldName';
        RETURN -1;
    END;

    IF @FewHex NOT IN ( '0', '10', '16', '36' )
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:目前只支持 10 进制、16进制、36进制的数据检查!';
        SET @I_ExceptionFieldName = 'FewHex';
        RETURN -1;
    END;

    IF ISNULL(@MinValue, '') <> '' AND @StartBits > 0 AND @EndBits > 0
    BEGIN
        IF @EndBits - @StartBits + 1 <> LEN(@MinValue)
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:起始位 [' + CAST(@StartBits AS VARCHAR) + '] 与结束位 [' + CAST(@EndBits AS VARCHAR) + '] 设置有误!';
            SET @I_ExceptionFieldName = 'StartBits';
            RETURN -1;
        END;
    END;

    IF ISNULL(@MaxValue, '') <> '' AND @StartBits > 0 AND @EndBits > 0
    BEGIN
        IF @EndBits - @StartBits + 1 <> LEN(@MaxValue)
        BEGIN
            SET @I_ReturnMessage = 'ServerMessage:起始位 [' + CAST(@StartBits AS VARCHAR) + '] 与结束位 [' + CAST(@EndBits AS VARCHAR) + '] 设置有误!';
            SET @I_ExceptionFieldName = 'StartBits';
            RETURN -1;
        END;
    END;

    IF LEN(@MinValue) > @AllBits
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:最小值 [' + @MinValue + '] 长度不允许大于总位数!';
        SET @I_ExceptionFieldName = 'MinValue';
        RETURN -1;
    END;

    IF LEN(@MaxValue) > @AllBits
    BEGIN
        SET @I_ReturnMessage = 'ServerMessage:最大值 [' + @MaxValue + '] 长度不允许大于总位数!';
        SET @I_ExceptionFieldName = 'MaxValue';
        RETURN -1;
    END;

    IF NOT EXISTS ( SELECT  DIPOrderFieldSettingItemId
                    FROM    dbo.DIPOrderFieldSettingItem
                    WHERE   DIPOrderFieldSettingItemId = @I_PKId )
    BEGIN
        SET @IsSole = 1;
        INSERT  INTO DIPOrderFieldSettingItem ( DIPOrderFieldSettingItemId, OrderFieldSettingId, FewHex, AllBits,
                                                PrefixBits, StartBits, EndBits, MinValue, MaxValue, IsSole, JumpQty,
                                                Mode, ContainsChar, FieldName, IsAllWriteMac )
        VALUES  ( @I_PKId, @I_ParentPKId, @FewHex, ISNULL(@AllBits, 0), @PrefixBits, ISNULL(@StartBits, 0),
                  ISNULL(@EndBits, 0), @MinValue, @MaxValue, @IsSole, @JumpQty, @Mode, @ContainsChar, @FieldName,
                  @IsAllWriteMAC );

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
		--如果已有预置导入的数据，则不允许修改
		--if exists(select top 1 OrderSetItemId from OrderSetItem where OrderFieldSettingId=@I_ParentPKId)
		--begin
		--	set @I_ReturnMessage='ServerMessage:订单 ['+@OrderName+'] 已预置导入了数据，不允许修改!'
		--	return -1
		--end

		--获更新前的记录
        EXEC SysGetTableFieldsCombine
            @ModifyObject ,
            @I_PKId ,
            @FieldsValueOld OUTPUT;

        UPDATE  DIPOrderFieldSettingItem
        SET     FieldName = @FieldName, FewHex = @FewHex, Mode = @Mode, AllBits = @AllBits, PrefixBits = @PrefixBits,
                StartBits = @StartBits, EndBits = @EndBits, MinValue = @MinValue, MaxValue = @MaxValue, IsSole = @IsSole,
                JumpQty = @JumpQty, ContainsChar = @ContainsChar, ModifyDate = GETDATE(), IsAllWriteMac = @IsAllWriteMAC
        WHERE   DIPOrderFieldSettingItemId = @I_PKId;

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
