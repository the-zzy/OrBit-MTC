

-- =============================================
-- Author:		<OBit Team Henry >
-- Create date: <2014.2.15>
-- Description:	<图表示例>
-- Rev: 11.00
-- =============================================
Create PROCEDURE  [dbo].[Txn_ChartDemo]
@I_Sender nvarchar(200)='', --客户端执行按钮
@I_ReturnMessage nvarchar(max)='' output,  --返回的信息,支持多语言
@I_ExceptionFieldName nvarchar(100)='' output, --向客户端报告引起冲突的字段
@I_LanguageId char(1)='1',				--客户端传入的语言ID
@I_PlugInCommand varchar(5)='',		--插件命令
@I_OrBitUserId char(12)='',			--用户ID
@I_OrBitUserName nvarchar(100)='',	--用户名
@I_ResourceId	char(12)='',		--资源ID(如果资源不在资源清单中，那么它将是空的)
@I_ResourceName nvarchar(100)='',	--资源名
@I_PKId char(12) = '',				--主键
@I_SourcePKId char(12)='',			--执行拷贝时传入的源主键  
@I_ParentPKId char(12)='',			--父级主键
@I_Parameter nvarchar(100)=''		--插件参数	

AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
		SELECT getdate() as DateA, CAST(floor(rand()*100) as int) as FieldA, CAST(floor(rand()*100) as int) as FieldB, CAST(floor(rand()*100) as int) as FieldC, CAST(floor(rand()*100) as int) as FieldE, CAST(floor(rand()*100) as int) as FieldF
                UNION
           SELECT getdate()-1 as DateA, CAST(floor(rand()*100) as int) as FieldA, CAST(floor(rand()*100) as int) as FieldB, CAST(floor(rand()*100) as int) as FieldC, CAST(floor(rand()*100) as int) as FieldE, CAST(floor(rand()*100) as int) as FieldF
                UNION
           SELECT getdate()-2 as DateA, CAST(floor(rand()*100) as int) as FieldA, CAST(floor(rand()*100) as int) as FieldB, CAST(floor(rand()*100) as int) as FieldC, CAST(floor(rand()*100) as int) as FieldE, CAST(floor(rand()*100) as int) as FieldF
                UNION
           SELECT getdate()-3 as DateA, CAST(floor(rand()*100) as int) as FieldA, CAST(floor(rand()*100) as int) as FieldB, CAST(floor(rand()*100) as int) as FieldC, CAST(floor(rand()*100) as int) as FieldE, CAST(floor(rand()*100) as int) as FieldF
END


