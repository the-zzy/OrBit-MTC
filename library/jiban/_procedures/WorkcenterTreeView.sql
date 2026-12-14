-- =============================================
-- Author:		<OrBit Team：Joey>
-- Create date: <2009.4.21>
-- Description:	<获取Workcenter的导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[WorkcenterTreeView]
@I_PlugInCommand varchar(5)='',			--插件命令
@I_OrBitUserId char(12)='',				--用户ID
@I_OrBitUserName nvarchar(100)='',		--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',		--资源名
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_PKId char(12)='',					--主键
@I_ParentPKId char(12)='',				--用于过滤的上级主键
@I_Parameter nvarchar(100)=''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。>
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	--获取登陆用户的工厂和部门
	declare @FactoryId char(12),@DivisionId char(12)
	Select @FactoryId=FactoryId,@DivisionId=DivisionId from SysUser  where UserId=@I_OrBitUserId

	if @I_PKId<>''
	begin
	    SELECT WorkcenterId,WorkcenterName,WorkcenterDescription,IIF(IsClosed=1,'关闭扣数','') as isclosed,
			CASE when isnull(Servicefrom,'') <> '' and isnull(Serviceto,'') ='' then '产线保养中' 
			WHEN isnull(Servicefrom,'') = '' then '正常运行' end  as '运行状态',IIF(CloseClear=1,'关闭','') as '关闭钢网',division.DivisionName
		FROM dbo.Workcenter
		    LEFT JOIN dbo.Division ON Division.DivisionId = workcenter.divisionid
		WHERE WorkcenterId = @I_PKId   AND workcenter.IsActivity = 1 ORDER BY WorkcenterName

		return 0
	END
    IF @I_OrBitUserName IN  ('ck1072','1003153')
	BEGIN  
		SELECT
			Workcenter.WorkcenterId ,
			Workcenter.WorkcenterName ,
			Workcenter.WorkcenterDescription ,
			Division.DivisionName,		
			Workcenter.WorkcenterCode,
			case
			when isnull (Servicefrom, '') <> '' AND isnull (Serviceto, '') = '' then '产线保养中'
			WHEN isnull (Servicefrom, '') = '' then '正常运行'
			end                           as '运行状态' ,
			IIF(IsClosed = 1, '关闭扣数', '') as isclosed ,
			IIF(CloseClear = 1, '关闭', '') as '关闭钢网' ,		
			Factory.FactoryName,
			Workcenter.CreateDate
		FROM dbo.Workcenter
		left join Factory on Factory.FactoryId = Workcenter.FactoryId
		LEFT JOIN Division ON Division.DivisionId = Workcenter.Divisionid
		left join Site on Site.SiteId = Workcenter.SiteId
		where  Workcenter.IsActivity = 1
		--and Workcenter.FactoryId = @FactoryId
		--and Workcenter.DivisionId = @DivisionId
		ORDER BY WorkcenterName
	END 
	ELSE
     

	SELECT
		Workcenter.WorkcenterId ,
		Workcenter.WorkcenterName ,
		Workcenter.WorkcenterDescription ,
		Division.DivisionName,		
		Workcenter.WorkcenterCode,
		case
		when isnull (Servicefrom, '') <> '' AND isnull (Serviceto, '') = '' then '产线保养中'
		WHEN isnull (Servicefrom, '') = '' then '正常运行'
		end                           as '运行状态' ,
		IIF(IsClosed = 1, '关闭扣数', '') as isclosed ,
		IIF(CloseClear = 1, '关闭', '') as '关闭钢网' ,		
		Factory.FactoryName,
		Workcenter.CreateDate
	FROM dbo.Workcenter
	left join Factory on Factory.FactoryId = Workcenter.FactoryId
	LEFT JOIN Division ON Division.DivisionId = Workcenter.Divisionid
	left join Site on Site.SiteId = Workcenter.SiteId
	where
		Workcenter.ProductStoreType = '0'
	AND Workcenter.IsActivity = 1
	--and Workcenter.FactoryId = @FactoryId
	--and Workcenter.DivisionId = @DivisionId
	ORDER BY WorkcenterName

	return 0
END

