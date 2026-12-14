-- =============================================
-- Author:		<Andraw>
-- Create date: <2016.0.12>
-- Description:	删除OrderFieldSettingItem表的数据
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[OrderFieldSettingItemAVSaveData]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_IsNewRow bit = 0 output,				--向客户端报告是否是新行
@I_ExceptionFieldName nvarchar(100)='' output, --向客户端报告引起冲突的字段
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) = '',				--主键
@I_SourcePKId char(12)='',			--执行拷贝时传入的源主键  
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)='',		--插件参数
--以上变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。

--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
--提示：以下是用户变量定义段，如有用户变量定义段，请将上面@I_Parameter nvarchar(100)=''后面加上,号！

@FieldSettingId char(12)='',
@FieldName nvarchar(20)='',
@IsSole  bit=0,                --是否唯一
@FewHex  varchar(10)='',                --几进制
@AllBits  int=0,               --总位数
@PrefixBits  varchar(50)='',   --头几位
@StartBits int=0,              --起始位
@EndBits int=0,                --结束位
@MinValue varchar(30)='',      --最小值
@MaxValue varchar(30)='',      --最大值
@MOdifyDate datetime=null,
@ModelName nvarchar(50)='',
@ContainsChar nvarchar(50)='',
@JumpQty int=0,
@IsContinuous bit=0,
@IsPreset char(1)='',
@PackField bit=0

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
	set @ModifyObject='OrderFieldSettingItem'   --这里必须要是当前操作的表名
	set @ModifyType =''

	declare @ModelSettingId char(12)

	set @ModelSettingId=''

	set @PrefixBits=RTRIM(LTRIM(@PrefixBits))
	set @MinValue=RTRIM(LTRIM(@MinValue))
	set @MaxValue=RTRIM(LTRIM(@MaxValue))

	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end

	if exists(select top 1 OrderFieldSettingId from OrderFieldSetting where IsLock=1 and OrderFieldSettingId=@I_ParentPKId)
	begin
		set @I_ReturnMessage='ServerMessage:此订单已被锁定，不允许新建、修改!'
		return -1
	end

	select @ModelSettingId=ModelSettingId from OrderFieldSetting where OrderFieldSettingId=@I_ParentPKId

	if exists(select OrderFieldSettingItemId from OrderFieldSettingItem
		where (OrderFieldSettingId=@I_ParentPKId and FieldSettingId=@FieldSettingId) and OrderFieldSettingItemId != @I_PKId)		
	begin
		set @I_ReturnMessage='ServerMessage:字段 ['+@FieldName+'] 不允许重复设置!'
		set @I_ExceptionFieldName='FieldName'
		return -1
	end

	--如果字段设置表的IsSole设置为真,则订单字段设置明细的IsSole必须为真
	if exists(select 1 from dbo.FieldSetting where FieldSettingId=@FieldSettingId and IsSole=1)
		set @IsSole=1

	--如果为主批号，则默认设置为唯一
	if exists(select 1 from ModelFieldSetting where ModelSettingId=@ModelSettingId and FieldSettingId=@FieldSettingId and IsMainSN=1)
		set @IsSole=1

	if @FewHex not in ('0','10','16','36')
	begin
		set @I_ReturnMessage='ServerMessage:目前只支持 10 进制、16进制、36进制的数据检查!'
		set @I_ExceptionFieldName='FewHex'
		return -1
	end

	if ISNULL(@MinValue,'')<>'' and @StartBits>0 and @EndBits>0
	begin
		if @EndBits-@StartBits+1<>LEN(@MinValue)
		begin
			set @I_ReturnMessage='ServerMessage:起始位 ['+CAST(@StartBits as varchar)+'] 与结束位 ['+CAST(@EndBits as varchar)+'] 设置有误!'
			set @I_ExceptionFieldName='StartBits'
			return -1
		end
	end

	if ISNULL(@MaxValue,'')<>'' and @StartBits>0 and @EndBits>0
	begin
		if @EndBits-@StartBits+1<>LEN(@MaxValue)
		begin
			set @I_ReturnMessage='ServerMessage:起始位 ['+CAST(@StartBits as varchar)+'] 与结束位 ['+CAST(@EndBits as varchar)+'] 设置有误!'
			set @I_ExceptionFieldName='StartBits'
			return -1
		end
	end

	if LEN(@MinValue)>@AllBits
	begin
		set @I_ReturnMessage='ServerMessage:最小值 ['+@MinValue+'] 长度不允许大于总位数!'
		set @I_ExceptionFieldName='MinValue'
		return -1
	end

	if LEN(@MaxValue)>@AllBits
	begin
		set @I_ReturnMessage='ServerMessage:最大值 ['+@MaxValue+'] 长度不允许大于总位数!'
		set @I_ExceptionFieldName='MaxValue'
		return -1
	end

	--是否重复设置连号字段
	if exists(select 1 from OrderFieldSettingItem where OrderFieldSettingId=@I_ParentPKId and OrderFieldSettingItemId<>@I_PKId and IsContinuous=1)
	begin
		set @I_ReturnMessage='ServerMessage:已设置了连号字段，不允许重复设置!'
		return -1
	end

	--只有唯一性字段，才允许设置为装箱字段
	if @PackField=1 and @IsSole=0
	begin
		set @I_ReturnMessage='ServerMessage:非唯一性字段，不允许设置为装箱字段!'
		return -1
	end

    if not exists(SELECT OrderFieldSettingItemId FROM OrderFieldSettingItem WHERE OrderFieldSettingItemId=@I_PKId)
	begin
		set @IsSole=1

		Insert into OrderFieldSettingItem(
				 OrderFieldSettingItemId,
				 OrderFieldSettingId,
				 FewHex,
				 AllBits,
				 PrefixBits,
				 StartBits,
				 EndBits,
				 MinValue,
				 MaxValue,
				 IsSole,
				 JumpQty,
				 IsContinuous,
				 PackField,
				 ContainsChar,
				 Mode,
				 FieldSettingId
			)Values(
				 @I_PKId,
				 @I_ParentPKId,
				 @FewHex,
				 ISNULL(@AllBits,0),
				 @PrefixBits,
				 ISNULL(@StartBits,0),
				 ISNULL(@EndBits,0),
				 @MinValue,
				 @MaxValue,
				 @IsSole,
				 @JumpQty,
				 @IsContinuous,
				 @PackField,
				 @ContainsChar,
				 @IsPreset,
				 @FieldSettingId)

		set @I_IsNewRow=1		
		set @ModifyType='Insert'
		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output

	end
    else
	begin
		--如果已有预置导入的数据，则不允许修改
		--if exists(select top 1 OrderSetItemId from OrderSetItem where OrderFieldSettingId=@I_ParentPKId)
		--begin
		--	set @I_ReturnMessage='ServerMessage:订单 ['+@OrderName+'] 已预置导入了数据，不允许修改!'
		--	return -1
		--end

		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output

		Update OrderFieldSettingItem set 
			FieldSettingId=@FieldSettingId,
			FewHex=@FewHex,
			AllBits=ISNULL(@AllBits,0),
			PrefixBits=@PrefixBits,
			StartBits=ISNULL(@StartBits,0),
			EndBits=ISNULL(@EndBits,0),
			MinValue=@MinValue,
			MaxValue=@MaxValue,
			IsSole=@IsSole,
			JumpQty=@JumpQty,
			IsContinuous=@IsContinuous,
			PackField=@PackField,
			ContainsChar=@ContainsChar,
			Mode=@IsPreset,
			ModifyDate=GETDATE()
		WHERE OrderFieldSettingItemId=@I_PKId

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