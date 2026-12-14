



-- =============================================
-- Author:		<OBit Team >
-- Create date: <2008.8.8>
-- Description:	<获取元字段导航树>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE [dbo].[SysObjectColumnTreeView]
@I_PlugInCommand varchar(5)='',			--插件命令
@I_OrBitUserId char(12)='',				--用户ID
@I_OrBitUserName nvarchar(100)='',		--用户名
@I_ResourceId	char(12)='',			--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',		--资源名
@I_FiltCondition	nvarchar(max)='',	--过滤条件表达式
@I_PKId char(12)='',					--主键
@I_ParentPKId char(12)='',				--用于过滤的上级主键
@I_Parameter nvarchar(100)=''			--插件参数
--以上变量为服务固定参数，必须在每一个TreeView过程中进行定义。
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

  if @I_ParentPKId<>''
	begin
		select o.ObjectId+convert(varchar,c.colid) as ObjectColumnId
		 ,c.name as ObjectColumnName 
		 ,ex.value as ObjectColumnComment
		 ,t.name as ObjectColumnType
		 ,c.prec as ObjectColumnLength
		 ,c.isnullable as ObjectColumnIsnullAble
		 ,m.text as ObjectColumnDefaultValue
		from syscolumns c
		 inner join
		 systypes t
		 on c.xusertype=t.xusertype
		 left join
		 syscomments m
		 on c.cdefault=m.id
		inner join
		 SysObject o
		 on object_name(c.id)=o.objectName
		LEFT OUTER JOIN  
			sys.extended_properties ex  
		ON  
			ex.major_id = c.id 
			AND ex.minor_id = c.colid 
			AND ex.name = 'MS_Description'
		where o.ObjectId=@I_ParentPKId
		order by c.colorder
		return 0
	end

END






