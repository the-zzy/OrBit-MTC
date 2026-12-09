
-- =============================================
-- Author:		<Orbit Team Andraw>
-- Create date: <2016.05.05>
-- Description:	包装外箱标签打印—执行打印
-- =============================================
CREATE PROCEDURE  [dbo].[Txn_OnLineBoxLabelPrint]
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
@I_Parameter nvarchar(100)=''	,--插件参数

 --以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.

@LabelName nvarchar(50)='',
@LabelFile nvarchar(100)='',
@Operator nvarchar(50)='',
@IsPrint int=0                 --是否打印
--@PrintCopies int=0               --打印份数

AS
BEGIN
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	

	declare @LabelId char(12)
	declare @sql nvarchar(4000)
	declare @Name nvarchar(50)
	declare @value nvarchar(50)
	declare @i int
	declare @count int
	declare @Sequence int
	declare @NextParameterName nvarchar(50)
	declare @j int

	set @I_ExceptionFieldName='LotSN'
	set @LabelId =''
	set @sql='SELECT '
	set @i=1
	set @Name=''
	set @value=''
	set @count=0
	set @Sequence=0
	set @NextParameterName=''
	set @j=0



	--不打印标签
	if @IsPrint=0 
	begin
		select '' as NoPrint
		
		return 0 
	end	
	
	

	select @LabelId=LabelId from Label where LabelName=@LabelName

	----获取下一项
	--select top 1 @NextParameterName=ParameterName,@Sequence=Sequence from LabelItem where LabelId=@LabelId order by Sequence

	select CustomPrintTempId,ParameterName,ParameterValue,CreateDate
	into #Temp 
	from CustomPrintTemp 
	where LabelId=@LabelId and Operator=@Operator and UserId=@I_OrBitUserId

	--删除临时表数据
	begin tran
		delete CustomPrintTemp where LabelId=@LabelId and Operator=@Operator and UserId=@I_OrBitUserId
	commit tran

	select @count=COUNT(CustomPrintTempId) from #Temp


	while @i<=@count and LEN(@sql)<4000
	begin
		set @Name=''
		set @value=''

		select top 1 @Name=ParameterName,@value=ParameterValue from #Temp 
		where CustomPrintTempId not in (select top (@i-1) CustomPrintTempId from #Temp order by CreateDate)
		order by CreateDate

		if @i=1
			set @sql=@sql+' '''+@value+''' AS '+@Name+' '
		else
			set @sql=@sql+' , '''+@value+''' AS '+@Name+' '
						
		set @i=@i+1

	end


	--执行语句 打印
		exec(@sql)
	
	set @I_ReturnMessage='ServerMessage:标签打印成功!'
	select 'Boxok.jpg' as WarnImage
	return 0
END
