-- =============================================
-- Author:		<terry>
-- Create date: <02 28 2012  2:02PM>
-- Description:	为Cell创建导航树视图
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[CellStatusTreeView]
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
		Cell.CellId ,    	 
		Cell.CellName ,CellDescription,IIF(IsActivity=1,'闲置','不可用') 储位状态,
		CellHeader 货架号,CellArea AS '箱规格',cellcol 货架行号,CellRow 货架层号,
	    lock,CONVERT(CHAR,Locktime,120) AS 锁定时间 ,CellType '储位区分'
	FROM
		Cell(nolock) WHERE IsAGVCell = 1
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
		Cell.CellName ,CellDescription,IIF(IsActivity=1,'闲置','不可用') 储位状态,CellHeader,CellArea AS '箱规格',cellcol,CellRow,
		lock,Locktime,
		Cell.CreateDate
	FROM
		Cell(nolock) WHERE IsAGVCell = 1
 
 
	return 0

END







