














-- =============================================
-- Author:		<OrBit Team>
-- Create date: <2008.8.8>
-- Description:	<获取SysMetadata的存储蓄过程代码>
-- =============================================
CREATE PROCEDURE [dbo].[MetadataStoredProcedureMainView] 
@I_PKId nvarchar(100)=''					--主键
AS
BEGIN
	-- SET NOCOUNT ON added to prMethod extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	declare @c1 varchar(max)
	declare @c varchar(max)

	set @c=''

	DECLARE   My_cursor   CURSOR   FOR  select  c. text   from  dbo.syscomments c, dbo.sysobjects o   
			where  o.id  =  c.id  and  c.id  =   object_id (@I_PKId ) 
			order   by  c. number , c.colid  option (robust  plan )

		OPEN   My_cursor  	
		FETCH   NEXT   FROM   My_cursor INTO
 					@c1

		WHILE @@fetch_status = 0 
		begin
			IF @@fetch_status = -2
			CONTINUE
			set @c=@c+@c1
			

			FETCH NEXT FROM My_cursor  INTO 
					@c1
		end

	DEALLOCATE My_cursor  

	select @c as 'O_SQL_StoredProcedureCode'
	

END















