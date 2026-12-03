 
 
create PROCEDURE  [dbo].[AssetFinishDoMethod] ---登记卡完成 AssetRegister , 对象使用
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
  IF @I_PKid='' OR @I_PKid IS NULL
  BEGIN
   SET @I_ReturnMessage='ServerMessage:没有任何数据!'
 RETURN -1
  END 
    BEGIN TRAN
    UPDATE dbo.AssetRegister SET isfinish='1' WHERE AssetRegisterId=@I_PKid
    COMMIT  TRAN
    
END

 











