-- =============================================
-- Author:		<Billy>
-- Create date: <2017-11-30>
-- Description:	<车输进厂报表>
-- =============================================
CREATE PROCEDURE [dbo].[CheQueryDoMethod]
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
@BeginDate datetime=null,    
@EndDate datetime =null

as
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

	        -- 读写数据库分开提示
	if CAST(SERVERPROPERTY('MachineName') as varchar)<>(select top 1 ParameterValue from SysParameter where ParameterName='[Report Server]')
	begin
		set @I_ReturnMessage='ServerMessage:当前为生产服务器，查询报表请转到报表服务器.'
		return -1
	end

	if ISNULL(@BeginDate,'')=''
	begin
		set @I_ReturnMessage='ServerMessage：必须输入起始日期！'
		return -1
	end
	if @I_Sender='CreaDateMethod'
	begin
		if ISNULL(@EndDate,'')=''
		begin
			select NAME,tel as 司机电话,CHECODE 车牌号,状态=case [STATUS] when 0 then '正在入厂' when 1 then '正在装车' when 2 then '厂外待候中' when 3 then '已离厂' end,
			CREATEDATE as 登记时间,INDATE as  入厂时间,OUTDATE  as  离厂时间,
			ISNULL(DATEDIFF(MINUTE,CREATEDATE,ISNULL(INDATE,getdate())),0) as 等待时间分钟,
			ISNULL(DATEDIFF(MINUTE,INDATE,ISNULL(OUTDATE,getdate())),0) as 装车时间分钟
			from che
			where CONVERT(nvarchar(10),ISNULL(CREATEDATE,''),112)=CONVERT(nvarchar(12),@BeginDate,112)
			order by CREATEDATE
		end
		else
		begin
			select NAME,tel as 司机电话,CHECODE 车牌号,状态=case [STATUS] when 0 then '正在入厂' when 1 then '正在装车' when 2 then '厂外待候中' when 3 then '已离厂' end,
			CREATEDATE as 登记时间,INDATE as  入厂时间,OUTDATE  as  离厂时间,
			ISNULL(DATEDIFF(MINUTE,CREATEDATE,ISNULL(INDATE,getdate())),0) as 等待时间分钟,
			ISNULL(DATEDIFF(MINUTE,INDATE,ISNULL(OUTDATE,getdate())),0) as 装车时间分钟
			from che
			where (CONVERT(nvarchar(10),ISNULL(CREATEDATE,''),112)>=CONVERT(nvarchar(12),@BeginDate,112))
			and (CONVERT(nvarchar(10),ISNULL(CREATEDATE,''),112)<=CONVERT(nvarchar(12),@EndDate,112))
			order by CREATEDATE
		end
		return 0
	end

	if @I_Sender='InDateMethod'
	begin
		if ISNULL(@EndDate,'')=''
		begin
			select NAME,tel as 司机电话,CHECODE 车牌号,状态=case [STATUS] when 0 then '正在入厂' when 1 then '正在装车' when 2 then '厂外待候中' when 3 then '已离厂' end,
			CREATEDATE as 登记时间,INDATE as  入厂时间,OUTDATE  as  离厂时间,
			ISNULL(DATEDIFF(MINUTE,CREATEDATE,ISNULL(INDATE,getdate())),0) as 等待时间分钟,
			ISNULL(DATEDIFF(MINUTE,INDATE,ISNULL(OUTDATE,getdate())),0) as 装车时间分钟
			from che
			where CONVERT(nvarchar(10),ISNULL(INDATE,''),112)=CONVERT(nvarchar(12),@BeginDate,112)
			order by CREATEDATE
		end
		else
		begin
			select NAME,tel as 司机电话,CHECODE 车牌号,状态=case [STATUS] when 0 then '正在入厂' when 1 then '正在装车' when 2 then '厂外待候中' when 3 then '已离厂' end,
			CREATEDATE as 登记时间,INDATE as  入厂时间,OUTDATE  as  离厂时间,
			ISNULL(DATEDIFF(MINUTE,CREATEDATE,ISNULL(INDATE,getdate())),0) as 等待时间分钟,
			ISNULL(DATEDIFF(MINUTE,INDATE,ISNULL(OUTDATE,getdate())),0) as 装车时间分钟
			from che
			where (CONVERT(nvarchar(10),ISNULL(INDATE,''),112)>=CONVERT(nvarchar(12),@BeginDate,112))
			and (CONVERT(nvarchar(10),ISNULL(INDATE,''),112)<=CONVERT(nvarchar(12),@EndDate,112))
			order by CREATEDATE
		end
		return 0
	end

	if @I_Sender='OutDateMethod'
	begin
		if ISNULL(@EndDate,'')=''
		begin
			select NAME,tel as 司机电话,CHECODE 车牌号,状态=case [STATUS] when 0 then '正在入厂' when 1 then '正在装车' when 2 then '厂外待候中' when 3 then '已离厂' end,
			CREATEDATE as 登记时间,INDATE as  入厂时间,OUTDATE  as  离厂时间,
			ISNULL(DATEDIFF(MINUTE,CREATEDATE,ISNULL(INDATE,getdate())),0) as 等待时间分钟,
			ISNULL(DATEDIFF(MINUTE,INDATE,ISNULL(OUTDATE,getdate())),0) as 装车时间分钟
			from che
			where CONVERT(nvarchar(10),ISNULL(OUTDATE,''),112)=CONVERT(nvarchar(12),@BeginDate,112)
			order by CREATEDATE
		end
		else
		begin
			select NAME,tel as 司机电话,CHECODE 车牌号,状态=case [STATUS] when 0 then '正在入厂' when 1 then '正在装车' when 2 then '厂外待候中' when 3 then '已离厂' end,
			CREATEDATE as 登记时间,INDATE as  入厂时间,OUTDATE  as  离厂时间,
			ISNULL(DATEDIFF(MINUTE,CREATEDATE,ISNULL(INDATE,getdate())),0) as 等待时间分钟,
			ISNULL(DATEDIFF(MINUTE,INDATE,ISNULL(OUTDATE,getdate())),0) as 装车时间分钟
			from che
			where (CONVERT(nvarchar(10),ISNULL(OUTDATE,''),112)>=CONVERT(nvarchar(12),@BeginDate,112))
			and (CONVERT(nvarchar(10),ISNULL(OUTDATE,''),112)<=CONVERT(nvarchar(12),@EndDate,112))
			order by CREATEDATE
		end
		return 0
	end


end
