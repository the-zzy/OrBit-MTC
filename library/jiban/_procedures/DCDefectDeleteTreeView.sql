

-- =============================================
-- Author:		<Phoenix>
-- Create date: <2017.1.19>
-- Description:	<获取DCDefectScan的导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[DCDefectDeleteTreeView]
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
	
	if @I_PKId<>''
	begin
		select a.DCDefectScanId,a.LotSN,b.WorkcenterName from DCDefectScan a 
		inner join WorkflowDefect c on c.DefectDataId=a.DCDefectScanId
		left join SysUser d  on a.UserId=d.UserId
		left join Workcenter b on d.WorkcenterId=b.WorkcenterId
		inner join Lot e on a.LotId=e.LotId
		 where  a.DCDefectScanId=@I_PKId and 
		  c.IsExe=0 and b.WorkcenterId in (select WorkcenterId from Workcenter where DivisionId='DIV100000005')
		 and e.LotStatus=0
		order by b.WorkcenterName
		return 0
	end
	        
	select a.DCDefectScanId,a.LotSN,b.WorkcenterName from DCDefectScan a 
	inner join WorkflowDefect c on c.DefectDataId=a.DCDefectScanId
	left join SysUser d  on a.UserId=d.UserId
	left join Workcenter b on d.WorkcenterId=b.WorkcenterId
	inner join lot e on a.LotId=e.lotid 
		 where  
		  c.IsExe=0 and b.WorkcenterId in (select WorkcenterId from Workcenter where DivisionId='DIV100000005')
		  and e.LotStatus=0

	return 0
END


