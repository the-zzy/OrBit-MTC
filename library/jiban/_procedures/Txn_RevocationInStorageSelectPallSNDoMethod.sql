

-- =============================================
-- Author:		<OrBit Andraw>
-- Create Date: <2016.11.14>
-- Description:	预入库 撤销选择栈板号
-- =============================================
CREATE PROCEDURE  [dbo].[Txn_RevocationInStorageSelectPallSNDoMethod]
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
@I_Parameter nvarchar(max)=''		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED

		declare @return_value int
	set @return_value=-1

	--检查元对象方法用户授权
	--exec @return_value=[dbo].[MetadataPermissionCheckDoMethod]
	--	@I_ReturnMessage=@I_ReturnMessage output,
	--	@I_OrBitUserId=@I_OrBitUserId,
	--	@I_OrBitUserName=@I_OrBitUserName,
	--	@I_Sender=@I_Sender

	--if @return_value=-1
	--begin
	--	set @I_ReturnMessage=@I_ReturnMessage
	--	return -1
	--end
	
	declare @KDshipPalletScanItemId char(12)=''
	declare @PalletSN nvarchar(100)=''
	--SELECT * FROM KDShipPalletScanItem
	if not exists(SELECT parameter_Value FROM dbo.ConvertParameterToTable(@I_Parameter,';'))
	begin
	     set @I_ReturnMessage='ServerMessage:请点击选择区域！'
   	     return -1

	end

	--判断数据是否有问题
	DECLARE cursor2 CURSOR  FOR
	SELECT parameter_Value FROM dbo.ConvertParameterToTable(@I_Parameter,';')
	OPEN cursor2
	fetch next from cursor2	 into  @KDshipPalletScanItemId
	while @@FETCH_STATUS = 0  
	begin

		 if not exists(select 1 from KDShipPalletScanItem where KDShipPalletScanItemId=@KDShipPalletScanItemId and IsSelect=1 and IsCancel=0)
		 begin
	
				select @PalletSN =PalletSN from KDShipPalletScanItem where KDShipPalletScanItemId=@KDShipPalletScanItemId and IsSelect=0 and IsCancel=0
				set @I_ReturnMessage='ServerMessage:栈板号【 '+@PalletSN+' 】没有选择确认，不能撤销'
				return -1 
		 end
		 if  exists(select 1 from KDShipPalletScanItem where KDShipPalletScanItemId=@KDShipPalletScanItemId and IsSelect=1 and AffirmResult='1' and IsCancel=0)
		 begin
	
				select @PalletSN =PalletSN from KDShipPalletScanItem where KDShipPalletScanItemId=@KDShipPalletScanItemId and IsSelect=1 and AffirmResult='1' and IsCancel=0
				set @I_ReturnMessage='ServerMessage:栈板号【 '+@PalletSN+' 】已经确认入库，不能撤销'
				return -1 
		 end

    	fetch next from cursor2	 into  @KDShipPalletScanItemId
	end
	CLOSE cursor2
    DEALLOCATE cursor2 

	DECLARE cursor1 CURSOR  FOR
	SELECT parameter_Value FROM dbo.ConvertParameterToTable(@I_Parameter,';')
	OPEN cursor1
	fetch next from cursor1	 into  @KDShipPalletScanItemId
	while @@FETCH_STATUS = 0  
	begin
  
		   update KDShipPalletScanItem set IsSelect=0 where KDShipPalletScanItemId=@KDShipPalletScanItemId   and IsSelect=1 and IsCancel=0

    	fetch next from cursor1	 into  @KDShipPalletScanItemId
	end
	CLOSE cursor1
    DEALLOCATE cursor1 

	 set @I_ReturnMessage='ServerMessage:撤销成功！'
	 return 0

END
 









