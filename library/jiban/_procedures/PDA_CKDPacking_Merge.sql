
-- =============================================
-- Author:		<amtc mhy>
-- Create date: <2019.08.03>
-- Description:	<CKD 装箱>
-- =============================================
CREATE  PROCEDURE [dbo].[PDA_CKDPacking_Merge]
    @I_Sender NVARCHAR(200) = '' , --客户端执行按钮
    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,  --返回的信息,支持多语言
    @I_ExceptionFieldName NVARCHAR(100) = '' OUTPUT , --向客户端报告引起冲突的字段
    @I_LanguageId CHAR(1) = '1' ,				--客户端传入的语言ID
    @I_PlugInCommand VARCHAR(5) = '' ,		--插件命令
    @I_OrBitUserId CHAR(12) = '' ,			--用户ID
    @I_OrBitUserName NVARCHAR(100) = '' ,	--用户名
    @I_ResourceId CHAR(12) = '' ,			--资源ID(如果资源不在资源清单中，那么它将是空的)
    @I_ResourceName NVARCHAR(100) = '' ,	--资源名
    @I_PKid CHAR(12) = '' ,				--主键
    @I_ParentPKId CHAR(12) = '' ,			--父级主键
    @I_Parameter NVARCHAR(MAX) = '' ,  		--插件参数
--以上变量为系统服务固定接口参数，必须在每一个DoEvent过程中实现.
--Operator,MergeLotSn,InputSN
    @Operator VARCHAR(20)='',
	@MergeLotsn NVARCHAR(50)='',
	@InputSn    NVARCHAR(50)='',
	@MregeQty   DECIMAL(18,4)=0

AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    DECLARE @return_value INT;
    DECLARE @TxnCode VARCHAR(10);
	DECLARE @mrgqty  DECIMAL(18,4)=0
    DECLARE @MESTxnObjectName NVARCHAR(50);  --事务对象名称
	IF ISNULL(@InputSn,'') =''
	BEGIN
	   SET @I_ReturnMessage ='ServerMessage:请输入工号，批次号！'
       SET @I_ExceptionFieldName ='InputSn'
	   RETURN -1
	END
	
    IF ISNULL(@Operator,'') =''
	BEGIN
	  SELECT @Operator = PersonNumber  FROM dbo.PersonInfo  WHERE PersonNumber = @InputSn AND IsActivity = 1
	  IF ISNULL(@Operator,'') =''
	  begin
       SET @I_ReturnMessage ='ServerMessage:请输入操作员工号！'
       SET @I_ExceptionFieldName ='InputSn'
	   RETURN -1
	  END
       SELECT @Operator AS Operator,'' AS Inputsn
	   SET @I_ReturnMessage ='ServerMessage:请扫描要合并的批次号！'
       SET @I_ExceptionFieldName ='InputSn'
	  RETURN 0
	END

	--SELECT * FROM dbo.BrazilMatIssueSplitLot WHERE lotsn ='RDSKRC0000012589'

    IF ISNULL(@MergeLotsn,'') =''
	BEGIN
	   IF NOT EXISTS (SELECT TOP 1 1  FROM dbo.BrazilMatIssueSplitLot  WHERE lotsn = @InputSn AND IsCancel = 0)
	   BEGIN
	      SELECT 0 AS lotqty,0 AS MregeQty ,'' AS InputSn
          SET @I_ReturnMessage ='ServerMessage:请输入有效的已调拨出库的批号！'
          SET @I_ExceptionFieldName ='InputSn'
	      RETURN -1
	   END
       SELECT lotsn  AS MergeLotsn,'' AS InputSn,lotqty AS lotqty FROM dbo.BrazilMatIssueSplitLot WHERE lotsn = @InputSn AND IsCancel = 0
	   SET @I_ReturnMessage ='ServerMessage:请扫描要合并的批次号！'
       SET @I_ExceptionFieldName ='InputSn'
	   RETURN 0
	END
	IF ISNULL(@MregeQty,0) <> 0
	begin
    IF @InputSn ='..' OR @InputSn =@MergeLotsn 
	BEGIN
      SELECT ''  AS MergeLotsn,'' AS InputSn,0 AS lotqty,0 AS MregeQty 
	   SET @I_ReturnMessage ='ServerMessage:合并完成，请合并新的一组批次号！'
       SET @I_ExceptionFieldName ='InputSn'
	   RETURN 0
	END
    end
	IF NOT EXISTS(SELECT TOP   1 1 FROM dbo.BrazilMatIssueSplitLot WHERE lotsn = @InputSn AND IsCancel = 0)
	BEGIN
         SELECT 0 AS lotqty,0 AS MregeQty ,'' AS InputSn
          SET @I_ReturnMessage ='ServerMessage:请输入要合并的批号！'
          SET @I_ExceptionFieldName ='InputSn'
	      RETURN -1
	end
	SELECT @mrgqty = lotqty FROM dbo.BrazilMatIssueSplitLot WHERE Lotsn = @InputSn AND IsCancel = 0
	UPDATE dbo.BrazilMatIssueSplitLot SET lotqty = lotqty + @mrgqty WHERE Lotsn = @MergeLotsn AND IsCancel = 0

	UPDATE  dbo.BrazilMatIssueSplitLot SET IsCancel = 1,lotqty = 0 WHERE Lotsn = @InputSn AND IsCancel = 0
	UPDATE  dbo.PickingListItemLot SET iscancel = 0 WHERE lotsn = @InputSn AND iscancel = 0

	---ALTER TABLE PickingListItemLot ADD iscancel BIT DEFAULT 0

	SELECT @mrgqty + @MregeQty AS MregeQty,'' AS Inputsn
	  
    SET @I_ExceptionFieldName = 'InputSn';
    SET @I_ReturnMessage = 'ServerMessage: 合并成功，合并条码为：'+@MergeLotsn+',输入..或原始号码完成合并！';

    RETURN 0;	
	
END;

--UPDATE  dbo.BrazilMatIssueSplitLot SET lotqty = 2000,iscancel = 0,useqty = 0  WHERE lotsn = 'RDSKRC0000012589'

------dbo.PickingListItemLot WHERE lotsn ='RJWY000000038367'
------SELECT * FROM dbo.PickingListitem WHERE PickingListItemId ='PKLI00018YOM'
------SELECT * FROM dbo.PickingList WHERE PickingListId ='PKL100002ENX'
----SELECT * FROM dbo.IQCCheckinLot WHERE Deliveryordername ='N220030500020'
