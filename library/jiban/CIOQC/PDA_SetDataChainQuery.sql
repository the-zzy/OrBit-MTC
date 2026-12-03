


-- =============================================
-- Author：		<amtc mhy >
-- Create date： <2017.09.19>
-- Description：	PDA送货接定义
-- =============================================
CREATE PROCEDURE  [dbo].[PDA_SetDataChainQuery]
@I_Sender nvarchar(200)='', --客户端执行按钮
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_ExceptionFieldName nvarchar(100)='' output, --向客户端报告引起冲突的字段
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKid char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)='',		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
@lotsn  nvarchar(100)=''

AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
   ---查询送货批号信息
   set @lotsn = rtrim(ltrim(@lotsn))
   declare @msg nvarchar(max)
   declare @returnmsg nvarchar(max)
   declare @lotid     nvarchar(12)
   declare @enter     nvarchar(max)
   set @enter = ''
   declare @temptable table(
       msg   nvarchar(max)
	)
	set @returnmsg =''
	
	select @LOTID = LOTID FROM lot with (nolock) where lotsn = @lotsn


	--set @I_ReturnMessage= 'ServerMessage:' +   @lotsn  + @lotid -- @returnmsg
	--set @I_ExceptionFieldName='lotsn'
	--return 0
	
	declare mycursor  cursor for
     select '['+ rtrim(convert(char,a.CreateDate,23)) + ' = ' + rtrim(c.SpecificationName) + ']'  from datachain a
			  left join specificationroot c on(c.DefaultSpecificationId = a.SpecificationId)
			   where  a.lotid = @lotid order by convert(char,a.CreateDate,23) desc
    open mycursor
	fetch next from mycursor into @msg
	while  @@fetch_status=0 
	begin
	   set @returnmsg = rtrim(@returnmsg)  + '    ' + rtrim(@msg) 
	   fetch next from mycursor into @msg
	end         

	 select '' as lotsn
	set @I_ReturnMessage= 'ServerMessage:' + @lotsn + ':' +   @returnmsg
	set @I_ExceptionFieldName='lotsn'
	return 0

END


--delete from vendordeliveryresitem











