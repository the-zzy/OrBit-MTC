







-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取表对象SysObject的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[SysObjectColumnMainView] 
@I_PKId varchar(20)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

		select 
		 c.name as ObjectColumnName 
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
		where o.ObjectId+convert(varchar,c.colid)=@I_PKId

--	order by c.colorder

--	SELECT     ObjectName, ObjectDescription, ObjectRev, ObjectPKHeader, ObjectPKCounter
--	FROM         dbo.SysObject
--	WHERE     (dbo.SysObject.ObjectId = @I_PKId)
END








