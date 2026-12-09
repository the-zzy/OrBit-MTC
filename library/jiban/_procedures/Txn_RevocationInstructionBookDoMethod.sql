
-- =============================================
-- Author:		<OrBit Andraw>
-- Create Date: <2016.09.23>
-- Description:	选择底座
-- =============================================
CREATE PROCEDURE  [dbo].[Txn_RevocationInstructionBookDoMethod]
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
@I_Parameter nvarchar(100)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	declare @CommodityInspectionItemId char(12)
	if not exists(SELECT parameter_Value FROM dbo.ConvertParameterToTable(@I_Parameter,';'))
	begin
	     set @I_ReturnMessage='ServerMessage:请选择说明书！'
   	     return -1

	end

	DECLARE cursor1 CURSOR  FOR
	SELECT parameter_Value FROM dbo.ConvertParameterToTable(@I_Parameter,';')
	OPEN cursor1
	fetch next from cursor1	 into  @CommodityInspectionItemId
	while @@FETCH_STATUS = 0  
	begin
       
	   update CommodityInspectionItem set InstructionBook='×' where CommodityInspectionItemId=@CommodityInspectionItemId
         


    	fetch next from cursor1	 into  @CommodityInspectionItemId
	end
	CLOSE cursor1
    DEALLOCATE cursor1 

	 set @I_ReturnMessage='ServerMessage:撤销成功！'
	return 0

END
 









