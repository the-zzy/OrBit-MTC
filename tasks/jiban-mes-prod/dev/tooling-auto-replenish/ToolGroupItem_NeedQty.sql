-- ============================================================
-- 需求5：套模、工装数量自动补充及申请 —— 改动 1
-- 目标：工具类别组（TOGUP → ToolGroupItem 子页签）下，每种工装类型增加「数量」
-- 库：基板 MES 正式 jiban-mes-prod
--
-- 改了什么：
--   1) 物理表 dbo.ToolGroupItem 加列 NeedQty INT NOT NULL DEFAULT 1（存量 31 行自动为 1）
--   2) dbo.ToolGroupItemSaveData  加参数 @NeedQty 并写入
--   3) dbo.ToolGroupItemMainView  SELECT 出 NeedQty
--   4) dbo.ToolGroupItemTreeView  单行刷新分支补 a.NeedQty
--   5) 元数据字段组 MFG1000002M2 加字段 NeedQty（显示、可编辑）
--   6) SysText 加文案 NeedQty = 数量
--
-- 回滚：同目录 ToolGroupItem*.rollback.sql 是改动前的过程定义
-- ============================================================

-- ---------- 1) 物理表加列 ----------
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID(N'dbo.ToolGroupItem') AND name = N'NeedQty')
BEGIN
    ALTER TABLE [dbo].[ToolGroupItem]
        ADD [NeedQty] INT NOT NULL CONSTRAINT [DF_ToolGroupItem_NeedQty] DEFAULT 1;
    PRINT N'>> ToolGroupItem.NeedQty 已加列';
END
ELSE
BEGIN
    PRINT N'>> ToolGroupItem.NeedQty 已存在，跳过加列';
END
GO

-- ---------- 2) SaveData ----------
IF OBJECT_ID(N'dbo.ToolGroupItemSaveData', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.ToolGroupItemSaveData AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[ToolGroupItemSaveData]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_IsNewRow bit = 0 output,				--向客户端报告是否是新行
@I_ExceptionFieldName nvarchar(100)='' output, --向客户端报告引起冲突的字段
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) = '',				--主键
@I_SourcePKId char(12)='',			--执行拷贝时传入的源主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)='',		--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！
@ToolGroupId  varchar(12)='',
@ToolTypeid  varchar(12)='',
@NeedQty     int=0,
@UserCodeName NVARCHAR(100)='',
@UserCodeDescription NVARCHAR(200)=''


--用户变量结束
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行SaveData,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解SaveData过程如何编写，请参考我们提供的示例_SampleProjectSaveData

	declare @ModifyObject nvarchar(50)
	declare @ModifyType nvarchar(20)
	declare	@return_value int
	declare @S_ReturnMessage nvarchar(100)

	declare @FieldsValueOld nvarchar(max)
	declare @FieldsValueNew nvarchar(max)
	declare @FieldsChanged nvarchar(max)

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='ToolGroupItem'   --这里必须要是当前操作的表名
	set @ModifyType =''

	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	--各种规则检查段开始
	--判断是否有命名冲突
	-- if exists(select XXXXId from XXXX
	--	where XXXXName=@XXXXName and XXXId  != @I_PKId)
	--	begin
	--		set @I_ReturnMessage='NamingConflicts'
	--		set @I_ExceptionFieldName='XXXName'
	--		return -1
	--	end

    if not exists(SELECT ToolGroupItemId FROM ToolGroupItem WHERE ToolGroupItemId=@I_PKId)
		begin
		Insert into ToolGroupItem(
			 ToolGroupId,
			 ToolTypeid,
			 NeedQty,
			 ToolGroupItemID
      )Values(
			 @I_ParentPKId,
			 @ToolTypeid,
			 @NeedQty,
			 @I_PKId)

			set @I_IsNewRow=1
			set @ModifyType='Insert'
			--获取刚刚插入的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

		end
        else
		begin
			--获更新前的记录
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

			Update ToolGroupItem set
			    ToolGroupId=@I_ParentPKId,
			    ToolTypeid=@ToolTypeid,
			    NeedQty=@NeedQty WHERE ToolGroupItemId=@I_PKId

			set @ModifyType='Update'
			--获更新后的记录,并进行比较
			EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
			EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT

		end

    	--最后将所做的修改入修改历史中
    	if @FieldsChanged<>''
		EXEC	[dbo].[SysWriteInModifyHistory]
			@ObjectName = @ModifyObject,
			@TablePKId = @I_PKId ,
			@ModifyType = @ModifyType,
			@UserName = @I_OrBitUserName,
			@ModifyHistory =  @FieldsChanged

	return 0

END
GO

-- ---------- 3) MainView ----------
IF OBJECT_ID(N'dbo.ToolGroupItemMainView', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.ToolGroupItemMainView AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[ToolGroupItemMainView]
@I_PKId char(12) =''				--主键
--以上变量为系统服务固定接口参数，必须在每一个MainView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行MainView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解MainView过程如何编写，请参考我们提供的示例_SampleProjectMainView

			SELECT
                a.ToolGroupId,
                a.ToolTypeid,
                a.NeedQty,
                b.UserCodeName,b.UserCodeDescription

			FROM        ToolGroupItem a
			    INNER JOIN dbo.UserCode b ON b.UserCodeId = a.tooltypeid
			where ToolGroupItemId=@I_PKId
			return 0

END
GO

-- ---------- 4) TreeView ----------
IF OBJECT_ID(N'dbo.ToolGroupItemTreeView', N'P') IS NULL
    EXEC (N'CREATE PROCEDURE dbo.ToolGroupItemTreeView AS BEGIN SET NOCOUNT ON; SELECT N'''' AS value; END');
GO

ALTER PROCEDURE [dbo].[ToolGroupItemTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个TreeView过程中实现.
AS
BEGIN
	-- This Stored Procedure is created by OrBit-MetaObject engine
	SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView

	if @I_PKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		SELECT     *
		FROM        ToolGroupItem
		where ToolGroupItemId=@I_PKId
		return 0
	end
	if @I_ParentPKId<>''  --当SaveData执行完成后刷新单行时执行
	begin
		SELECT     a.ToolGroupItemid,a.NeedQty,b.UserCodeName,b.UserCodeDescription
		FROM        ToolGroupItem a
		   INNER JOIN dbo.UserCode b ON b.UserCodeId = a.toolTypeid
		where a.ToolGroupId=@I_ParentPKId
		return 0
	end

	--向前台返回所有的数据时执行
	SELECT     *
	FROM        ToolGroupItem
	return 0
END
GO

-- ---------- 5) 元数据字段组加字段 ----------
DECLARE @pid CHAR(12);
EXEC dbo.SysGetObjectPKId @ObjectName = N'SysMetadataField', @PKID = @pid OUTPUT;

IF NOT EXISTS (
    SELECT 1 FROM dbo.SysMetadataField WITH(NOLOCK)
    WHERE MetadataFieldGroupId = 'MFG1000002M2' AND FieldName = N'NeedQty'
)
BEGIN
    INSERT INTO dbo.SysMetadataField
    (
        MetadataFieldId, MetadataFieldGroupId, FieldName, IsValueListUsage, ControlLine,
        ValueList, ValueListFilterField, IsReadOnly, IsValidation, IsHidden, IsMustInput,
        IsMustBeUpper, IsPassword, IsPicture, IsSplitLine, DecimalDefine, IsShowTime,
        IsOpenFile, MustValueMoreThan, MustValueLessThan, MustLengthMoreThan,
        MustLengthLessThan, MustIncludedChar, RegularExpression, AccessCode, CreateDate, Protected
    )
    VALUES
    (
        @pid, 'MFG1000002M2', N'NeedQty', 0, 0,
        N'', N'', 0, 0, 0, 0,
        0, 0, 0, 0, '0.0', 0,
        0, NULL, NULL, NULL,
        NULL, N'', N'', N'', GETDATE(), 0
    );
    PRINT N'>> 元数据字段 NeedQty 已新增';
END
ELSE
BEGIN
    PRINT N'>> 元数据字段 NeedQty 已存在，跳过';
END
GO

-- ---------- 6) SysText 文案 ----------
IF NOT EXISTS (
    SELECT 1 FROM dbo.SysText WITH(NOLOCK)
    WHERE TextOwner = N'[Public Text]' AND TextModule = N'NeedQty'
)
BEGIN
    EXEC dbo.SysTextSaveModuleValue
        @TextModule = N'NeedQty', @Text1 = N'NeedQty', @Text2 = N'数量',
        @Text3 = N'', @Text4 = N'', @Text5 = N'', @Text6 = N'', @Text7 = N'', @Text8 = N'';
    PRINT N'>> SysText NeedQty=数量 已新增';
END
ELSE
BEGIN
    PRINT N'>> SysText NeedQty 已存在，跳过';
END
GO

-- ---------- 自检 ----------
SELECT 'column' AS Item, RTRIM(c.name) AS Name, ty.name AS TypeName, c.max_length AS MaxLen
FROM sys.columns c
INNER JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE c.object_id = OBJECT_ID(N'dbo.ToolGroupItem') AND c.name = N'NeedQty';

SELECT 'metadata_field' AS Item, RTRIM(FieldName) AS Name, MetadataFieldGroupId AS GrpId,
       IsHidden, IsReadOnly, ControlLine
FROM dbo.SysMetadataField WITH(NOLOCK)
WHERE MetadataFieldGroupId = 'MFG1000002M2' AND FieldName = N'NeedQty';

SELECT 'data' AS Item, COUNT(*) AS RowCnt, SUM(NeedQty) AS SumNeedQty, MIN(NeedQty) AS MinNeedQty
FROM dbo.ToolGroupItem WITH(NOLOCK);
GO
