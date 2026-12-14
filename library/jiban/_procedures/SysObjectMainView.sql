
-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取表对象SysObject的主视图>
-- =============================================
CREATE PROCEDURE [dbo].[SysObjectMainView] 
@I_PKId char(12)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	declare @ObjectName nvarchar(100)
	declare @ObjectPKCounter bigint
	declare @SeqObjCounter bigint
	set @SeqObjCounter=-1

	--如果有创建序列对象，则从序列对象中取得当前值。
	select @ObjectName=rtrim(ltrim(ObjectName)),@ObjectPKCounter=ObjectPKCounter from SysObject where dbo.SysObject.ObjectId = @I_PKId	
	select @SeqObjCounter=cast(current_value as bigint) from sys.sequences where name=@ObjectName+'_PK'
	if @SeqObjCounter>-1
		set @ObjectPKCounter=@SeqObjCounter

	SELECT     ObjectName,ObjectType, ObjectDescription, ObjectRev, ObjectPKHeader, @ObjectPKCounter as ObjectPKCounter
	FROM         dbo.SysObject
	WHERE     (dbo.SysObject.ObjectId = @I_PKId)

	return 0
END

