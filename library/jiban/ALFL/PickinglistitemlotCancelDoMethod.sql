
-- =============================================
-- Author:		<OBit Team benson>
-- Create date: <2016.03.24>
-- Description:	<启动送货单Item批号>
-- Rev: 10.00
-- =============================================
CREATE PROCEDURE  [dbo].[PickinglistitemlotCancelDoMethod]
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
@I_Parameter nvarchar(max)=''	--插件参数	

AS
BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from
	-- interfering with SELECT statements.
	SET NOCOUNT ON;
	SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
	DECLARE @Pickinglistitemid VARCHAR(12)=''
	DECLARE @Pickinglistid VARCHAR(12)=''
	DECLARE @scanqty DECIMAL(18,4)=0
	IF ISNULL(@I_Parameter,'') =''
	BEGIN
      select @I_ReturnMessage='ServerMessage:没找到撤消ID！'
	  RETURN -1
	END
    
	DECLARE @List TABLE(id VARCHAR(12),Lotsn VARCHAR(50))
	INSERT INTO @List (id)
	   SELECT RTRIM(parameter_Value) FROM dbo.ConvertParameterToTable(@I_Parameter,';')
	--SELECT * FROM @List
 --  RETURN 0
   IF NOT EXISTS(SELECT TOP 1 1 FROM @List)
   BEGIN
     SET  @I_ReturnMessage='ServerMessage:没有找到撤消的记录！'
	 RETURN -1
   end

   UPDATE b SET b.lotsn = a.lotsn FROM @List b
      INNER JOIN dbo.PickingListItemLot a ON a.PickingListItemLotId = b.id

   IF NOT EXISTS(SELECT TOP 1 1  FROM @List a
       INNER JOIN dbo.PickingListItemLot b ON b.PickingListItemLotId = a.id)
   BEGIN
       SET  @I_ReturnMessage='ServerMessage:没有找到撤消批号！'
	   RETURN -1
   END
   SELECT TOP 1  @Pickinglistitemid = b.PickingListItemId FROM @List a
     INNER JOIN  dbo.PickingListItemLot b ON b.PickingListItemLotId = a.id
  SELECT TOP 1 @Pickinglistid = PickingListId FROM dbo.PickingListItem WHERE PickingListItemId = @Pickinglistitemid
  
  IF EXISTS(SELECT TOP 1 1 FROM dbo.PickingListItem WHERE PickingListItemId = @Pickinglistitemid 
     AND ISNULL(SapIssuedQty,0)  >0  AND SapMessage <> '该料号已超领不能再出库')
  BEGIN
      SET  @I_ReturnMessage='ServerMessage:已SAP 过帐，不能再撤消！'
	   RETURN -1
  end

  IF EXISTS(SELECT TOP 1 1 FROM dbo.PickingListItem WHERE PickingListItemId = @Pickinglistitemid 
     AND ISNULL(PickinglistStatus,'')  ='50' )
  BEGIN
      SET  @I_ReturnMessage='ServerMessage:状态已为出库，不能再撤消！'
	   RETURN -1
  end

 UPDATE c SET c.IsIssueToPickingList = 0,c.remark =RTRIM(b.PickingListItemId) + '撤消退回' ,
         c.isissued =0,c.InStorageDate = GETDATE()
     FROM @List a
       INNER JOIN dbo.PickingListItemLot b ON b.PickingListItemLotId = a.id 
	   INNER JOIN dbo.WW_RMInventory c ON c.LotSN = b.LotSN 
	   WHERE c.IsIssueToPickingList = 1

   DELETE b FROM @List a
       INNER JOIN dbo.PickingListItemLot b ON b.PickingListItemLotId = a.id

   DELETE a FROM dbo.PickingListItem a  
        LEFT JOIN dbo.PickingListItemLot b ON b.PickingListItemId = a.PickingListItemId
		WHERE a.PickingListItemId = @Pickinglistitemid AND ISNULL(a.QtyIssued,0) = 0 AND b.PickingListItemId IS null
   DELETE a FROM dbo.PickingList a
      LEFT JOIN dbo.PickingListItem b ON b.PickingListId = a.PickingListId 
	  WHERE a.PickingListId = @Pickinglistid AND b.PickingListItemId IS NULL
  
  IF @I_PlugInCommand ='MOBSL'   
  BEGIN 
     UPDATE a SET a.OutQty = 0,a.OutUser ='',a.SyncStatus = 5 FROM dbo.DIPFGLot a
         INNER JOIN @List b ON b.lotsn = a.DIPFGLotSN      
   end
   SELECT @scanqty = SUM(lotqty) FROM dbo.PickingListItemLot WITH(NOLOCK) WHERE PickingListItemId = @Pickinglistitemid
      
	UPDATE dbo.PickingListItem SET QtyIssued = ISNULL(@scanqty,0) WHERE PickingListItemId = @Pickinglistitemid

	
	SET  @I_ReturnMessage='ServerMessage:本次已撤消,成功！'

	return 0

END







