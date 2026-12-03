
-- =============================================
-- Author:		<li xian>
-- Create Date: <2021.11.02>
-- Description:	LIXIAN 辅料领料单提交sap
/*
EXEC dbo.SyncSapMaterialStockDoMethod @I_Sender = N'', -- nvarchar(200)
    @I_ReturnMessage = N'', -- nvarchar(max)
    @I_ExceptionFieldName = N'', -- nvarchar(100)
    @I_LanguageId = '', -- char(1)
    @I_PlugInCommand = '', -- varchar(5)
    @I_OrBitUserId = '', -- char(12)
    @I_OrBitUserName = N'', -- nvarchar(100)
    @I_ResourceId = '', -- char(12)
    @I_ResourceName = N'', -- nvarchar(100)
    @I_PKid = '', -- char(12)
    @I_ParentPKId = '', -- char(12)
    @I_Parameter = N'' -- nvarchar(100)
	*/
-- =============================================
 CREATE PROCEDURE [dbo].[SyncSapMaterialStockDoMethod]
    @I_Sender NVARCHAR(200) = '' , --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,		--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKid CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(100) = '' 		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
AS
BEGIN
	
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    SET NOCOUNT ON;
		
    DECLARE @ProcName VARCHAR(100)= 'SyncSapMaterialStock';

    DECLARE @PickingListStates CHAR(12)= '';
    DECLARE @PickingListName NVARCHAR(50)= '';
    DECLARE @SAPUser VARCHAR(20)= '';
    DECLARE @moid VARCHAR(12)= '';
    DECLARE @Issuedqty DECIMAL(18, 4)= 0;
    DECLARE @Productid VARCHAR(12)= '';
    DECLARE @serviceStat INT = 99;
    DECLARE @serviceMsg NVARCHAR(MAX)= '';
    DECLARE @PickingListid VARCHAR(12)= '';
    DECLARE @return_value INT = 0;
    DECLARE @Moname VARCHAR(12)= '';
    DECLARE @PickingListItemId NVARCHAR(20)= '';
	DECLARE @LGORT VARCHAR(10)='ARRY'
	DECLARE @FactoryName VARCHAR(5) ='1000'
	DECLARE @Mateial NVARCHAR(MAX)='PickingList/PickingListItem'+ '/'+ RTRIM(@I_PKid)
	--DECLARE @Productlgort TABLE(Productname VARCHAR(40),lgort varchar(10))

   --INSERT INTO @Productlgort
   --        ( Productname, lgort )
   --SELECT DISTINCT c.ProductName,b.LGORT  FROM dbo.PickingList a
   --    INNER JOIN dbo.PickingListItem b ON b.PickingListId = a.PickingListId
	  -- INNER JOIN productroot c ON c.DefaultProductId = b.ProductId
	  -- WHERE a.PickingListId  = 'TPKL0000I8GD'

	
   --SELECT @Mateial = @Mateial + iif(ISNULL(@Mateial,'') = '',''''+ RTRIM(ProductName) + ','+ RTRIM(LGORT) + '',';'+ RTRIM(ProductName) + ','+ RTRIM(LGORT) + '')  FROM @Productlgort
   SELECT TOP 1  @LGORT = lgort FROM dbo.PickingListItem WHERE PickingListId = @I_PKid
   

   
	----回写SAP
  EXEC [dbo].[Proc_CallWebServiceItemStock2]
        @I_ReturnMessage = @I_ReturnMessage OUTPUT ,
        @Factory = N'1000' ,
		@Material=@Mateial,
		@Lgort = @LGORT,
        @methodName = N'GetSapMaterialStock';	
    SET @I_ReturnMessage = 'ServerMessage: SAP错误信息' + @serviceMsg + 'Status:' + CAST(@serviceStat AS VARCHAR(30));

	--EXEC Interface_WSPickingSubmitToSAP
  

    IF ISNULL(@serviceStat, 99) = 0    --weservices 执行成功
    BEGIN
      

        SET @I_ReturnMessage = 'ServerMessage:库存同步成功.' + '/' + @ProcName;   

		
        


    END;
    ELSE
    BEGIN
			
       

        SELECT  @I_ReturnMessage = ISNULL(SAPMessage, '')
        FROM    PickingList
        WHERE   PickingListId = @I_PKid;
        SET @I_ReturnMessage = 'ServerMessage:同步失败[' + @I_ReturnMessage + ']' + '/' + @ProcName;   
        RETURN -1;
    END;


    RETURN 0;

END;




