


-- =============================================
-- Author:		<OrBit Team:Joey>
-- Create date: <2009.4.25>
-- Description:	<删除MO表的数据>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[MODeleteData]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKid char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个Delete过程中实现.
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	declare @MOStatus char(1)
	declare @MOName nvarchar(50)
	Select @MOStatus=MOStatus,@MOName=MOName From MO 
	Where MOId=@I_PKId



    if @MOStatus='1' Or @MOStatus='2' Or @MOStatus='0'
    begin

		--获取删除前的记录	
  		declare @FieldsChanged nvarchar(max)
		EXEC	SysGetTableFieldsCombine 'mo',@I_PKId,@FieldsChanged output
		------------------表父子特别关系删除
        begin tran
                delete from MOItemLot where moid=@I_PKID Or(moid in(select moid from mo where parentmoid=@I_PKID))
				delete from moitem where moid=@I_PKID Or(moid in(select moid from mo where parentmoid=@I_PKID))
				delete from mo where (moid=@I_PKID) Or (ParentMOId=@I_PKId)

		Commit Tran

		--将所做的删除写入修改历史中
		EXEC	[dbo].[SysWriteInModifyHistory]
				@ObjectName = 'mo',
				@TablePKId = @I_PKId ,
				@ModifyType = 'Delete',
				@UserName = @I_OrBitUserName,
				@ModifyHistory =  @FieldsChanged
	end


    else
	begin
		if @MOName=''
			Set @I_ReturnMessage='Cann''t Delete MO Item,Cause this Item has been Executed!'

		if @MOName<>''
			Set @I_ReturnMessage='Cann''t Delete MO,Cause MO has been Executed!'

       return -1
	end
END




