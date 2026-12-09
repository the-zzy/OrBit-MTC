
-- =============================================
-- Author:		<OBit Team Andraw >
-- Create date: <2016.9.28>
-- Description:	<修改EMR 预留字段名称>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE  [dbo].[Txn_UpdateRealNameDoMethod]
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
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	
	declare @ObligateOptions1 nvarchar(50)
	declare @ObligateOptions2 nvarchar(50)
	declare @ObligateOptions3 nvarchar(50)
	declare @RealName1 nvarchar(50)
	declare @RealName2 nvarchar(50)
	declare @RealName3 nvarchar(50)
 
	select @ObligateOptions1=ObligateOptions1,@ObligateOptions2=ObligateOptions2,@ObligateOptions3=ObligateOptions3,@RealName1=RealName1,@RealName2=RealName2, @RealName3=RealName3
	              from CommodityConfigureObOp where CommodityConfigureObOpId=@I_PKId

	
	--update SysText set Text2=@RealName1 where Text1=@ObligateOptions1 
	--update SysText set Text2=@RealName2 where Text1=@ObligateOptions2 
	--update SysText set Text2=@RealName3 where Text1=@ObligateOptions3 

      set @I_ReturnMessage='ServerMessage:更新成功，请选择点击菜单==>语言==>更新本地语言包！'


	return 0
	
END


