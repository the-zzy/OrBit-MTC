





-- =============================================
-- Author:		<OrBit Team >
-- Create date: <2008.8.8>
-- Description:	保存_SampleProjectMember，支持Insert以
-- 及Update以及规则检查
-- =============================================
CREATE PROCEDURE[dbo].[_SampleProjectMemberSaveData] 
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
--以上12个变量为服务固定接口参数，必须在每一个Save过程中实现。

--以下参与必须与该元对象数据在MetadataField表中提供的字段一一对应。
--警告:	以下变量请一定要赋以默认值，否则前台程序会报错
--提示：元数据在MetadataField表中提供的所有字段必须全部包含在Save过程中
--      否则会导致因在更新时为参数不找到出前台程序报错。>
@MemberName nvarchar(50)='',
@MembeSex char(1)='',
@JobDescription nvarchar(max)=''


AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	

	SET NOCOUNT ON;
		--初始化一些变量

	declare @ModifyObject nvarchar(50)
	declare @ModifyType nvarchar(20)
	--declare	@return_value int
	declare @S_ReturnMessage nvarchar(100)
	declare @FieldsValueOld nvarchar(max)
	declare @FieldsValueNew nvarchar(max)
	declare @FieldsChanged nvarchar(max)

	set @I_ReturnMessage=''
	set @I_IsNewRow = 0
	set @I_ExceptionFieldName=''
	set @ModifyObject='_SampleProjectMember'   --这里必须要是当前操作的表名
	set @ModifyType =''
	
	--没有申请到主键就退出
	if ltrim(@I_PKId)=''
	begin
		set @I_ReturnMessage='No PKId applied'
		return -1
	end


--		Debug示例
--		set @I_ReturnMessage='Debug:' + @I_PKid +@I_ParentPKId
--		return -1

	--各种规则检查段开始
	--判断是否有命名冲突
	if exists(select SampleProjectMemberId from _SampleProjectMember 
		where MemberName=@MemberName and SampleProjectMemberId  != @I_PKId)		
		begin
			set @I_ReturnMessage='NamingConflicts'
			set @I_ExceptionFieldName='MemberName'
			return -1
		end
	if @MembeSex<>'F' and @MembeSex<>'M'
		begin
				set @I_ReturnMessage='Sex must be M or F'
				set @I_ExceptionFieldName='MembeSex'
				return -1
		end
	--判断是否是新增的记录
	if not exists(select SampleProjectMemberId from _SampleProjectMember
		 where SampleProjectMemberId = @I_PKId)
	begin		

		--新增
		--执行主表的Insert
		Insert into _SampleProjectMember (
				SampleProjectMemberId,
				MemberName,
				MembeSex,
				JobDescription
				) 
				values(
				@I_PKId,
				@MemberName,
				@MembeSex,
				@JobDescription
				)
		set @I_IsNewRow=1		
		set @ModifyType='Insert'

		--获取刚刚插入的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsChanged output
		

	end
    else
	begin

--	--检查记录是否受到保护
--		declare @Protected bit	
--		select @Protected=Protected from _SampleProjectMember 
--			where ObjectId = @I_PKId 
--		if @Protected=1
--		begin
--			set @I_ReturnMessage='Data has been protected'			
--			return -1
--		end

		--更新

		--获更新前的记录
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueOld output
		update _SampleProjectMember set
				MemberName=@MemberName,
				MembeSex=@MembeSex,
				JobDescription=@JobDescription
				where
				SampleProjectMemberId = @I_PKId 

		 set @ModifyType='Update'

		--获更新后的记录,并进行比较
		EXEC	SysGetTableFieldsCombine @ModifyObject,@I_PKId,@FieldsValueNew output
		EXEC	SysGetTableFieldsCompare @FieldsValueOld,@FieldsValueNew,@FieldsChanged OUTPUT
		
	end

    	--最后将所做的修改写入修改历史中
		if @FieldsChanged<>''
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = @ModifyObject,
				@TablePKId = @I_PKId ,
				@ModifyType = @ModifyType,
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged


	return 0
END






