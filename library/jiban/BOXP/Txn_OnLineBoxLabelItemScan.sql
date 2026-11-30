
-- =============================================
-- Author:		<Orbit Team Andraw>
-- Create date: <2016.05.05>
-- Description:	包装外箱标签打印—扫描明细
 
-- =============================================
CREATE PROCEDURE  [dbo].[Txn_OnLineBoxLabelItemScan]
@I_Sender nvarchar(200)='', --客户端执行按钮
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_ExceptionFieldName nvarchar(100)='' output, --向客户端报告引起冲突的字段
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKid char(12) ='',				--主键
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(max)='',  		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
 
@LabelName nvarchar(50)='',
@LabelFile nvarchar(100)='',
@Operator nvarchar(50)='',
@NextParameterName nvarchar(50)='',
@Sequence int=0,
@LotSN nvarchar(50)=''

AS
BEGIN
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	declare @return_value int
	declare @LabelId char(12)
	declare @WorkcenterId char(12)
	declare @WorkcenterName nvarchar(50)
	declare @CustomPrintTempId char(12)
	declare @ParameterName nvarchar(50)
	declare @PrintCount int
	declare @ScanCount int

	set @return_value=-1
	set @I_ExceptionFieldName='LotSN'
	set @LabelId=''
	set @WorkcenterId=''
	set @CustomPrintTempId=''
	set @ParameterName=''
	set @PrintCount=0
	set @ScanCount=0

	--获取线别ID
	select @WorkcenterId=WorkcenterId from Resource where ResourceId=@I_ResourceId

	if ISNULL(@WorkcenterId,'')=''
	begin
		select '' as Info
		select '' as LabelName,'' as LabelFile,'' as Operator,'' as LotSN

		set @I_ReturnMessage='ServerMessage:用户 ['+@I_OrBitUserName+'] 未维护线别!'
		return -1
	end

	select @WorkcenterName=WorkcenterName from Workcenter where WorkcenterId=@WorkcenterId

	if ISNULL(@LabelName,'')='' or ISNULL(@LabelFile,'')=''
	begin
		select '' as Info
		select '' as LabelName,'' as LabelFile,'' as Operator,'' as LotSN

		set @I_ReturnMessage='ServerMessage:请选择有效的标签模板!'
		return -1
	end

	--检查标签模板是否存在
	if not exists(select LabelId from Label where LabelName=@LabelName)
	begin
		select '' as Info
		select '' as LabelName,'' as LabelFile,'' as Operator,'' as LotSN

		set @I_ReturnMessage='ServerMessage:标签模板 ['+@LabelName+'] 不存在!'
		return -1
	end

	--检查操作员是否存在
	if not exists(select top 1 PersonInfoId from PersonInfo where PersonNumber=@Operator and IsActivity=1)
	begin
		select '' as Info
		select '' as Operator,'' as LotSN

		set @I_ReturnMessage='ServerMessage:操作员 ['+@Operator+'] 不存在或已离职!'
		return -1
	end

	--获取标签明细
	select @LabelId=LabelId from Label where LabelName=@LabelName

	--检查LotSN是否已采集
	if exists(select top 1 CustomPrintTempId from CustomPrintTemp where ParameterValue=@LotSN and UserId=@I_OrBitUserId)
	begin
		--获取返回网格明细
		select 
			LabelItem.ParameterName,
			LabelItem.ParameterDesc, 
			CustomPrintTemp.ParameterValue
		from LabelItem
		left join CustomPrintTemp on CustomPrintTemp.LabelId=LabelItem.LabelId and CustomPrintTemp.ParameterName=LabelItem.ParameterName 
			and CustomPrintTemp.UserId=@I_OrBitUserId and CustomPrintTemp.Operator=@Operator
		where LabelItem.LabelId=@LabelId 

		select '' as LotSN	--,'Boxerror.jpg' as WarnImage

		set @I_ReturnMessage='ServerMessage:LotSN ['+@LotSN+'] 已扫描!'

		return -1
	end

	--写入记录


	exec SysGetObjectPKId '','CustomPrintTemp',@CustomPrintTempId output
	insert into CustomPrintTemp(
			CustomPrintTempId,
			LabelId,
			ParameterName,
			ParameterValue,
			Operator,
			WorkcenterId,
			ResourceId,
			UserId
			)
		values(
			@CustomPrintTempId,
			@LabelId,
			@NextParameterName,
			@LotSN,
			@Operator,
			@WorkcenterId,
			@I_ResourceId,
			@I_OrBitUserId
			)


	--需要扫描参数数量
	select @PrintCount=ISNULL(COUNT(LabelItemId),0) from LabelItem where LabelId=@LabelId
	--已扫描参数数量
	select @ScanCount=ISNULL(COUNT(CustomPrintTempId),0) from CustomPrintTemp where LabelId=@LabelId and Operator=@Operator and UserId=@I_OrBitUserId
	--是否已扫描完成
	if @PrintCount=@ScanCount and @ScanCount>0
	begin
		--获取第一项参数
		select top 1 @NextParameterName=ParameterName,@Sequence=Sequence from LabelItem where LabelId=@LabelId order by Sequence

		--返回界面数据
		select 
			LabelItem.ParameterName,
			LabelItem.ParameterDesc, 
			''  as ParameterValue
		from LabelItem
		where LabelItem.LabelId=@LabelId 

		select @NextParameterName as NextParameterName,@Sequence as Sequence,'' as LotSN,'1' as IsPrint

		set @I_ReturnMessage='ServerMessage:请继续扫描!'
		return 0
	end

	--获取下一项（获取没有扫描的下一项）
	select top 1 @NextParameterName=ParameterName,@Sequence=Sequence from LabelItem 
	where LabelId=@LabelId and ParameterName<>@NextParameterName and Sequence>@Sequence
	order by Sequence

	--返回界面数据
	--当前工位扫描的信息
	select 
	    CustomPrintTemp.CustomPrintTempId,
		LabelItem.ParameterName,
		LabelItem.ParameterDesc, 
		CustomPrintTemp.ParameterValue
	--into #Temp 
	from LabelItem
	left join CustomPrintTemp on CustomPrintTemp.LabelId=LabelItem.LabelId and CustomPrintTemp.ParameterName=LabelItem.ParameterName 
		and CustomPrintTemp.UserId=@I_OrBitUserId and CustomPrintTemp.Operator=@Operator
	where LabelItem.LabelId=@LabelId 
	--按照时间顺序排序
	--select CustomPrintTempId,ParameterName,ParameterDesc,ParameterValue from #Temp order by Createdate 

	select @NextParameterName as NextParameterName,@Sequence as Sequence,'' as LotSN ,'0' as IsPrint

	set @I_ReturnMessage='ServerMessage:请继续扫描!'

	return 0

END
 

