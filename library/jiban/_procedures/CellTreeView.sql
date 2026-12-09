-- =============================================
-- Author:		<terry>
-- Create date: <02 28 2012  2:02PM>
-- Description:	为Cell创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[CellTreeView]
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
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

	--获取登陆用户的工厂和部门
	declare @FactoryId char(12),@DivisionId char(12)
	Select @FactoryId=FactoryId,@DivisionId=DivisionId from SysUser  where UserId=@I_OrBitUserId
		
	--执行TreeView,注意：以下过程必须根据业务的需求进行调整
	--如果您不了解TreeView过程如何编写，请参考我们提供的示例_SampleProjectTreeView
	if @I_ParentPKId<>''
	begin
		SELECT
			*
		FROM
			Cell(nolock)
		inner join Division(nolock) on Division.DivisionId = Cell.DivisionId
		where
			Cell.WorkcenterId = @I_ParentPKId
		return 0
	end
	
	if @I_PKId<>''
	begin
		SELECT
			Cell.CellId ,
			--left(CellName,CHARINDEX('/',Cell.CellName)-1) as CellNameLeft,
			--left(CellName,CHARINDEX('_',Cell.CellName)-1) as CellNameMain,
		  CASE  WHEN ISNULL(CHARINDEX('_',CellName)-1,'' )>0 then	 
				left(CellName,CHARINDEX('_',CellName)-1) ELSE
				cellname end as CellNameMain,
			Cell.CellName ,
			Cell.CellDescription ,
			Division.DivisionName ,
			CASE IsSpiltBox WHEN '0' THEN '整数'   WHEN '1' THEN '尾数' end  IsSpiltBox,
			IsMobileCell,
			LightControl.LightControlBarCode,
			LightControlItem.ItemNumber,
			Cell.CreateDate
		FROM
			Cell(nolock)
		inner join Factory (nolock)on Factory.FactoryId = Cell.FactoryId
		inner join Division (nolock)on Division.DivisionId = Cell.DivisionId
		left join LightControlItem  (nolock) on LightControlItem.LightControlItemId = Cell.LightControlItemId
		left join LightControl (nolock)on LightControl.LightControlID = LightControlItem.LightControlId
		inner join SysUser SU (nolock)on SU.DivisionId = Division.DivisionId
		where
			SU.UserId = @I_OrBitUserId
		and CellId = @I_PKId
		order by
			CreateDate desc
		return 0
	end

	SELECT
		Cell.CellId ,
		--left(CellName,CHARINDEX('/',Cell.CellName)-1) as CellNameLeft,
		--left(CellName,CHARINDEX('_',Cell.CellName)-1) as CellNameMain,
	  CASE  WHEN ISNULL(CHARINDEX('_',CellName)-1,'' )>0 then	 
			left(CellName,CHARINDEX('_',CellName)-1) ELSE
			cellname end as CellNameMain,
		Cell.CellName ,
		Division.DivisionName ,
		CASE IsSpiltBox WHEN '0' THEN '整数'   WHEN '1' THEN '尾数' end  IsSpiltBox,
		IsMobileCell,CELL.IsActivity, 	Cell.CellDescription ,
		LightControl.LightControlBarCode,
		LightControlItem.ItemNumber,
		Cell.CreateDate
	FROM
		Cell(nolock)
	inner join Factory (nolock)on Factory.FactoryId = Cell.FactoryId
	inner join Division (nolock)on Division.DivisionId = Cell.DivisionId
	left join LightControlItem  (nolock) on LightControlItem.LightControlItemId = Cell.LightControlItemId
	left join LightControl (nolock)on LightControl.LightControlID = LightControlItem.LightControlId
	where
		Cell.FactoryId=@FactoryId and (Cell.DivisionId=@DivisionId OR @I_OrBitUserName ='YF1002')
	order BY CellName 
	return 0

END







